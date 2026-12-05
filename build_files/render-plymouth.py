#!/usr/bin/env python3
"""Render the pieces of the ONI BLUE boot splash (Plymouth theme "oni-blue").

Usage: render-plymouth.py <oni-blue-mark-on-dark.svg> <theme dir>

The splash script (oni-blue.script) animates the mark piece by piece, as in the
Boot and Shutdown motions of branding/BRAND.md. Every piece is drawn on the same
400 x 400 canvas, centred on (200, 200), so the script stacks them without offsets:
  center.png            the open centre (two rings)
  comets.png            the three comets (rotated by the script)
  tick-N-off/on.png     the four dots (top right, bottom right, bottom left, top left),
                        ring color / lit blue. Still called ticks here and in the script
  ring-00..23.png       the ring drawing in clockwise from its top-left gap (23 = whole)
  field/bullet/caret    the password box, its dots and its blinking caret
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
LIT = "#4F8DF5"     # Onibi blue (BRAND.md): a lit dot

src, out = sys.argv[1], sys.argv[2]
svg = open(src).read()
os.makedirs(out, exist_ok=True)

# build_logo.py tags the frame's pieces by class; the comets are the untagged paths.
arcs = re.findall(r'<path class="ring"[^>]*/>', svg)
ticks = re.findall(r'<circle class="dot"[^>]*/>', svg)
comets = re.findall(r'<path fill=[^>]*/>', svg)
center = re.findall(r'<circle class="center"[^>]*/>', svg)
assert len(arcs) == 4 and len(ticks) == 4 and len(comets) == 9 and len(center) == 2, "logo shape changed; update render-plymouth.py"
ring = "".join(arcs)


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
    # A lit dot turns blue and grows by a quarter (BRAND.md: ticks get heavier as they light)
    r = float(re.search(r' r="([0-9.]+)"', t).group(1))
    lit = re.sub(r'fill="#[0-9A-Fa-f]+"', f'fill="{LIT}"', t).replace(f' r="{r:.1f}"', f' r="{r * 1.25:.1f}"')
    render(f"tick-{i}-on", lit)

# The ring drawing in: clip it to a wedge that opens clockwise from the top-left gap,
# so the top arc draws first and no frame starts mid-arc.
START = -math.pi / 4
sx, sy = 200 + 220 * math.sin(START), 200 - 220 * math.cos(START)
for k in range(FRAMES):
    frac = (k + 1) / FRAMES
    if frac >= 1:
        render(f"ring-{k:02d}", ring)
        continue
    a = START + 2 * math.pi * frac
    x, y = 200 + 220 * math.sin(a), 200 - 220 * math.cos(a)
    large = 1 if frac > 0.5 else 0
    wedge = f"M200,200 L{sx:.2f},{sy:.2f} A220,220 0 {large} 1 {x:.2f},{y:.2f} Z"
    render(f"ring-{k:02d}", f'<defs><clipPath id="w"><path d="{wedge}"/></clipPath></defs><g clip-path="url(#w)">{ring}</g>')

# The password box: a field, one dot per typed character and a caret. Drawn as
# pictures, not text, so they show even when the boot font lacks a glyph.
def render_px(name, w, h, body):
    path = os.path.join(out, name + ".svg")
    with open(path, "w") as f:
        f.write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}">{body}</svg>')
    subprocess.run(["rsvg-convert", "-w", str(w), "-h", str(h), "-o", os.path.join(out, name + ".png"), path], check=True)
    os.remove(path)


render_px("field", 360, 48, '<rect x="1" y="1" width="358" height="46" rx="14" fill="#121A2E" stroke="#4F8DF5" stroke-width="2"/>')
render_px("bullet", 12, 12, '<circle cx="6" cy="6" r="5" fill="#F3ECE0"/>')
render_px("caret", 3, 22, '<rect width="3" height="22" rx="1.5" fill="#4F8DF5"/>')

# The words of the lockup (ONI BLUE • DX •), at the mark's scale: the mark is 344 of
# the 400-unit canvas, and so is the words file's height.
if len(sys.argv) > 3:
    subprocess.run(["rsvg-convert", "-h", str(round(SIZE * 344 / 400)), "-o", os.path.join(out, "wordmark.png"), sys.argv[3]], check=True)

print("rendered", len(os.listdir(out)), "splash pieces into", out)
