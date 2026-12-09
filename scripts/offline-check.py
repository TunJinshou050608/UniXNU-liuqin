#!/usr/bin/env python3
"""Unified offline verification runner for UniXNU-liuqin (Linux VM / CI).

Runs all OS-independent static checks without requiring macOS, Xcode, or real hardware:
  1. dtc 0-warning compilation of dts/liuqin.dts (against soc:dts)
  2. MemoryMapLib.c non-overlapping AddMem GCD range verification
  3. board.toml bootargs length guard (< 1023 bytes ABL/DarwinBoot limit)
  4. Python syntax check for firmware/liuqinPkg/DeviceBuild.py and repo scripts
  5. scripts/ci/privacy-scan.py
  6. Optional (with --unixnu-dir): UniXNU/scripts/porting-record.py check --device . + unixnu status --json
"""
import argparse
import py_compile
import re
import shutil
import subprocess
import sys
import tempfile
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BOOTARGS_MAX_BYTES = 1023


def check_dtc(soc_dts_dir: Path) -> None:
    if not shutil.which("dtc"):
        raise RuntimeError("dtc not found in PATH")
    with tempfile.NamedTemporaryFile(suffix=".dtb") as tmp:
        r = subprocess.run(
            ["dtc", "-I", "dts", "-O", "dtb", "-i", str(soc_dts_dir), "-o", tmp.name, str(ROOT / "dts/liuqin.dts")],
            capture_output=True, text=True,
        )
        if r.returncode != 0 or r.stderr.strip():
            raise RuntimeError(f"dtc failed or emitted warnings (rc={r.returncode}):\n{r.stderr}")
    print("[PASS] dtc: dts/liuqin.dts compiled with 0 warnings")


def check_memory_map() -> None:
    src = (ROOT / "firmware/liuqinPkg/Library/MemoryMapLib/MemoryMapLib.c").read_text()
    pat = re.compile(r'\{\s*"([^"]+)"\s*,\s*(0x[0-9A-Fa-f]+)\s*,\s*(0x[0-9A-Fa-f]+)\s*,\s*(\w+)')
    addmem = []
    for name, base_s, size_s, opt in pat.findall(src):
        if opt == "AddMem":
            base, size = int(base_s, 16), int(size_s, 16)
            assert size > 0, f"Zero-size AddMem region: {name}"
            addmem.append((base, base + size, name))
    addmem.sort()
    for (b1, e1, n1), (b2, e2, n2) in zip(addmem, addmem[1:]):
        if e1 > b2:
            raise RuntimeError(
                f"Overlapping AddMem regions in MemoryMapLib.c: "
                f"{n1} [0x{b1:x}..0x{e1:x}) overlaps {n2} [0x{b2:x}..0x{e2:x})"
            )
    print(f"[PASS] MemoryMapLib.c: {len(addmem)} AddMem regions verified with 0 overlaps")


def check_bootargs() -> None:
    data = tomllib.loads((ROOT / "board.toml").read_text())
    args = data.get("payload", {}).get("kernel_args", [])
    joined = " ".join(args)
    nbytes = len(joined.encode("utf-8"))
    if nbytes >= BOOTARGS_MAX_BYTES:
        raise RuntimeError(f"payload.kernel_args is {nbytes} bytes (limit < {BOOTARGS_MAX_BYTES})")
    print(f"[PASS] board.toml: payload.kernel_args length = {nbytes}/{BOOTARGS_MAX_BYTES} bytes")


def check_python_syntax() -> None:
    targets = [
        ROOT / "firmware/liuqinPkg/DeviceBuild.py",
        ROOT / "scripts/ci/privacy-scan.py",
        ROOT / "scripts/offline-check.py",
    ]
    for path in targets:
        py_compile.compile(str(path), doraise=True)
    print(f"[PASS] py_compile: {len(targets)} Python files valid")


def check_porting_record(unixnu_dir: Path) -> None:
    tool = unixnu_dir / "scripts/porting-record.py"
    if not tool.exists():
        raise RuntimeError(f"porting-record.py not found at {tool}")
    r = subprocess.run(
        [sys.executable, str(tool), "check", "--device", str(ROOT)],
        capture_output=True, text=True,
    )
    if r.returncode != 0:
        raise RuntimeError(f"porting-record.py check failed:\n{r.stdout}\n{r.stderr}")
    print(f"[PASS] porting-record.py: {r.stdout.strip() or 'ok'}")


def check_privacy() -> None:
    r = subprocess.run([sys.executable, str(ROOT / "scripts/ci/privacy-scan.py")], capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(f"privacy-scan.py failed:\n{r.stdout}\n{r.stderr}")
    print(f"[PASS] {r.stdout.strip()}")


def check_unixnu(unixnu_dir: Path, soc_dir: Path) -> None:
    r = subprocess.run(
        [sys.executable, str(unixnu_dir / "unixnu"), "status", "--json", "-D", str(ROOT),
         "--local-module", f"soc:sm8475={soc_dir}"],
        capture_output=True, text=True,
    )
    if r.returncode != 0:
        raise RuntimeError(f"unixnu status failed:\n{r.stderr}")
    print("[PASS] unixnu status --json: Format 2 manifest and patch queue resolved")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--soc-dir", type=Path, default=ROOT.parent / "UniXNU-sm8475-common")
    ap.add_argument("--unixnu-dir", type=Path, default=None)
    a = ap.parse_args()

    check_dtc(a.soc_dir / "dts")
    check_memory_map()
    check_bootargs()
    check_python_syntax()
    check_privacy()
    if a.unixnu_dir is not None:
        check_porting_record(a.unixnu_dir)
        check_unixnu(a.unixnu_dir, a.soc_dir)
    print("ALL OFFLINE CHECKS PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())
