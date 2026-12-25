#!/usr/bin/env python3
"""Demodulates the chroma dumped by tb.sv as a TV does: phase and level against the burst."""
import math, subprocess, sys

COLORS = [("red", 1, 0, 0), ("green", 0, 1, 0), ("blue", 0, 0, 1),
          ("yellow", 1, 1, 0), ("cyan", 0, 1, 1), ("magenta", 1, 0, 1)]

def run(inc, pal, burst, hsw, length):
    start, end_n, end_p = burst
    word = start << 20 | end_n << 10 | end_p
    subprocess.run(["./obj_dir/Vtb", f"+inc={inc}", f"+pal={pal}", f"+burst={word}",
                    f"+hsw={hsw}", f"+len={length}"], check=True, capture_output=True)
    lines = {}
    for row in open("c.txt"):
        line, i, n, c = map(int, row.split())
        lines.setdefault(line, []).append((i, n, c - 128))
    w = 2 * math.pi * inc / 2 ** 40
    def demod(samples):
        z = sum(c * complex(math.cos(w * n), -math.sin(w * n)) for _, n, c in samples)
        return 2 * z / len(samples)
    worst_hue = worst_sat = 0.0
    length_seen = 0
    for line in range(2, 24):
        data = lines[line]
        on = [i for i, _, c in data if i < 700 and abs(c) > 8]
        length_seen = max(length_seen, on[-1] - on[0] + 1)
        burst_z = demod([s for s in data if on[0] + 8 <= s[0] < on[-1] - 8])
        pic = demod([s for s in data if 800 <= s[0] < 2900])
        name, r, g, b = COLORS[(line // 2) % 6]
        y = 0.299 * r + 0.587 * g + 0.114 * b
        u, v = 0.492 * (b - y), 0.877 * (r - y)
        rel = math.degrees(math.atan2((pic / burst_z).imag, (pic / burst_z).real))
        hue = math.degrees(math.atan2(v, u))
        if pal:
            # burst at +135 / -135 degrees from U, V inverted on the alternate lines
            diffs = [(rel - (s * hue - s * 135) + 180) % 360 - 180 for s in (1, -1)]
            err = min(diffs, key=abs)
            want = math.hypot(u, v) / (0.15 / 0.7)
        else:
            err = (rel - (hue - 180) + 180) % 360 - 180
            want = math.hypot(u, v) / 0.20
        sat = abs(pic) / abs(burst_z) / want - 1
        worst_hue = max(worst_hue, abs(err))
        worst_sat = max(worst_sat, abs(sat))
    return worst_hue, worst_sat, length_seen


# the settings of target/pocket/am_yc.sv, as the RTL holds them
import os, re

CLOCK = [52263896, 53600000, 315e6 / 88 * 3328 / 227.5, 4433618.75 * 3328 / 281.75]
CYCLES = {(2, 0): 227.5, (3, 1): 281.75}
FSC = [315e6 / 88, 4433618.75]

def settings():
    text = open(os.path.join("..", "..", "target", "pocket", "am_yc.sv")).read()
    inc = {(int(s, 2), int(p)): int(v) for s, p, v in re.findall(r"3'b(\d\d)_(\d): phase_inc <= 40'd(\d+);", text)}
    burst = {(int(n), int(r), int(p)): (int(a), int(b), int(c))
             for n, r, p, a, b, c in re.findall(r"3'b(\d)_(\d)_(\d): burst <= \{7'd(\d+), 10'd(\d+), +10'd(\d+)\};", text)}
    assert len(inc) == 8 and len(burst) == 8
    return inc, burst

def main():
    inc, burst = settings()
    errors = 0
    # (speed, rotated): every case in use. Rotated raster: 871936 / 262.5 clocks per line.
    for speed, rot in ((0, 0), (0, 1), (1, 0), (1, 1), (2, 0), (3, 0)):
        for pal in ((0,) if speed == 2 else (1,) if speed == 3 else (0, 1)):
            clock = CLOCK[speed]
            hsw, length = (246, 3322) if rot else (256, 3328)
            step = inc[speed, pal]
            fsc = step * clock / 2 ** 40
            want = CYCLES.get((speed, pal))
            if want is not None:
                ok_f = abs(step * 3328 / 2 ** 40 - want) < 1e-6 and abs(fsc / FSC[pal] - 1) < 1e-6
            else:
                ok_f = abs(fsc / FSC[pal] - 1) < 1e-6
            b = burst[int(speed == 1), rot, pal]
            hue, sat, seen = run(step, pal, b, hsw, length)
            start_us = (hsw + b[0]) / clock * 1e6
            cycles = seen * fsc / clock
            ok = ok_f and hue < 4 and sat < 0.08 and abs(start_us - (5.6 if pal else 5.3)) < 0.1 \
                and abs(cycles - (10 if pal else 9)) < 0.6
            errors += not ok
            print(f"speed {speed} {'rotated' if rot else 'native '} {'PAL ' if pal else 'NTSC'}: "
                  f"subcarrier {fsc / 1e6:.6f} MHz, burst at {start_us:.2f} us, {cycles:.1f} cycles, "
                  f"hue error {hue:.1f} deg, saturation error {sat * 100:.1f} %  {'ok' if ok else 'FAIL'}")
    print("FAIL" if errors else "PASS")
    sys.exit(bool(errors))

if __name__ == "__main__":
    main()
