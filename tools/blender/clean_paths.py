"""Takes the folder names of this computer out of the exported Blender files (same length, so nothing moves).

python tools/blender/clean_paths.py assets_src/levels/*
"""
import io
import re
import sys

import zstandard

ZSTD = b"\x28\xb5\x2f\xfd"
PATH = re.compile(rb"[A-Z]:[\\/]Users[\\/][ -~]*")

for name in sys.argv[1:]:
    with open(name, "rb") as f:
        data = f.read()
    packed = data[:4] == ZSTD
    if packed:
        data = zstandard.ZstdDecompressor().stream_reader(io.BytesIO(data), read_across_frames=True).read()
    clean, n = PATH.subn(lambda m: b"//" + b"_" * (len(m[0]) - 2), data)
    if n:
        with open(name, "wb") as f:
            f.write(zstandard.ZstdCompressor(level=9).compress(clean) if packed else clean)
    print(name, n, "paths removed")
