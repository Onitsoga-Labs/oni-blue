#!/usr/bin/env python3
"""Builds every Oni Blue logo SVG in this folder. No dependencies beyond Python 3.

    python3 branding/logo/build_logo.py            # writes into branding/logo/
    python3 branding/logo/build_logo.py OUT_DIR    # writes somewhere else

All artwork is drawn on a 400 x 400 grid centred on (200, 200). Every shape is a
flat solid fill: no gradients, no transparency (the knockouts use a mask).
See branding/BRAND.md for what each file is for.
"""
import math, os, sys

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
os.makedirs(OUT, exist_ok=True)

# ---------- geometry ----------
CX = CY = 200
HEADS = [-90, 30, 150]          # comet heads: now (top), before (ahead), next (behind). They travel clockwise.
CARD = [-90, 0, 90, 180]        # the four ticks

def P(r, a):
    t = math.radians(a)
    return (CX + r * math.cos(t), CY + r * math.sin(t))

def f(x): return f"{x:.1f}"

# cosine taper: full width at the head, thinning toward the tail
swoosh = lambda w0, p=1.0: (lambda t: max(w0 * ((1 + math.cos(math.pi * t)) / 2) ** p, 0.6))

def gapring(r=146, sw=44, gap=36, rot=0, stroke="#000"):
    """The Onitsoga ring, broken into four arcs with a gap at each tick."""
    c = 2 * math.pi * r
    q = c / 4
    off = -(gap / 2) - (rot / 360) * c
    return f'<circle cx="200" cy="200" r="{r}" fill="none" stroke="{stroke}" stroke-width="{sw}" stroke-dasharray="{q - gap:.1f} {gap}" stroke-dashoffset="{off:.1f}"/>'

# ---------- comet bodies with a round head and a trimmed, round tail tip ----------
def tail_end(wfun, wmin, n=2000):
    """First t where the width drops to wmin."""
    for i in range(n + 1):
        t = i / n
        if wfun(t) <= wmin:
            return t
    return 1.0

def rbody(a_head, sweep, R, wfun, wmin, n=120, d=-1):
    """Constant-radius comet: round head cap, taper, then a round tip once the width reaches wmin."""
    te = tail_end(wfun, wmin)
    outer, inner = [], []
    for i in range(n + 1):
        t = te * i / n
        a = a_head + d * sweep * t
        w = wfun(t)
        outer.append(P(R + w / 2, a))
        inner.append(P(R - w / 2, a))

    def cap(a_deg, r, forward):
        a = math.radians(a_deg)
        u = (math.cos(a), math.sin(a))
        tang = (-math.sin(a), math.cos(a))
        s = -d if forward else d
        fw = (s * tang[0], s * tang[1])
        C = P(R, a_deg)
        return [(C[0] + r * (u[0] * math.cos(ph) + fw[0] * math.sin(ph)),
                 C[1] + r * (u[1] * math.cos(ph) + fw[1] * math.sin(ph)))
                for ph in (math.pi * k / 16 for k in range(17))]

    head = cap(a_head, wfun(0) / 2, True)            # outer -> inner, bulging forward
    tip = cap(a_head + d * sweep * te, wfun(te) / 2, False)   # bulging backward
    pts = head + inner + tip[::-1] + outer[::-1]
    return "M" + " L".join(f"{f(x)},{f(y)}" for x, y in pts) + " Z"

def reach(sweep, wfun, wmin, R=80):
    """How far the tail reaches, in degrees, including its round tip."""
    te = tail_end(wfun, wmin)
    return sweep * te + math.degrees((wfun(te) / 2) / R)

def gap_to_next(sweep, wfun, wmin, R=80, spacing=120):
    """Straight-line gap (units) from the tail tip to the next comet's head cap."""
    te = tail_end(wfun, wmin)
    ang = math.radians(spacing - sweep * te)
    dist = 2 * R * math.sin(ang / 2)
    return dist - wfun(0) / 2 - wfun(te) / 2


# The chosen settings: center 32, weight 24, ticks 16 x 20, double ring, tails 112 deg, tip 4.5
CR, CW, TW, TL = 32, 24, 16, 20
SW, TIP = 112, 4.5
T = CW * 0.36

def layer(w0, k): return [rbody(a, SW * k, 80, swoosh(w0), TIP * w0 / 50) for a in HEADS]
def deep_d():  return layer(50, 1)
def band_d():  return layer(34, 0.72)
def core_d():  return layer(17, 0.40)

def frame(ink):
    ring = gapring(gap=40, stroke=ink)
    ticks = "".join(
        f'<line x1="{f(P(146 - TL / 2, a)[0])}" y1="{f(P(146 - TL / 2, a)[1])}" x2="{f(P(146 + TL / 2, a)[0])}" y2="{f(P(146 + TL / 2, a)[1])}" stroke="{ink}" stroke-width="{TW}" stroke-linecap="round"/>'
        for a in CARD)
    center = (f'<circle cx="200" cy="200" r="{CR + CW / 2 - T / 2:.2f}" fill="none" stroke="{ink}" stroke-width="{T:.2f}"/>'
              f'<circle cx="200" cy="200" r="{CR - CW / 2 + T / 2:.2f}" fill="none" stroke="{ink}" stroke-width="{T:.2f}"/>')
    return ring + ticks, center

def color(ink, deep="#2B5FD0", blue="#4F8DF5", core="#E4EEFF", bg=None, rx=None):
    fr, ce = frame(ink)
    fire = ("".join(f'<path fill="{deep}" d="{d}"/>' for d in deep_d())
            + "".join(f'<path fill="{blue}" d="{d}"/>' for d in band_d())
            + "".join(f'<path fill="{core}" d="{d}"/>' for d in core_d()))
    back = ""
    if bg:
        back = f'<rect width="400" height="400" rx="{rx}" fill="{bg}"/>' if rx is not None else f'<rect width="400" height="400" fill="{bg}"/>'
    return back + fr + fire + ce

def mono(ink):
    """One color, transparent background: the middle fire band is cut out, so it works on any ground."""
    fr, ce = frame(ink)
    m = ('<mask id="fire" maskUnits="userSpaceOnUse" x="0" y="0" width="400" height="400">'
         + "".join(f'<path fill="#fff" d="{d}"/>' for d in deep_d())
         + "".join(f'<path fill="#000" d="{d}"/>' for d in band_d())
         + "".join(f'<path fill="#fff" d="{d}"/>' for d in core_d())
         + '</mask>')
    return f'<defs>{m}</defs>' + fr + f'<rect width="400" height="400" fill="{ink}" mask="url(#fire)"/>' + ce

def write(name, inner, vb="0 0 400 400"):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{vb}" width="400" height="400"><title>Oni Blue</title>{inner}</svg>\n'
    open(os.path.join(OUT, name), "w").write(svg)

# marks on a transparent background, cropped to the ring (ring outer edge is 146 + 22 = 168)
CROP = "28 28 344 344"
write("oni-blue-mark-on-dark.svg", color("#F3ECE0"), CROP)
write("oni-blue-mark-on-light.svg", color("#0F1B31"), CROP)
write("oni-blue-mark-white.svg", mono("#FFFFFF"), CROP)
write("oni-blue-mark-black.svg", mono("#000000"), CROP)
# app icon: the mark on a night tile with rounded corners
tile = f'<rect width="400" height="400" rx="88" fill="#121D36"/><g transform="translate(200 200) scale(0.8) translate(-200 -200)">{color("#F3ECE0")}</g>'
write("oni-blue-app-icon.svg", tile)

# ---------- small mark (16-32 px): no ticks, solid comets, one center ring ----------
def small(ink, fire):
    ring = gapring(gap=44, stroke=ink)
    sw_ = SW * 0.95
    fl = "".join(f'<path fill="{fire}" d="{rbody(a, sw_, 80, swoosh(56), 9)}"/>' for a in HEADS)
    ce = f'<circle cx="200" cy="200" r="30" fill="none" stroke="{ink}" stroke-width="18"/>'
    return ring + fl + ce

write("oni-blue-small-on-dark.svg", small("#F3ECE0", "#4F8DF5"), CROP)
write("oni-blue-small-on-light.svg", small("#0F1B31", "#2B5FD0"), CROP)
write("oni-blue-small-white.svg", small("#FFFFFF", "#FFFFFF"), CROP)
write("oni-blue-small-black.svg", small("#000000", "#000000"), CROP)
tile_s = f'<rect width="400" height="400" rx="88" fill="#121D36"/><g transform="translate(200 200) scale(0.86) translate(-200 -200)">{small("#F3ECE0", "#4F8DF5")}</g>'
write("oni-blue-app-icon-small.svg", tile_s)
print("wrote 10 SVGs to", OUT, "| comet gap", round(gap_to_next(SW, swoosh(50), TIP), 1))
