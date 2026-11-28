#!/usr/bin/env python3
"""Builds the default Oni Blue wallpapers. No dependencies beyond Python 3.

    python3 branding/wallpapers/build_wallpapers.py

Writes the SVG sources next to this script. If `rsvg-convert` is installed it
also renders 3840 x 2160 PNGs into system_files/usr/share/backgrounds/oni-blue/{dark,light}/,
which is where the image ships them.

Seven designs, each in a dark and a light version. They follow BRAND.md:
flat solid colors only (no gradients, glows or transparency), roughly 70 %
ground, 20 % indigo or cream shapes, and 10 % or less Onibi blue. The comets
use the same banded construction as the mark and travel clockwise.
"""
import math, os, random, shutil, subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
PNG_OUT = os.path.join(REPO, "system_files", "usr", "share", "backgrounds", "oni-blue")
W, H = 3840, 2160

# ---------- palette (BRAND.md) ----------
YORU, AI, KIRI, WASHI, SUMI = "#0A1020", "#121D36", "#8E9DBF", "#F3ECE0", "#0F1B31"
AO, ONIBI, SHIN = "#2B5FD0", "#4F8DF5", "#E4EEFF"
# Quiet tints that are not in BRAND.md's table. They only ever sit tone on tone
# behind the fire: cream steps for the light ground, one lifted indigo for the
# dark ground, and a muted tick color for each so the ticks don't shout.
WASHI_2, WASHI_3, WASHI_4 = "#E9E0D1", "#E2D7C5", "#D8CBB6"
AI_2 = "#1A2847"

DARK = dict(ground=YORU, shape=AI, shape2=SUMI, dots=WASHI, ticks="#2C3D63",
            ramp=[AI_2, AI, SUMI], moon=WASHI,
            # four steps, far to near, for the detailed scenes; line = fine detail on top
            ramp4=["#1F2E52", AI_2, AI, "#0D1527"], line="#2A3B63", window=WASHI, snow="#2A3B63")
LIGHT = dict(ground=WASHI, shape=WASHI_3, shape2=WASHI_2, dots=KIRI, ticks="#C4B59E",
             ramp=[WASHI_2, WASHI_3, WASHI_4], moon=None,
             ramp4=[WASHI_2, WASHI_3, WASHI_4, "#CBBBA2"], line="#C9B99F", window=KIRI, snow=WASHI)

# Full Washi cream is a lot of light across a whole screen, so the light versions
# are toned down a touch. Every non-fire color is multiplied by LIGHT_DIM; the fire
# keeps its exact brand blues. 1.0 = the palette as written.
LIGHT_DIM = 0.95


def dim(hex_color, k):
    r, g, b = (int(hex_color[i:i + 2], 16) for i in (1, 3, 5))
    return "#" + "".join(f"{round(c * k):02X}" for c in (r, g, b))


LIGHT = {key: [dim(c, LIGHT_DIM) for c in v] if isinstance(v, list) else v and dim(v, LIGHT_DIM)
         for key, v in LIGHT.items()}


def moon(t, cx, cy, r):
    """The moon, dark versions only: on the light ground it reads as a stain, so light has none."""
    return f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{t["moon"]}"/>' if t["moon"] else ""


def f(x): return f"{x:.1f}"


def P(c, r, a):
    t = math.radians(a)
    return (c[0] + r * math.cos(t), c[1] + r * math.sin(t))


# ---------- comets (same construction as branding/logo/build_logo.py) ----------
swoosh = lambda w0: (lambda t: max(w0 * ((1 + math.cos(math.pi * t)) / 2), 0.6))


def tail_end(wfun, wmin, n=2000):
    for i in range(n + 1):
        if wfun(i / n) <= wmin:
            return i / n
    return 1.0


def rbody(c, a_head, sweep, R, wfun, wmin, n=160, d=-1):
    """Comet on a circle around c: round head, cosine taper, round tail tip. d=-1 means it moves clockwise."""
    te = tail_end(wfun, wmin)
    outer, inner = [], []
    for i in range(n + 1):
        t = te * i / n
        a = a_head + d * sweep * t
        w = wfun(t)
        outer.append(P(c, R + w / 2, a))
        inner.append(P(c, R - w / 2, a))

    def cap(a_deg, r, forward):
        a = math.radians(a_deg)
        u = (math.cos(a), math.sin(a))
        tang = (-math.sin(a), math.cos(a))
        s = -d if forward else d
        fw = (s * tang[0], s * tang[1])
        C = P(c, R, a_deg)
        return [(C[0] + r * (u[0] * math.cos(ph) + fw[0] * math.sin(ph)),
                 C[1] + r * (u[1] * math.cos(ph) + fw[1] * math.sin(ph)))
                for ph in (math.pi * k / 24 for k in range(25))]

    head = cap(a_head, wfun(0) / 2, True)
    tip = cap(a_head + d * sweep * te, wfun(te) / 2, False)
    pts = head + inner + tip[::-1] + outer[::-1]
    return "M" + " L".join(f"{f(x)},{f(y)}" for x, y in pts) + " Z"


def comet(c, a_head, R, w0, sweep):
    """The three fire bands of one comet, with the mark's proportions."""
    tip = 4.5 / 50
    bands = [(AO, w0, sweep), (ONIBI, w0 * 0.68, sweep * 0.72), (SHIN, w0 * 0.34, sweep * 0.40)]
    return "".join(f'<path fill="{col}" d="{rbody(c, a_head, s, R, swoosh(w), tip * w)}"/>' for col, w, s in bands)


# ---------- the Onitsoga ring, broken at four ticks ----------
def gapring(c, r, sw, gap, stroke):
    q = 2 * math.pi * r / 4
    return (f'<circle cx="{f(c[0])}" cy="{f(c[1])}" r="{f(r)}" fill="none" stroke="{stroke}" '
            f'stroke-width="{f(sw)}" stroke-dasharray="{f(q - gap)} {f(gap)}" stroke-dashoffset="{f(-gap / 2)}"/>')


def ticks(c, r, length, width, stroke, angles=(-90, 0, 90, 180)):
    out = ""
    for a in angles:
        x1, y1 = P(c, r - length / 2, a)
        x2, y2 = P(c, r + length / 2, a)
        out += (f'<line x1="{f(x1)}" y1="{f(y1)}" x2="{f(x2)}" y2="{f(y2)}" stroke="{stroke}" '
                f'stroke-width="{f(width)}" stroke-linecap="round"/>')
    return out


def stars(seed, n, box, color, avoid=None):
    """A sparse, fixed scatter of small dots. avoid(x, y) -> True skips a spot."""
    rnd = random.Random(seed)
    out, placed = "", []
    x0, y0, x1, y1 = box
    while len(placed) < n:
        x, y = rnd.uniform(x0, x1), rnd.uniform(y0, y1)
        if avoid and avoid(x, y):
            continue
        if any((x - px) ** 2 + (y - py) ** 2 < 170 ** 2 for px, py in placed):
            continue
        placed.append((x, y))
        r = rnd.choice([4, 4, 5, 5, 6, 8])
        out += f'<circle cx="{f(x)}" cy="{f(y)}" r="{r}" fill="{color}"/>'
    return out


# ---------- helpers for landscape layers ----------
def fill_below(pts, color):
    """A flat shape from a ridge line down to the bottom edge."""
    d = f"M-20,{H + 20} " + " ".join(f"L{f(x)},{f(y)}" for x, y in pts) + f" L{W + 20},{H + 20} Z"
    return f'<path fill="{color}" d="{d}"/>'


def wave(base, parts, step=16):
    """A smooth ridge: base height plus a few sine waves, each (amplitude, wavelength, phase)."""
    return [(x, base + sum(a * math.sin(2 * math.pi * x / wl + ph) for a, wl, ph in parts))
            for x in range(-20, W + 21, step)]


def mark(c, k, t):
    """The full mark built from the logo's own construction, at k times its 400-unit grid."""
    T = 24 * 0.36
    out = gapring(c, 146 * k, 44 * k, 40 * k, t["shape"]) + ticks(c, 146 * k, 20 * k, 16 * k, t["ticks"])
    for a in (-90, 30, 150):
        out += comet(c, a, 80 * k, 50 * k, 112)
    for r in (32 + 12 - T / 2, 32 - 12 + T / 2):
        out += (f'<circle cx="{f(c[0])}" cy="{f(c[1])}" r="{f(r * k)}" fill="none" '
                f'stroke="{t["shape"]}" stroke-width="{f(T * k)}"/>')
    return out


# ---------- the wallpapers ----------
def procession(t):
    """Now, next and before as three comets following each other along one wide, unseen arc."""
    c, R = (1920, 4300), 3300
    heads = (-104, -91, -78)
    path = "".join(f'<circle cx="{f(P(c, R, a / 4)[0])}" cy="{f(P(c, R, a / 4)[1])}" r="6" fill="{t["ticks"]}"/>'
                   for a in range(-150 * 4, -30 * 4, 3)
                   if not any(h - 9 <= a / 4 <= h + 1.5 for h in heads))
    rnd = random.Random(23)
    hills = ""
    for col, base, parts, hmin, hmax, step in ((t["ramp4"][1], 1840, [(60, 2700, 1.2), (25, 1100, 0.4)], 70, 120, 40),
                                               (t["ramp4"][3], 1990, [(50, 3300, 3.0), (20, 1300, 2.0)], 110, 190, 64)):
        hills += fill_below(wave(base, parts), col)
        x = -40.0
        while x < W + 40:
            if rnd.random() < 0.7:
                h = rnd.uniform(hmin, hmax)
                y = base + sum(a * math.sin(2 * math.pi * x / wl + ph) for a, wl, ph in parts) + h * 0.12 + 6
                hills += pine(x, y, h, col)
            x += step * rnd.uniform(0.6, 1.3)
    return (stars(21, 30, (120, 120, 3720, 1700), t["dots"],
                  avoid=lambda x, y: abs(math.hypot(x - c[0], y - c[1]) - R) < 180)
            + path + hills
            + "".join(comet(c, a, R, 96, 7.5) for a in heads))


def moonrise(t):
    """A full moon low on the left, soft hills and one comet crossing high on the right."""
    return (stars(31, 16, (120, 120, 3720, 1300), t["dots"],
                  avoid=lambda x, y: math.hypot(x - 920, y - 980) < 420)
            + moon(t, 920, 980, 250)
            + forest_hill(1560, [(70, 2600, 0.4), (40, 1300, 2.1)], t["ramp"][1], 60, 110, 44, 33)
            + forest_hill(1790, [(60, 3100, 2.6), (30, 1100, 0.9)], t["ramp"][2], 120, 220, 80, 34)
            + comet((2700, 2600), -70, 2000, 120, 14))


def forest_hill(base, parts, col, hmin, hmax, step, seed, density=0.6):
    """One soft hill with a seeded line of pines along its crest."""
    rnd = random.Random(seed)
    out = fill_below(wave(base, parts), col)
    x = -40.0
    while x < W + 40:
        if rnd.random() < density:
            h = rnd.uniform(hmin, hmax)
            y = base + sum(a * math.sin(2 * math.pi * x / wl + ph) for a, wl, ph in parts) + h * 0.12 + 6
            out += pine(x, y, h, col)
        x += step * rnd.uniform(0.6, 1.4)
    return out


def mark_centered(t):
    """The whole mark, centered, the ring set tone on tone."""
    return (stars(61, 26, (120, 120, 3720, 2040), t["dots"],
                  avoid=lambda x, y: math.hypot(x - 1920, y - 1080) < 680)
            + mark((1920, 1080), 2.7, t))


def dunes(t):
    """Four rolling layers of soft dunes, a comet low over the crest."""
    out = stars(71, 26, (120, 120, 3720, 1000), t["dots"])
    rnd = random.Random(72)
    for col, base, parts in ((t["ramp"][0], 1250, [(90, 3400, 0.0), (35, 1500, 1.3)]),
                             (t["ramp"][1], 1500, [(110, 2900, 2.2), (30, 1200, 0.2)]),
                             (t["ramp"][2], 1760, [(90, 3600, 4.1), (40, 1700, 2.8)])):
        out += fill_below(wave(base, parts), col)
        for k in range(1, 7):                        # wind ripples following the crest
            off = k * 34
            x0 = rnd.uniform(-200, W * 0.6)
            seg = [(x, y + off + 10 * math.sin(x / 140 + k)) for x, y in wave(base, parts, 24)
                   if x0 <= x <= x0 + rnd.uniform(900, 2200)]
            if len(seg) > 1:
                out += (f'<polyline fill="none" stroke="{t["line"]}" stroke-width="5" stroke-linecap="round" '
                        f'points="{" ".join(f"{f(x)},{f(y)}" for x, y in seg)}"/>')
    return out + comet((1300, 2900), -58, 2100, 110, 12)


# ---------- detailed scenes ----------
def rect(x, y, w, h, color):
    return f'<rect x="{f(x)}" y="{f(y)}" width="{f(w)}" height="{f(h)}" fill="{color}"/>'


def poly(pts, color):
    return f'<polygon fill="{color}" points="{" ".join(f"{f(x)},{f(y)}" for x, y in pts)}"/>'


def city(t):
    """A night skyline in three layers: rooftop tanks and masts, and a scatter of lit windows."""
    rnd = random.Random(101)
    out = stars(111, 30, (120, 120, 3720, 900), t["dots"])
    out += moon(t, 760, 520, 150)
    out += comet((2500, 2700), -70, 2300, 110, 12)
    layers = [(t["ramp4"][0], 620, 1180, 70, 150), (t["ramp4"][1], 380, 900, 90, 200),
              (t["ramp4"][3], 180, 620, 110, 260)]
    for depth, (col, hmin, hmax, wmin, wmax) in enumerate(layers):
        x = -40
        while x < W + 40:
            w = rnd.uniform(wmin, wmax)
            h = rnd.uniform(hmin, hmax)
            top = H - h
            out += rect(x, top, w + 1, h + 1, col)
            roof = rnd.random()
            if roof < 0.25:                                   # stepped top
                out += rect(x + w * 0.2, top - h * 0.08, w * 0.6, h * 0.08 + 1, col)
            elif roof < 0.4:                                  # mast
                out += rect(x + w / 2 - 5, top - 140, 10, 141, col)
                out += f'<circle cx="{f(x + w / 2)}" cy="{f(top - 140)}" r="9" fill="{t["window"]}"/>'
            elif roof < 0.55:                                 # water tank on legs
                tx = x + rnd.uniform(0.15, 0.55) * w
                out += rect(tx, top - 70, 56, 46, col) + rect(tx + 6, top - 24, 8, 25, col) + rect(tx + 42, top - 24, 8, 25, col)
                out += poly([(tx - 4, top - 70), (tx + 28, top - 96), (tx + 60, top - 70)], col)
            elif roof < 0.7:                                  # slanted roof
                out += poly([(x, top + 1), (x + w, top - 60), (x + w, top + 1)], col)
            if depth >= 1:                                    # windows
                ww, wh, gx, gy = (14, 20, 34, 48) if depth == 1 else (18, 26, 42, 58)
                lit_p = 0.10 if depth == 1 else 0.16
                for wy in range(int(top + 40), H - 60, gy):
                    for wx in range(int(x + 22), int(x + w - 22 - ww), gx):
                        r = rnd.random()
                        if r < lit_p:
                            out += rect(wx, wy, ww, wh, t["window"])
                        elif r < lit_p + 0.5 and depth == 2:
                            out += rect(wx, wy, ww, wh, t["ramp4"][2])
            x += w + rnd.uniform(0, 30 if depth else 0)
    return out


def pine(x, base, h, col):
    """A three-tier pine, flat, with a short trunk."""
    w = h * 0.42
    out = rect(x - w * 0.07, base - h * 0.12, w * 0.14, h * 0.12 + 2, col)
    for i, (y0, s) in enumerate(((0.12, 1.0), (0.38, 0.8), (0.62, 0.58))):
        yb = base - h * y0
        out += poly([(x - w / 2 * s, yb), (x, yb - h * (0.45 - i * 0.03)), (x + w / 2 * s, yb)], col)
    return out


def forest(t):
    """Four ridges of hills, each lined with pines, the nearest the tallest and darkest."""
    rnd = random.Random(202)
    out = stars(121, 30, (120, 120, 3720, 1000), t["dots"])
    out += comet((2000, 2900), -66, 2300, 120, 13)
    specs = [(1300, [(80, 2900, 0.5), (40, 1300, 1.7)], 90, 140, 46),
             (1520, [(90, 3300, 2.0), (35, 1100, 0.3)], 140, 210, 62),
             (1760, [(80, 2600, 3.6), (40, 1500, 2.5)], 210, 300, 84),
             (2010, [(60, 3100, 1.1), (30, 1200, 4.0)], 320, 440, 120)]
    for col, (base, parts, hmin, hmax, step) in zip(t["ramp4"], specs):
        pts = wave(base, parts)
        out += fill_below(pts, col)
        x = rnd.uniform(-step, 0)
        while x < W + step:
            if rnd.random() < 0.82:
                h = rnd.uniform(hmin, hmax)
                y = base + sum(a * math.sin(2 * math.pi * x / wl + ph) for a, wl, ph in parts) + h * 0.12 + 6
                out += pine(x, y, h, col)
            x += step * rnd.uniform(0.6, 1.2)
    return out


def terraces(t):
    """Rice-paddy terraces: many thin curved steps across the hillside, each a flat tone with a
    fine edge line, stepping darker as they come nearer."""
    out = stars(141, 26, (120, 120, 3720, 1000), t["dots"])
    out += comet((2300, 2700), -72, 1900, 110, 13)
    n = 15
    for i in range(n):
        base = 1180 + i * 68 + (i * i) * 1.6
        parts = [(150 - i * 4, 3600, 0.9 + i * 0.06), (60, 1700, 2.4 - i * 0.11), (22, 820, i * 0.5)]
        pts = wave(base, parts)
        d = f"M-20,{H + 20} " + " ".join(f"L{f(x)},{f(y)}" for x, y in pts) + f" L{W + 20},{H + 20} Z"
        col = t["ramp4"][min(i * 4 // n, 3)]
        out += f'<path fill="{col}" stroke="{t["line"]}" stroke-width="5" d="{d}"/>'
    return out


DESIGNS = [("procession", procession), ("moonrise", moonrise), ("mark", mark_centered), ("dunes", dunes),
           ("city", city), ("forest", forest), ("terraces", terraces)]


def write(name, inner, t):
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}">'
           f'<title>Oni Blue · {name}</title>'
           f'<rect width="{W}" height="{H}" fill="{t["ground"]}"/>{inner}</svg>\n')
    path = os.path.join(HERE, f"{name}.svg")
    open(path, "w").write(svg)
    return path


def main():
    made = []
    for base, art in DESIGNS:
        for mode, t in (("dark", DARK), ("light", LIGHT)):
            made.append(write(f"oni-blue-{base}-{mode}", art(t), t))
    if shutil.which("rsvg-convert"):
        for svg in made:
            name = os.path.basename(svg)[:-4]
            # dark/ and light/ folders: DMS rotates within the current mode's folder
            out_dir = os.path.join(PNG_OUT, "light" if name.endswith("-light") else "dark")
            os.makedirs(out_dir, exist_ok=True)
            png = os.path.join(out_dir, name + ".png")
            subprocess.run(["rsvg-convert", "-w", str(W), "-h", str(H), "-o", png, svg], check=True)
            print("wrote", os.path.relpath(png, REPO))
    else:
        print("rsvg-convert not found: wrote SVGs only")
    for svg in made:
        print("wrote", os.path.relpath(svg, REPO))


if __name__ == "__main__":
    main()
