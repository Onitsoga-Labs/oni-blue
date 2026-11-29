#!/usr/bin/env python3
"""Copy the current mark into the welcome guide (system_files/usr/share/oni-blue/guide).

Run it after build_logo.py whenever the logo changes. The guide keeps the mark split into
parts so it can move them: #m-frame (ring and dots), #m-comets and #m-center in
index.html. Their light/dark color comes from the guide's --mark-ring. icon.svg is
the app icon.
"""
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
GUIDE = os.path.join(HERE, "..", "..", "system_files", "usr", "share", "oni-blue", "guide")

mark = open(os.path.join(HERE, "oni-blue-mark-on-dark.svg")).read()
INK = 'style="stroke:var(--mark-ring,#F3ECE0)"'
ring = "".join(re.findall(r'<path class="ring"[^>]*/>', mark)).replace('stroke="#F3ECE0"', INK)
# "mdot", not "dot": the guide's own CSS already has a .dot
dots = ("".join(re.findall(r'<circle class="dot"[^>]*/>', mark))
        .replace('class="dot"', 'class="mdot"')
        .replace('fill="#F3ECE0"', 'style="fill:var(--mark-ring,#F3ECE0)"'))
comets = "".join(re.findall(r'<path fill=[^>]*/>', mark))
center = "".join(re.findall(r'<circle class="center"[^>]*/>', mark)).replace('stroke="#F3ECE0"', INK)
assert ring.count("<path") == 4 and dots.count("<circle") == 4, "ring or dots changed; update this script"
assert comets.count("<path") == 9 and center.count("<circle") == 2, "comets or centre changed; update this script"

page = os.path.join(GUIDE, "index.html")
html = open(page).read()
for gid, body in (("m-frame", ring + dots), ("m-comets", comets), ("m-center", center)):
    html, n = re.subn(rf'<g id="{gid}">.*?</g>(?=\n|<g id=|</defs>)', lambda _: f'<g id="{gid}">{body}</g>', html, count=1, flags=re.S)
    assert n == 1, f"#{gid} not found in index.html"
open(page, "w").write(html)

with open(os.path.join(GUIDE, "icon.svg"), "w") as f:
    f.write(open(os.path.join(HERE, "oni-blue-app-icon.svg")).read())
print("guide mark and icon updated")
