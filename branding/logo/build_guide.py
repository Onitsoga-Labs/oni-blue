#!/usr/bin/env python3
"""Builds the diagram sheets in branding/logo/guide/ from the logo SVGs. Run build_logo.py first.

    python3 branding/logo/build_guide.py
"""
import os, re, sys, itertools

LOGO = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(LOGO, "guide")
os.makedirs(OUT, exist_ok=True)
FONT = "'Plus Jakarta Sans', Inter, 'Segoe UI', system-ui, sans-serif"
HEAD = "Outfit, 'Plus Jakarta Sans', Inter, system-ui, sans-serif"
uid = itertools.count()

def inner(name):
    s = open(os.path.join(LOGO, name)).read()
    body = s.split("</title>", 1)[1].rsplit("</svg>", 1)[0]
    vb = re.search(r'viewBox="([^"]+)"', s).group(1).split()
    n = next(uid)
    body = body.replace('id="fire"', f'id="fire{n}"').replace("url(#fire)", f"url(#fire{n})")
    return body, [float(v) for v in vb]

def place(name, x, y, size):
    """Put a logo file's artwork in a size x size box at x, y."""
    body, (vx, vy, vw, vh) = inner(name)
    k = size / vw
    return f'<g transform="translate({x} {y}) scale({k:.5f}) translate({-vx} {-vy})">{body}</g>'

def svg(w, h, content, bg="#0A1020"):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}">'
            f'<rect width="{w}" height="{h}" rx="24" fill="{bg}"/>{content}</svg>\n')

def text(x, y, s, size=16, fill="#F3ECE0", weight=500, anchor="start", family=FONT):
    s = s.replace("&", "&amp;")
    return f'<text x="{x}" y="{y}" font-family="{family}" font-size="{size}" font-weight="{weight}" fill="{fill}" text-anchor="{anchor}">{s}</text>'

def save(name, content):
    open(os.path.join(OUT, name), "w").write(content)

# ---------- anatomy ----------
# mark file viewBox is 28..372 (344 units); place it 440 px wide, so 1 unit = 440/344 px
MX, MY, MS = 40, 40, 440
k = MS / 344
def mp(x, y): return (MX + (x - 28) * k, MY + (y - 28) * k)
import math
def P(r, a):
    t = math.radians(a); return (200 + r * math.cos(t), 200 + r * math.sin(t))
callouts = [
    (P(153, -45), "Four dots", "Easy, stable, fast, secure. Loosely."),
    (P(92, -90), "Comet: now", "The version you're running."),
    (P(153, 10), "The ring", "From the Onitsoga badge. The family name."),
    (P(92, 30), "Comet: before", "Ahead: the version you can roll back to."),
    ((200 + 26, 200 + 26), "Open center", "Your files. Updates never touch them."),
    (P(92, 150), "Comet: next", "Trails behind: the update waiting."),
]
rows = ""
lx = 560
for i, ((px, py), title, note) in enumerate(callouts):
    ty = 78 + i * 74
    ax, ay = mp(px, py)
    rows += (f'<circle cx="{ax:.1f}" cy="{ay:.1f}" r="6" fill="#E3A649" stroke="#0A1020" stroke-width="2"/>'
             f'<polyline points="{ax:.1f},{ay:.1f} {lx - 24},{ty - 6} {lx - 8},{ty - 6}" fill="none" stroke="#E3A649" stroke-width="1.5"/>'
             + text(lx, ty, title, 20, weight=700, family=HEAD) + text(lx, ty + 24, note, 15, "#8E9DBF"))
arrow = text(MX + MS / 2, MY + MS + 34, "The comets move clockwise. Each band of fire is a flat solid color.", 15, "#8E9DBF", anchor="middle")
save("anatomy.svg", svg(1000, 560, place("oni-blue-mark-on-dark.svg", MX, MY, MS) + rows + arrow))

# ---------- clear space ----------
# X = 44 units = 1/8 of the mark width (344), about 1.5 times the ring's thickness
S = 344
k = S / 344
X = 44 * k
ox, oy = 60 + X, 60 + X
cs = (f'<rect x="60" y="60" width="{S + 2 * X}" height="{S + 2 * X}" fill="none" stroke="#E3A649" stroke-width="2" stroke-dasharray="8 6"/>'
      f'<rect x="{ox}" y="{oy}" width="{S}" height="{S}" fill="none" stroke="#8E9DBF" stroke-width="1" stroke-dasharray="3 5"/>'
      + place("oni-blue-mark-on-dark.svg", ox, oy, S)
      # X markers on all four sides
      + "".join(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="#E3A649" opacity=".28"/>' for x, y, w, h in [
          (60, 60, S + 2 * X, X), (60, oy + S, S + 2 * X, X), (60, oy, X, S), (ox + S, oy, X, S)])
      + text(60 + X / 2, oy + S / 2 + 6, "X", 18, "#E3A649", 700, "middle")
      + text(ox + S + X / 2, oy + S / 2 + 6, "X", 18, "#E3A649", 700, "middle")
      + text(ox + S / 2, 60 + X / 2 + 6, "X", 18, "#E3A649", 700, "middle")
      + text(ox + S / 2, oy + S + X / 2 + 6, "X", 18, "#E3A649", 700, "middle"))
side = 60 + S + 2 * X + 50
cs += (text(side, 120, "Clear space", 24, weight=700, family=HEAD)
       + text(side, 156, "X is 1/8 of the mark's width,", 16, "#8E9DBF")
       + text(side, 180, "about one and a half ring widths.", 16, "#8E9DBF")
       + text(side, 220, "Keep at least X empty on every side.", 16)
       + text(side, 244, "No text, edges or other logos inside it.", 16)
       + text(side, 290, "Placed next to the wordmark, the gap", 16, "#8E9DBF")
       + text(side, 314, "between them is also X.", 16, "#8E9DBF"))
save("clear-space.svg", svg(int(side + 400), int(S + 2 * X + 120), cs))

# ---------- grounds: which file goes on which background ----------
grounds = [
    ("#0A1020", "Yoru night", "mark-on-dark", "oni-blue-mark-on-dark.svg", "#F3ECE0", "Best"),
    ("#121D36", "Ai indigo", "mark-on-dark", "oni-blue-mark-on-dark.svg", "#F3ECE0", "Good"),
    ("#F3ECE0", "Washi cream", "mark-on-light", "oni-blue-mark-on-light.svg", "#0F1B31", "Good"),
    ("#FFFFFF", "White", "mark-on-light", "oni-blue-mark-on-light.svg", "#0F1B31", "Good"),
    ("#4F8DF5", "Onibi blue", "mark-black", "oni-blue-mark-black.svg", "#0A1020", "One color only"),
    ("#000000", "Black", "mark-white", "oni-blue-mark-white.svg", "#FFFFFF", "Good"),
]
T, G = 220, 24
g = ""
for i, (bg, name, short, f, fg, verdict) in enumerate(grounds):
    x = 30 + i * (T + G)
    g += (f'<rect x="{x}" y="30" width="{T}" height="{T + 90}" rx="18" fill="{bg}" stroke="#2A3A63"/>'
          + place(f, x + 30, 52, T - 60)
          + text(x + 18, T + 64, name, 17, fg, 700, family=HEAD)
          + text(x + 18, T + 88, short + ".svg", 13, fg)
          + text(x + 18, T + 108, verdict, 13, fg, 600))
save("grounds.svg", svg(30 * 2 + 6 * T + 5 * G, T + 150, g, "#0D1528"))

# ---------- palette ----------
pal = [
    ("#0A1020", "Yoru", "Night", "Base ground, boot, login", "#F3ECE0"),
    ("#121D36", "Ai", "Indigo", "Panels, cards, app tile", "#F3ECE0"),
    ("#8E9DBF", "Kiri", "Mist", "Secondary text", "#0A1020"),
    ("#F3ECE0", "Washi", "Cream", "The ring on dark. From Onitsoga", "#0A1020"),
    ("#0F1B31", "Sumi", "Ink navy", "The ring on light", "#F3ECE0"),
    ("#2B5FD0", "Ao", "Deep fire", "Outer band of each comet", "#F3ECE0"),
    ("#4F8DF5", "Onibi", "Fire", "Middle band. The one accent", "#0A1020"),
    ("#E4EEFF", "Shin", "Core", "Inner band of each comet", "#0A1020"),
]
W2, H2 = 230, 170
p = ""
for i, (hexv, jp, en, use, fg) in enumerate(pal):
    x = 30 + (i % 4) * (W2 + 20); y = 30 + (i // 4) * (H2 + 20)
    p += (f'<rect x="{x}" y="{y}" width="{W2}" height="{H2}" rx="16" fill="{hexv}" stroke="#2A3A63"/>'
          + text(x + 18, y + 40, f"{jp} · {en}", 20, fg, 700, family=HEAD)
          + text(x + 18, y + 70, hexv, 16, fg, 500, family="'JetBrains Mono', ui-monospace, monospace")
          + text(x + 18, y + H2 - 22, use, 13, fg))
save("palette.svg", svg(30 * 2 + 4 * W2 + 3 * 20, 30 * 2 + 2 * H2 + 20, p, "#0D1528"))

# ---------- misuse ----------
body, _ = inner("oni-blue-mark-on-dark.svg")
def tile(i, content, label, bg="#0A1020", sub="#8E9DBF", head="#F3ECE0"):
    x = 30 + (i % 3) * 290; y = 30 + (i // 3) * 330
    cross = (f'<g stroke="#E25C5C" stroke-width="5" stroke-linecap="round">'
             f'<line x1="{x + 228}" y1="{y + 18}" x2="{x + 252}" y2="{y + 42}"/><line x1="{x + 252}" y1="{y + 18}" x2="{x + 228}" y2="{y + 42}"/></g>')
    return (f'<rect x="{x}" y="{y}" width="270" height="310" rx="18" fill="{bg}" stroke="#2A3A63"/>'
            f'<svg x="{x + 35}" y="{y + 30}" width="200" height="200" viewBox="28 28 344 344" overflow="visible">{content}</svg>'
            + cross + text(x + 135, y + 268, label[0], 16, head, 700, "middle", HEAD)
            + text(x + 135, y + 292, label[1], 13, sub, anchor="middle"))
recolor = body.replace("#2B5FD0", "#B8452B").replace("#4F8DF5", "#E3A649").replace("#E4EEFF", "#FFE7B8")
grad = ('<defs><linearGradient id="bad" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#8AB6FF"/><stop offset="1" stop-color="#1A2C8A"/></linearGradient></defs>'
        + body.replace('fill="#2B5FD0"', 'fill="url(#bad)"').replace('fill="#4F8DF5"', 'fill="url(#bad)"').replace('fill="#E4EEFF"', 'fill="url(#bad)"'))
mirror = f'<g transform="translate(400 0) scale(-1 1)">{body}</g>'
stretch = f'<g transform="translate(-60 0) scale(1.3 1)">{body}</g>'
noring = re.sub(r'<(?:path class="ring"|circle class="dot")[^>]*/>', "", body)
mi = (tile(0, recolor, ("Don't recolor the fire", "Amber and gold are for Labs and Digital."))
      + tile(1, grad, ("Don't add gradients", "Every band is one flat color."))
      + tile(2, mirror, ("Don't flip it", "The comets always move clockwise."))
      + tile(3, stretch, ("Don't stretch or squash", "Scale it evenly, always."))
      + tile(4, noring, ("Don't drop the ring", "It stops looking like family."))
      + tile(5, body, ("Don't use full color on blue", "The fire sinks in. Use one color."), "#4F8DF5", "#0A1020", "#0A1020"))
save("misuse.svg", svg(30 * 2 + 3 * 270 + 2 * 20, 30 * 2 + 2 * 310 + 20, mi, "#0D1528"))

# ---------- version line-up ----------
vers = [
    ("oni-blue-mark-on-dark.svg", "#0A1020", "Mark · on dark", "#F3ECE0"),
    ("oni-blue-mark-on-light.svg", "#F3ECE0", "Mark · on light", "#0F1B31"),
    ("oni-blue-mark-white.svg", "#000000", "Knockout · white", "#FFFFFF"),
    ("oni-blue-mark-black.svg", "#FFFFFF", "Knockout · black", "#000000"),
    ("oni-blue-app-icon.svg", "#0D1528", "App icon", "#F3ECE0"),
    ("oni-blue-small-on-dark.svg", "#0A1020", "Small · on dark", "#F3ECE0"),
    ("oni-blue-small-on-light.svg", "#F3ECE0", "Small · on light", "#0F1B31"),
    ("oni-blue-app-icon-small.svg", "#0D1528", "Small app icon", "#F3ECE0"),
]
V = 200
v = ""
for i, (f, bg, label, fg) in enumerate(vers):
    x = 30 + (i % 4) * (V + 20); y = 30 + (i // 4) * (V + 70)
    v += (f'<rect x="{x}" y="{y}" width="{V}" height="{V + 50}" rx="16" fill="{bg}" stroke="#2A3A63"/>'
          + place(f, x + 24, y + 20, V - 48) + text(x + V / 2, y + V + 22, label, 15, fg, 700, "middle", HEAD))
save("versions.svg", svg(30 * 2 + 4 * V + 3 * 20, 30 * 2 + 2 * (V + 50) + 20, v, "#0D1528"))
print(sorted(os.listdir(OUT)))
