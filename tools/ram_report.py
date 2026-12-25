#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Print the block RAM use of each memory, from the "RAM Summary" of a Quartus map
report, as GitHub annotations.  Usage: ram_report.py alphamission_pocket.map.rpt"""
import re
import sys
from pathlib import Path

lines = Path(sys.argv[1]).read_text(errors="replace").splitlines()
rams, header, inside = [], None, False
for line in lines:
    if re.match(r";\s*Analysis & Synthesis RAM Summary", line):
        inside, header = True, None
        continue
    if not inside:
        continue
    if line.startswith(";"):
        cells = [c.strip() for c in line.strip(";").split(";")]
        if header is None:
            header = cells
        elif len(cells) == len(header):
            rams.append(dict(zip(header, cells)))
    elif header and not line.startswith("+"):
        break

out, total = [], 0
for r in rams:
    bits = int(re.sub(r"\D", "", r.get("Size", "0")) or 0)
    name = re.sub(r"\|altsyncram.*", "", r["Name"])
    name = "|".join(p.split(":")[-1] for p in name.split("|")[1:])
    shape = "x".join(r.get(k, "?") for k in ("Port A Depth", "Port A Width"))
    out.append((bits, f"{bits:>8} {shape:>10} {r.get('Type', '')[:5]:<5} {name[-75:]}"))
    total += bits
out.sort(reverse=True)
text = [t for _, t in out]
print(f"{len(rams)} memories, {total} bits")
print("\n".join(text))
for n in range(0, min(len(text), 150), 30):        # GitHub cuts long annotations
    body = f"{len(rams)} memories, {total} bits\n" + "\n".join(text[n:n + 30])
    print(f"::notice title=RAM {n // 30 + 1}::" + body.replace("%", "%25").replace("\n", "%0A"))
