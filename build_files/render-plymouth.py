#!/usr/bin/env python3
"""Render the pieces of the Oni Blue boot splash (Plymouth theme "oni-blue").

Usage: render-plymouth.py <oni-blue-mark-on-dark.svg> <theme dir>

The splash script (oni-blue.script) animates the mark piece by piece, as in the
Boot and Shutdown motions of branding/BRAND.md. Every piece is drawn on the same
400 x 400 canvas, centred on (200, 200), so the script stacks them without offsets:
  center.png            the open centre (two rings)
  comets.png            the three comets (rotated by the script)
  tick-N-off/on.png     the ticks (top, right, bottom, left), ring color / lit blue
  ring-00..23.png       the ring drawing in clockwise from 12 o'clock (23 = whole)
  wordmark.png          ONI BLUE • DX • (optional 3rd argument: the words-only wordmark SVG)
Needs rsvg-convert (librsvg2-tools).
"""
import math
import os
import re
import subprocess
import sys

SIZE = 384          # pixels per piece; the script scales down on small screens
FRAMES = 24         # ring draw-in frames
LIT = "#4F8DF5"     # Onibi blue (BRAND.md): a lit tick

src, out = sys.argv[1], sys.argv[2]
svg = open(src).read()
os.makedirs(out, exist_ok=True)

ring = re.search(r'<circle cx="200" cy="200" r="146"[^>]*/>', svg).group(0)
ticks = re.findall(r'<line [^>]*stroke-width="16"[^>]*/>', svg)
comets = re.findall(r'<path [^>]*/>', svg)
center = re.findall(r'<circle cx="200" cy="200" r="(?:39\.68|24\.32)"[^>]*/>', svg)
assert len(ticks) == 4 and len(comets) == 9 and len(center) == 2, "logo shape changed; update render-plymouth.py"


def render(name, body):
    doc = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 400" width="400" height="400">{body}</svg>'
    path = os.path.join(out, name + ".svg")
    with open(path, "w") as f:
        f.write(doc)
    subprocess.run(["rsvg-convert", "-w", str(SIZE), "-h", str(SIZE), "-o", os.path.join(out, name + ".png"), path], check=True)
    os.remove(path)


render("center", "".join(center))
render("comets", "".join(comets))
for i, t in enumerate(ticks):
    render(f"tick-{i}-off", t)
    lit = re.sub(r'stroke="#[0-9A-Fa-f]+"', f'stroke="{LIT}"', t).replace('stroke-width="16"', 'stroke-width="20"')
    render(f"tick-{i}-on", lit)

# The ring drawing in: clip it to a wedge that opens clockwise from 12 o'clock.
for k in range(FRAMES):
    frac = (k + 1) / FRAMES
    if frac >= 1:
        render(f"ring-{k:02d}", ring)
        continue
    a = 2 * math.pi * frac
    x, y = 200 + 220 * math.sin(a), 200 - 220 * math.cos(a)
    large = 1 if frac > 0.5 else 0
    wedge = f"M200,200 L200,-20 A220,220 0 {large} 1 {x:.2f},{y:.2f} Z"
    render(f"ring-{k:02d}", f'<defs><clipPath id="w"><path d="{wedge}"/></clipPath></defs><g clip-path="url(#w)">{ring}</g>')

# The words of the lockup (ONI BLUE • DX •), at the mark's scale: the mark is 344 of
# the 400-unit canvas, and so is the words file's height.
if len(sys.argv) > 3:
    subprocess.run(["rsvg-convert", "-h", str(round(SIZE * 344 / 400)), "-o", os.path.join(out, "wordmark.png"), sys.argv[3]], check=True)

print("rendered", len(os.listdir(out)), "splash pieces into", out)
