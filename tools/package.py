#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Make the SD card ZIP: dist plus the bit-reversed bitstream. No ROMs.
Usage: package.py ap_core.rbf out.zip"""
import json
import sys
import zipfile
from pathlib import Path

REV = bytes(int(f"{n:08b}"[::-1], 2) for n in range(256))
dist = Path(__file__).resolve().parent.parent / "dist"
core = next((dist / "Cores").iterdir())

bitstream = Path(sys.argv[1]).read_bytes().translate(REV)
if not 256 * 1024 < len(bitstream) < 8 * 1024 * 1024:
    sys.exit("unexpected bitstream size %d" % len(bitstream))
for f in dist.rglob("*.json"):
    json.loads(f.read_text())

with zipfile.ZipFile(sys.argv[2], "w", zipfile.ZIP_DEFLATED) as z:
    for f in sorted(dist.rglob("*")):
        if f.is_file():
            if f.suffix.lower() in (".rom", ".zip", ".rbf"):
                sys.exit("forbidden file in dist: %s" % f)
            z.write(f, f.relative_to(dist).as_posix())
    z.writestr("Cores/%s/bitstream.rbf_r" % core.name, bitstream)
print("wrote", sys.argv[2])
