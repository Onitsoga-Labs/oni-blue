#!/usr/bin/env python3
"""Make the comets-only marks from the knockouts: the three comets and the open
centre, without the ring and ticks, cropped tight.

For small theme-tinted spots in the desktop: the DMS launcher button, the lock
screen and user cards. DMS tints them with the theme color (one color, so the
whole mark takes it). Keeps every detail of the knockout fire.

Run after build_logo.py:  python3 branding/logo/build_comets.py
"""
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
PAIRS = [("oni-blue-mark-white", "oni-blue-comets-white"),
         ("oni-blue-mark-black", "oni-blue-comets-black")]

for src, dst in PAIRS:
    svg = open(os.path.join(HERE, src + ".svg")).read()
    # The ring is the one circle of radius 146; the ticks are the four 16-wide lines.
    svg, rings = re.subn(r'<circle cx="200" cy="200" r="146"[^>]*/>', "", svg)
    svg, ticks = re.subn(r'<line [^>]*stroke-width="16"[^>]*/>', "", svg)
    assert rings == 1 and ticks == 4, f"{src}: unexpected shape ({rings} rings, {ticks} ticks)"
    # Crop to the comets plus a small margin, centred on the mark.
    coords = re.findall(r"([0-9.]+),([0-9.]+)", " ".join(re.findall(r' d="([^"]+)"', svg)))
    r = max(abs(float(v) - 200) for xy in coords for v in xy) + 6
    svg = re.sub(r'viewBox="[^"]*"', f'viewBox="{200 - r:.1f} {200 - r:.1f} {2 * r:.1f} {2 * r:.1f}"', svg, count=1)
    with open(os.path.join(HERE, dst + ".svg"), "w") as f:
        f.write(svg)
    print("wrote", dst + ".svg")
