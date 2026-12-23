#!/usr/bin/env python3
"""Mirrors the project into a copy for the browser export, with scanned textures cut to a size a browser
can download and hold: at most LIMIT pixels wide and lossy. Used by tools/export_web.sh.

Usage: web_copy.py <project folder> <copy folder>
"""
import os
import pathlib
import re
import shutil
import subprocess
import sys

LIMIT = 512
QUALITY = 0.75
# Small pictures (icons, UI) stay as they are.
MIN_BYTES = 15_000


def for_web(text: str) -> str:
    text = re.sub(r"^compress/mode=\d+$", "compress/mode=1", text, flags=re.M)
    text = re.sub(r"^compress/lossy_quality=.*$", f"compress/lossy_quality={QUALITY}", text, flags=re.M)
    return re.sub(r"^process/size_limit=\d+$", f"process/size_limit={LIMIT}", text, flags=re.M)


def main() -> None:
    root, copy = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    copy.mkdir(parents=True, exist_ok=True)
    listed = subprocess.run(["git", "ls-files", "-co", "--exclude-standard", "-z"], cwd=root, check=True,
                            capture_output=True, text=True).stdout.split("\0")
    wanted = {f for f in listed if f and (root / f).is_file()}
    for name in wanted:
        src, dst = root / name, copy / name
        data = src.read_bytes()
        picture = src.with_suffix("") if name.endswith(".import") else None
        if picture and b'importer="texture"' in data and picture.exists() and picture.stat().st_size >= MIN_BYTES:
            data = for_web(data.decode()).encode()
        if not dst.exists() or dst.read_bytes() != data:
            dst.parent.mkdir(parents=True, exist_ok=True)
            dst.write_bytes(data)
    for folder, dirs, files in os.walk(copy):
        dirs[:] = [d for d in dirs if d not in (".godot", ".tools")]
        for f in files:
            path = pathlib.Path(folder) / f
            if str(path.relative_to(copy)) not in wanted:
                path.unlink()
    tools = copy / ".tools"
    if not tools.exists():
        tools.symlink_to((root / ".tools").resolve(), target_is_directory=True)


if __name__ == "__main__":
    main()
