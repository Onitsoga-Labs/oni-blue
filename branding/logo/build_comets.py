#!/usr/bin/env python3
"""Make the comets-only marks from the knockouts: the three comets and the open
centre, without the ring and dots, cropped tight.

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
    # The ring is four arcs and the four dots sit in its gaps; build_logo.py tags them by class.
    svg, rings = re.subn(r'<path class="ring"[^>]*/>', "", svg)
    svg, dots = re.subn(r'<circle class="dot"[^>]*/>', "", svg)
    assert rings == 4 and dots == 4, f"{src}: unexpected shape ({rings} arcs, {dots} dots)"
    # Crop to the comets plus a small margin, centred on the mark.
    coords = re.findall(r"([0-9.]+),([0-9.]+)", " ".join(re.findall(r' d="([^"]+)"', svg)))
    r = max(abs(float(v) - 200) for xy in coords for v in xy) + 6
    svg = re.sub(r'viewBox="[^"]*"', f'viewBox="{200 - r:.1f} {200 - r:.1f} {2 * r:.1f} {2 * r:.1f}"', svg, count=1)
    with open(os.path.join(HERE, dst + ".svg"), "w") as f:
        f.write(svg)
    print("wrote", dst + ".svg")

# Solid comets: the same comets filled in, for the small DMS logo spots (launcher
# button, avatar badge, lock screen). At 13-20 px the knockout's thin outlines blur
# together; filled shapes stay crisp. Owner-approved exception to "full detail only",
# for these spots only. Installed as the `oni-blue-logo` icon (os-release LOGO=).
for color in ("white", "black"):
    src = f"oni-blue-comets-{color}.svg"
    svg = open(os.path.join(HERE, src)).read()
    svg, holes = re.subn(r'<path fill="#000" d="[^"]*"/>', "", svg)   # the knockouts
    assert holes == 3, f"{src}: expected 3 knockouts, found {holes}"
    fill = "#FFFFFF" if color == "white" else "#000000"
    # The open centre's two rings: thicken the outer one and fill in the inner one.
    rings = re.findall(r'<circle class="center" cx="200" cy="200" r="([0-9.]+)"[^>]*stroke-width="([0-9.]+)"/>', svg)
    assert len(rings) == 2, f"{src}: centre rings changed"
    (r_out, w), (r_in, _) = sorted(rings, key=lambda x: -float(x[0]))
    k = float(w) / 8.64                     # the logo's scale against its original 400-unit settings
    svg = svg.replace(f'r="{r_out}" fill="none" stroke="{fill}" stroke-width="{w}"', f'r="{r_out}" fill="none" stroke="{fill}" stroke-width="{10 * k:.2f}"')
    svg = re.sub(rf'<circle class="center" cx="200" cy="200" r="{re.escape(r_in)}"[^>]*/>', f'<circle class="center" cx="200" cy="200" r="{16 * k:.2f}" fill="{fill}"/>', svg)
    dst = f"oni-blue-comets-solid-{color}.svg"
    with open(os.path.join(HERE, dst), "w") as f:
        f.write(svg)
    print("wrote", dst)
