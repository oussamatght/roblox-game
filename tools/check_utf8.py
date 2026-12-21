"""Encoding / line-ending gate for every text file Rojo or the tools read.

Usage:
    python tools/check_utf8.py          # report, exit 1 if anything is wrong
    python tools/check_utf8.py --fix    # repair in place (backs up originals to _backups/<ts>_check_utf8/)

Detects: UTF-8 BOM, UTF-16 (whole file or appended runs, e.g. PowerShell 5 `>>`), NUL bytes,
invalid UTF-8 (reports byte offset + context), CRLF line endings, missing final newline.
Fix strategy: strip BOM, decode UTF-16 runs, decode invalid bytes as Windows-1252, normalize to LF.
"""
from __future__ import annotations

import pathlib
import re
import shutil
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
EXTS = {".luau", ".lua", ".json", ".md", ".toml", ".txt", ".csv", ".rbxmx", ".py", ".ps1", ".yml", ".yaml"}
SKIP_DIRS = {"sourcemap.json", ".git", "_backups", "_trash", "build", "Packages", "node_modules"}
UTF16_RUN = re.compile(rb"(?:[\x09\x0a\x0d\x20-\x7e]\x00){4,}")


def files():
    for p in ROOT.rglob("*"):
        if p.is_file() and p.suffix.lower() in EXTS and not (set(p.relative_to(ROOT).parts) & SKIP_DIRS):
            yield p


def problems(b: bytes) -> list[str]:
    out = []
    if b.startswith(b"\xef\xbb\xbf"):
        out.append("UTF-8 BOM at 0")
    if b.startswith((b"\xff\xfe", b"\xfe\xff")):
        out.append("UTF-16 BOM at 0")
    if b"\x00" in b:
        out.append(f"NUL byte at {b.index(b'\x00')} (UTF-16 text?)")
    try:
        b.decode("utf-8")
    except UnicodeDecodeError as e:
        ctx = b[max(0, e.start - 20) : e.start + 10]
        out.append(f"invalid UTF-8 at byte {e.start}: {ctx!r}")
    if b"\r\n" in b:
        out.append(f"CRLF line endings ({b.count(b'\r\n')})")
    if b and not b.endswith(b"\n"):
        out.append("no final newline")
    return out


def repair(b: bytes) -> bytes:
    if b.startswith((b"\xff\xfe", b"\xfe\xff")):
        b = b.decode("utf-16").encode("utf-8")
    if b.startswith(b"\xef\xbb\xbf"):
        b = b[3:]
    # UTF-16LE runs appended inside an otherwise 8-bit file
    b = UTF16_RUN.sub(lambda m: m.group(0).decode("utf-16-le").encode("utf-8"), b)
    b = b.replace(b"\xff\xfe", b"").replace(b"\x00", b"")
    try:
        text = b.decode("utf-8")
    except UnicodeDecodeError:
        # salvage valid UTF-8 sequences, re-read the rest as Windows-1252
        text = b.decode("utf-8", errors="surrogateescape")
        text = "".join(
            bytes([ord(c) - 0xDC00]).decode("cp1252", errors="replace") if 0xDC80 <= ord(c) <= 0xDCFF else c for c in text
        )
    text = text.replace("\r\n", "\n").replace("\r", "\n")
    if text and not text.endswith("\n"):
        text += "\n"
    return text.encode("utf-8")


def main() -> int:
    fix = "--fix" in sys.argv
    bad = []
    backup = ROOT / "_backups" / (time.strftime("%Y-%m-%d_%H%M") + "_check_utf8")
    for p in files():
        b = p.read_bytes()
        issues = problems(b)
        if not issues:
            continue
        rel = p.relative_to(ROOT)
        if fix:
            dest = backup / rel
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(p, dest)
            p.write_bytes(repair(b))
            left = problems(p.read_bytes())
            print(f"fixed  {rel}: {', '.join(issues)}" + (f"  STILL: {left}" if left else ""))
            if left:
                bad.append(rel)
        else:
            print(f"BAD    {rel}: {'; '.join(issues)}")
            bad.append(rel)
    if bad:
        print(f"\n{len(bad)} file(s) with encoding problems" + ("" if fix else " - run with --fix"))
        return 1
    print("utf8 check OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
