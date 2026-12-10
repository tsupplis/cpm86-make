#!/usr/bin/env python3
"""Fault-inject deletion/read/no-progress errors into the production TS code."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="ts-delete-faults-") as folder:
    work = Path(folder)
    for name in ("ts.c", "ndbm.h", "util.h", "tests/tsfault.c"):
        shutil.copy2(ROOT / name, work)
    subprocess.run(["aztec43_acc", "-I.", "-o", "tsfault.cmd", "tsfault.c"],
                   cwd=work, check=True, timeout=30)
    output = subprocess.check_output(["emu2", "tsfault.cmd"], cwd=work, text=True, timeout=15)
    assert "PASS: TS deletion errors" in output and "FAIL:" not in output, output
    print(output, end="")
