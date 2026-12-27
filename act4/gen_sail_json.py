#!/usr/bin/env python3
"""Generate act4/w32-rv32im/sail.json from the ACT4 serv reference config"""
import json
from pathlib import Path

SRC = Path.home() / "riscv-arch-test/config/cores/serv/serv-rv32imc/sail.json"
DST = Path(__file__).resolve().parent / "w32-rv32im" / "sail.json"


def strip_comments(text: str) -> str:
    out = []
    i = 0
    n = len(text)
    in_str = False
    esc = False
    while i < n:
        c = text[i]
        if in_str:
            out.append(c)
            if esc:
                esc = False
            elif c == "\\":
                esc = True
            elif c == '"':
                in_str = False
            i += 1
        else:
            if c == '"':
                in_str = True
                out.append(c)
                i += 1
            elif c == "/" and i + 1 < n and text[i + 1] == "/":
                while i < n and text[i] != "\n":
                    i += 1
            else:
                out.append(c)
                i += 1
    return "".join(out)


def main() -> None:
    cfg = json.loads(strip_comments(SRC.read_text()))


    io_region = {
        "base": {"len": 64, "value": "0x40000000"},
        "size": {"len": 64, "value": "0xC0000000"},
        "attributes": {
            "mem_type": "IOMemory",
            "cacheable": False,
            "coherent": True,
            "executable": False,
            "readable": True,
            "writable": True,
            "read_idempotent": False,
            "write_idempotent": False,
            "misaligned_exceptions": {
                "load_store": {"None": None},
                "vector": {"None": None},
                "amo": "AccessFault",
                "lrsc": "AccessFault",
            },
            "atomic_support": "AMONone",
            "misaligned_atomicity_granule_size_exp": 0,
            "vector_misaligned_atomicity_granule_size_exp": 0,
            "reservability": "RsrvNone",
            "supports_cbo_zero": False,
            "supports_pte_read": False,
            "supports_pte_write": False,
        },
        "include_in_device_tree": False,
    }
    cfg["memory"]["regions"] = [
        {
            "base": {"len": 64, "value": "0x0"},
            "size": {"len": 64, "value": "0x100000"},
            "attributes": {
                "mem_type": "MainMemory",
                "cacheable": True,
                "coherent": True,
                "executable": True,
                "readable": True,
                "writable": True,
                "read_idempotent": True,
                "write_idempotent": True,
                "misaligned_exceptions": {
                    "load_store": {"None": None},
                    "vector": {"None": None},
                    "amo": "AccessFault",
                    "lrsc": "AccessFault",
                },
                "atomic_support": "AMONone",
                "misaligned_atomicity_granule_size_exp": 0,
                "vector_misaligned_atomicity_granule_size_exp": 0,
                "reservability": "RsrvNone",
                "supports_cbo_zero": False,
                "supports_pte_read": False,
                "supports_pte_write": False,
            },
            "include_in_device_tree": True,
        },
        io_region,
    ]
    # w32 does not trap misaligned loads/stores
    cfg["memory"]["misaligned"]["exceptions"]["load_store"] = {"None": None}
    cfg["memory"]["misaligned"]["exceptions"]["vector"] = {"None": None}


    for k in cfg["base"]["xtval_nonzero"]:
        cfg["base"]["xtval_nonzero"][k] = False
    cfg["base"]["xtval_nonzero"]["illegal_instruction"] = True


    for k in ("vendorid", "archid", "impid", "hartid"):
        cfg["platform"][k] = 0
    cfg["platform"]["wfi_is_nop"] = True
    cfg["platform"]["wfi_available_to_user_mode"] = False

    # --- Extensions ---
    ext = cfg["extensions"]
    ext["M"]["supported"] = True
    ext["Zmmul"]["supported"] = True
    ext["Zca"]["supported"] = False
    ext["Zicsr"]["supported"] = True
    ext["Zifencei"]["supported"] = True
    ext["Zicntr"]["supported"] = False
    ext["Zihpm"]["supported"] = False

    DST.write_text(json.dumps(cfg, indent=2) + "\n")
    print(f"wrote {DST}")

    print("extensions supported:", sorted(k for k, v in ext.items() if isinstance(v, dict) and v.get("supported")))
    print("platform clint:", cfg["platform"]["clint"])
    print("memory regions:", [(r["base"]["value"], r["size"]["value"]) for r in cfg["memory"]["regions"]])


if __name__ == "__main__":
    main()
