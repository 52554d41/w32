import sys
from pathlib import Path

import riscv_udb
from riscv_udb.generators import generate_config_header

p = Path(sys.argv[1])
try:
    arch = riscv_udb.Database.bundled().configure(p)
    print("configured")
    try:
        arch.check()
        print("check OK")
    except Exception as e:
        print("CHECK EXC:", type(e).__name__)
        print(str(e))
    try:
        generate_config_header(arch, "c")
        print("header OK")
    except Exception as e:
        print("HEADER EXC:", type(e).__name__)
        print(str(e))
except Exception as e:
    print("CONFIGURE EXC:", type(e).__name__)
    print(str(e))
