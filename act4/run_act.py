#!/usr/bin/env python3

import argparse
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor, as_completed


def get_symbols(elf):
    out = subprocess.check_output(
        ["riscv64-unknown-elf-nm", elf], text=True, stderr=subprocess.DEVNULL
    )
    syms = {}
    for line in out.splitlines():
        parts = line.split()
        if len(parts) >= 3:
            try:
                syms[parts[2]] = int(parts[0], 16)
            except ValueError:
                pass
    return syms


def elf_to_hex(elf, hexpath):
    binpath = hexpath + ".bin"
    subprocess.check_call(
        ["riscv64-unknown-elf-objcopy", "-O", "binary", elf, binpath]
    )
    with open(binpath, "rb") as f:
        data = f.read()
    if len(data) % 4:
        data += b"\x00" * (4 - len(data) % 4)
    with open(hexpath, "w") as f:
        for i in range(0, len(data), 4):
            w = int.from_bytes(data[i:i + 4], "little")
            f.write("%08x\n" % w)
    os.remove(binpath)


def sig_path_for(elf, work):
    # elfs/rv32i/I/I-add-00.elf -> build/rv32i/I/I-add-00.sig
    rel = os.path.relpath(elf, os.path.join(work, "elfs"))
    rel = os.path.splitext(rel)[0] + ".sig"
    return os.path.join(work, "build", rel)


def read_sig(path):
    words = []
    with open(path) as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("//"):
                continue
            words.append(int(line, 16))
    return words


def read_dut_sig(path):
    words = []
    with open(path) as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            words.append(int(line, 16))
    return words


def run_one(elf, work, vvp, maxcyc, verbose):
    syms = get_symbols(elf)
    begin = syms.get("begin_signature")
    end = syms.get("end_signature")
    if begin is None or end is None:
        return (elf, "ERROR", "missing signature symbols")

    tmpdir = tempfile.mkdtemp(prefix="w32act_")
    hexpath = os.path.join(tmpdir, "image.hex")
    dutsig = os.path.join(tmpdir, "dut.sig")
    try:
        elf_to_hex(elf, hexpath)
        cmd = [
            "vvp", os.path.abspath(vvp),
            "+IMAGE=" + hexpath,
            "+SIG=" + dutsig,
            "+BEGIN=%x" % begin,
            "+END=%x" % end,
            "+MAXCYC=%d" % maxcyc,
        ]
        proc = subprocess.run(
            cmd, cwd=os.path.dirname(os.path.abspath(vvp)),
            capture_output=True, text=True, timeout=3600,
        )
        out = proc.stdout
        m = re.search(r"TBACT_RESULT: (\S+)(.*)", out)
        if not m:
            return (elf, "ERROR", "no TBACT_RESULT; out=" + out[-500:])
        status = m.group(1)
        detail = m.group(2).strip()

        if status != "PASS":
            return (elf, status, detail)

        exp_path = sig_path_for(elf, work)
        if not os.path.exists(exp_path):
            return (elf, "ERROR", "missing reference sig " + exp_path)
        exp = read_sig(exp_path)
        got = read_dut_sig(dutsig) if os.path.exists(dutsig) else []
        if exp == got:
            return (elf, "PASS", "sig ok (%d words)" % len(exp))
        # Report first mismatch.
        n = min(len(exp), len(got))
        for i in range(n):
            if exp[i] != got[i]:
                return (
                    elf, "FAIL_SIG",
                    "word %d exp=%08x got=%08x (len exp=%d got=%d)" %
                    (i, exp[i], got[i], len(exp), len(got)),
                )
        return (
            elf, "FAIL_SIG",
            "length mismatch exp=%d got=%d" % (len(exp), len(got)),
        )
    except subprocess.TimeoutExpired:
        return (elf, "TIMEOUT_HOST", "")
    finally:
        for p in (hexpath, dutsig):
            try:
                os.remove(p)
            except OSError:
                pass
        try:
            os.rmdir(tmpdir)
        except OSError:
            pass


DESIGN_FILES = [
    "w32.v", "cont.v", "alu.v", "alu_isel.v", "dreg.v", "immgen.v",
    "ireg.v", "mul.v", "div.v", "csr.v", "pc.v", "regfile.v", "uart.v",
]


def compile_tb(root, vvp):
    cmd = ["iverilog", "-g2012", "-o", vvp] + DESIGN_FILES + ["tb/tb_act.v"]
    subprocess.check_call(cmd, cwd=root)
    print("Compiled %s" % vvp)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--work", required=True)
    ap.add_argument("--vvp", default="tb_act.vvp")
    ap.add_argument("--compile", action="store_true",
                    help="compile tb/tb_act.v to --vvp before running")
    ap.add_argument("--maxcyc", type=int, default=50000000)
    ap.add_argument("--filter", default=None)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--verbose", action="store_true")
    args = ap.parse_args()

    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    if args.compile:
        compile_tb(root, args.vvp)

    work = os.path.abspath(args.work)
    elfs = []
    for root, _dirs, files in os.walk(os.path.join(work, "elfs")):
        for fn in files:
            if fn.endswith(".elf"):
                p = os.path.join(root, fn)
                if args.filter and args.filter not in p:
                    continue
                elfs.append(p)
    elfs.sort()
    if not elfs:
        print("ERROR: no tests found under %s, did you build tests?" % os.path.join(work, "elfs"))
        return 1
    print("Running %d tests with %d jobs..." % (len(elfs), args.jobs))

    results = {}
    with ThreadPoolExecutor(max_workers=args.jobs) as ex:
        futs = {ex.submit(run_one, e, work, args.vvp, args.maxcyc, args.verbose): e
                for e in elfs}
        done = 0
        for fut in as_completed(futs):
            elf, status, detail = fut.result()
            results[elf] = (status, detail)
            done += 1
            name = os.path.relpath(elf, work)
            if status != "PASS" or args.verbose:
                print("[%3d/%3d] %-8s %s : %s" % (done, len(elfs), status, name, detail))
            sys.stdout.flush()

    passed = sum(1 for s, _ in results.values() if s == "PASS")
    failed = len(results) - passed
    print("\n==== SUMMARY ====")
    print("TOTAL %d  PASS %d  FAIL %d" % (len(results), passed, failed))
    if failed:
        print("\nFailures:")
        for elf in sorted(results):
            status, detail = results[elf]
            if status != "PASS":
                print("  %-8s %s : %s" %
                      (status, os.path.relpath(elf, work), detail))
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
