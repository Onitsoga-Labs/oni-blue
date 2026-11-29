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
GAPS = [-45, 45, 135, 225]      # the ring's four gaps, on the diagonals; a dot sits in each

def P(r, a):
    t = math.radians(a)
    return (CX + r * math.cos(t), CY + r * math.sin(t))

def f(x): return f"{x:.1f}"

# cosine taper: full width at the head, thinning toward the tail
swoosh = lambda w0, p=1.0: (lambda t: max(w0 * ((1 + math.cos(math.pi * t)) / 2) ** p, 0.6))

def arc(r, a0, a1, sw, stroke):
    """One round-ended arc of the ring, clockwise from a0 to a1 (degrees)."""
    (x0, y0), (x1, y1) = P(r, a0), P(r, a1)
    large = 1 if (a1 - a0) % 360 > 180 else 0
    return (f'<path class="ring" d="M{f(x0)},{f(y0)} A{f(r)},{f(r)} 0 {large} 1 {f(x1)},{f(y1)}" '
            f'fill="none" stroke="{stroke}" stroke-width="{f(sw)}" stroke-linecap="round"/>')

def ring(r, sw, gap, stroke):
    """The Onitsoga ring as four even arcs with round ends. gap = clear space between arc ends."""
    gdeg = math.degrees((gap + sw) / r)          # round caps reach sw/2 past each end
    return "".join(arc(r, g + gdeg / 2, g + 90 - gdeg / 2, sw, stroke) for g in GAPS)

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


# The chosen settings, straight from the Oni Blue Ring Tuner (2026-11-28):
#   {"arcs":4,"ringR":146,"ringW":28,"gap":44,"ringRot":45,"caps":true,"dots":true,"dotR":10,"dotDist":146,
#    "cometR":88,"head":59,"tail":112,"tipW":4.5,"center":"double","cR":32,"cW":24}
# They are scaled by K so the mark's outer edge stays at 168 (the old ring's edge). That keeps the
# 28..372 crop, and with it every lockup, guide sheet and boot splash, at the same size.
RING_R, RING_W, RING_GAP = 146, 28, 44
DOT_R, DOT_DIST = 10, 146
COMET_R, HEAD = 88, 59
CR, CW = 32, 24
SW, TIP = 112, 4.5
K = 168 / (RING_R + RING_W / 2)
T = CW * 0.36 * K

def layer(w0, k): return [rbody(a, SW * k, COMET_R * K, swoosh(w0 * K), TIP * w0 * K / 50) for a in HEADS]
def deep_d():  return layer(HEAD, 1)
def band_d():  return layer(HEAD * 0.68, 0.72)
def core_d():  return layer(HEAD * 0.34, 0.40)

def dots(ink, r=DOT_R):
    """The four dots, one in each gap of the ring."""
    return "".join(f'<circle class="dot" cx="{f(P(DOT_DIST * K, a)[0])}" cy="{f(P(DOT_DIST * K, a)[1])}" r="{f(r * K)}" fill="{ink}"/>'
                   for a in GAPS)

def frame(ink):
    center = (f'<circle class="center" cx="200" cy="200" r="{(CR + CW / 2) * K - T / 2:.2f}" fill="none" stroke="{ink}" stroke-width="{T:.2f}"/>'
              f'<circle class="center" cx="200" cy="200" r="{(CR - CW / 2) * K + T / 2:.2f}" fill="none" stroke="{ink}" stroke-width="{T:.2f}"/>')
    return ring(RING_R * K, RING_W * K, RING_GAP * K, ink) + dots(ink), center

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

# marks on a transparent background, cropped to the ring (its outer edge is at 168)
CROP = "28 28 344 344"
write("oni-blue-mark-on-dark.svg", color("#F3ECE0"), CROP)
write("oni-blue-mark-on-light.svg", color("#0F1B31"), CROP)
write("oni-blue-mark-white.svg", mono("#FFFFFF"), CROP)
write("oni-blue-mark-black.svg", mono("#000000"), CROP)
# app icon: the mark on a night tile with rounded corners
tile = f'<rect width="400" height="400" rx="88" fill="#121D36"/><g transform="translate(200 200) scale(0.8) translate(-200 -200)">{color("#F3ECE0")}</g>'
write("oni-blue-app-icon.svg", tile)

# ---------- small mark (16-32 px): no dots, solid comets, one center ring ----------
def small(ink, fire):
    rw = 34                                       # a heavier ring so it holds at 16 px
    k = 168 / (RING_R + rw / 2)
    rg = ring(RING_R * k, rw * k, 40 * k, ink)
    w = HEAD * 0.95 * K                           # the comets a touch slimmer, so they read apart at 16 px
    fl = "".join(f'<path fill="{fire}" d="{rbody(a, SW * 0.95, COMET_R * K, swoosh(w), 9 * K)}"/>' for a in HEADS)
    ce = f'<circle class="center" cx="200" cy="200" r="{30 * K:.2f}" fill="none" stroke="{ink}" stroke-width="{18 * K:.2f}"/>'
    return rg + fl + ce

write("oni-blue-small-on-dark.svg", small("#F3ECE0", "#4F8DF5"), CROP)
write("oni-blue-small-on-light.svg", small("#0F1B31", "#2B5FD0"), CROP)
write("oni-blue-small-white.svg", small("#FFFFFF", "#FFFFFF"), CROP)
write("oni-blue-small-black.svg", small("#000000", "#000000"), CROP)
tile_s = f'<rect width="400" height="400" rx="88" fill="#121D36"/><g transform="translate(200 200) scale(0.86) translate(-200 -200)">{small("#F3ECE0", "#4F8DF5")}</g>'
write("oni-blue-app-icon-small.svg", tile_s)
print("wrote 10 SVGs to", OUT, "| comet gap", round(gap_to_next(SW, swoosh(HEAD * K), TIP * HEAD * K / 50, R=COMET_R * K), 1))
