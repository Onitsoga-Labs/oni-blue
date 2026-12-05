#!/usr/bin/env python3
"""Build the ONI BLUE wordmark lockups (owner's pick: D2, "BLUE" in Onibi fire).

Horizontal lockup: the full mark, then ONI BLUE in Outfit ExtraBold, with the
edition tag (• DX •) under it in Plus Jakarta Sans SemiBold. The gap between mark
and words is the ring's thickness (BRAND.md clear space). Text is converted to
outlines, so the files look the same everywhere with no fonts installed.

Writes to branding/wordmark/:
  oni-blue-wordmark[-dx]-on-dark.svg   full color for dark grounds (the default)
  oni-blue-wordmark[-dx]-on-light.svg  full color for light grounds
  oni-blue-wordmark[-dx]-white.svg     one-color knockout, white
  oni-blue-wordmark[-dx]-black.svg     one-color knockout, black
  oni-blue-wordmark[-dx]-navy.svg      one-color knockout, dark blue
  oni-blue-wordmark-dx-text-on-dark.svg  words only, for the boot splash (beside the mark)
  oni-blue-wordmark-dx-text-centered-on-dark.svg  words only, "• DX •" centered
                                       under ONI BLUE, for anywhere the words sit under the mark
  oni-blue-social-preview.svg          GitHub social preview, 1280 x 640

Needs fontTools (pip install fonttools). Fonts are OFL: Outfit, Plus Jakarta Sans.
Usage: python3 branding/logo/build_wordmark.py <fonts dir with Outfit.ttf and Jakarta.ttf>
"""
import os
import re
import sys

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'wordmark')
FONTS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'fonts')

NIGHT, CREAM, INK, MIST, SLATE = '#0A1020', '#F3ECE0', '#0F1B31', '#8E9DBF', '#55607A'
FIRE, FIRE_DEEP = '#4F8DF5', '#2B5FD0'

H = 344.0                      # mark size (its viewBox is 344 wide)
GAP = H * 44 / 344             # clear space = ring thickness
NAME_SIZE, NAME_TRACK = H * 0.42, 0.02
TAG_SIZE, TAG_TRACK, TAG_GAP = H * 0.17, 0.38, 0.55


def font(file, weight):
    f = TTFont(os.path.join(FONTS, file))
    if 'fvar' in f:
        f = instantiateVariableFont(f, {'wght': weight})
    return f


OUTFIT, JAKARTA = font('Outfit.ttf', 800), font('Jakarta.ttf', 600)


def metrics(f, size):
    upm = f['head'].unitsPerEm
    hh = f['hhea']
    return hh.ascent * size / upm, -hh.descent * size / upm


def text_paths(f, runs, size, track, x, baseline):
    """runs: [(text, color)]. Returns (svg, width). CSS letter-spacing: space after every glyph."""
    upm = f['head'].unitsPerEm
    s = size / upm
    cmap, gs, hmtx = f.getBestCmap(), f.getGlyphSet(), f['hmtx']
    out, cx = [], x
    for text, color in runs:
        d = []
        for ch in text:
            g = cmap[ord(ch)]
            pen = SVGPathPen(gs)
            gs[g].draw(TransformPen(pen, (s, 0, 0, -s, cx, baseline)))
            if pen.getCommands():
                d.append(pen.getCommands())
            cx += hmtx[g][0] * s + track * size
        if d:
            out.append(f'<path fill="{color}" d="{" ".join(d)}"/>')
    return ''.join(out), cx - x - track * size


def mark(file, uid, recolor=None):
    s = open(os.path.join(HERE, file)).read()
    inner = s[s.index('>', s.index('<svg')) + 1:s.rindex('</svg>')]
    inner = re.sub(r'<title>.*?</title>', '', inner)
    inner = inner.replace('id="fire"', f'id="fire-{uid}"').replace('url(#fire)', f'url(#fire-{uid})')
    if recolor:
        inner = inner.replace('#000000', recolor)
    return inner


def lockup(mark_svg, name_c, fire_c, tag_c, tag='DX', scale=1.0, ox=0.0, oy=0.0):
    """The lockup as an SVG group plus its width and height (before scale)."""
    na, nd = metrics(OUTFIT, NAME_SIZE)
    ta, td = metrics(JAKARTA, TAG_SIZE)
    # CSS line-height 1: the glyph box (ascent + descent) is centered in a box of font-size
    name_base = (NAME_SIZE - (na + nd)) / 2 + na
    block = NAME_SIZE
    if tag:
        tag_top = NAME_SIZE + TAG_GAP * TAG_SIZE
        tag_base = tag_top + (TAG_SIZE - (ta + td)) / 2 + ta
        block = tag_top + TAG_SIZE
    top = (H - block) / 2       # the words are centered on the mark
    x0 = H + GAP
    name, nw = text_paths(OUTFIT, [('ONI ', name_c), ('BLUE', fire_c)], NAME_SIZE, NAME_TRACK, x0, top + name_base)
    width = x0 + nw
    tag_svg = ''
    if tag:
        tag_svg, tw = text_paths(JAKARTA, [(f'• {tag} •', tag_c)], TAG_SIZE, TAG_TRACK, x0, top + tag_base)
        width = max(width, x0 + tw)
    g = (f'<g transform="translate({ox:.2f} {oy:.2f}) scale({scale:.5f})">'
         f'<g transform="translate(-28 -28)">{mark_svg}</g>{name}{tag_svg}</g>')
    return g, width, H


def svg(w, h, body, bg=None, title='ONI BLUE'):
    r = f'<rect width="{w:.0f}" height="{h:.0f}" fill="{bg}"/>' if bg else ''
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w:.2f} {h:.2f}" '
            f'width="{w:.0f}" height="{h:.0f}"><title>{title}</title>{r}{body}</svg>\n')


VARIANTS = {
    'on-dark':  ('oni-blue-mark-on-dark.svg', None, CREAM, FIRE, MIST),
    'on-light': ('oni-blue-mark-on-light.svg', None, INK, FIRE_DEEP, SLATE),
    'white':    ('oni-blue-mark-white.svg', None, '#FFFFFF', '#FFFFFF', '#FFFFFF'),
    'black':    ('oni-blue-mark-black.svg', None, '#000000', '#000000', '#000000'),
    'navy':     ('oni-blue-mark-black.svg', INK, INK, INK, INK),
}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, (mfile, recolor, nc, fc, tc) in VARIANTS.items():
        for tag in ('DX', ''):
            body, w, h = lockup(mark(mfile, name, recolor), nc, fc, tc, tag=tag)
            fn = f'oni-blue-wordmark{"-dx" if tag else ""}-{name}.svg'
            open(os.path.join(OUT, fn), 'w').write(svg(w, h, body, title='ONI BLUE DX' if tag else 'ONI BLUE'))
            print(fn, f'{w:.0f}x{h:.0f}')

    # Words only, for the boot splash (it draws the mark itself and slides it aside).
    # Same scale as the mark: 344 units tall, words start at x = 0.
    body, w, h = lockup('', CREAM, FIRE, MIST, tag='DX', ox=-(H + GAP))
    open(os.path.join(OUT, 'oni-blue-wordmark-dx-text-on-dark.svg'), 'w').write(
        svg(w - H - GAP, h, body, title='ONI BLUE DX'))
    print('oni-blue-wordmark-dx-text-on-dark.svg')

    # Words only, stacked and centered: for places that put the words under the mark
    # (boot menu, welcome guide). Same height as above; both lines centered on one axis.
    na, nd = metrics(OUTFIT, NAME_SIZE)
    ta, td = metrics(JAKARTA, TAG_SIZE)
    tag_top = NAME_SIZE + TAG_GAP * TAG_SIZE
    top = (H - (tag_top + TAG_SIZE)) / 2
    name_base = top + (NAME_SIZE - (na + nd)) / 2 + na
    tag_base = top + tag_top + (TAG_SIZE - (ta + td)) / 2 + ta
    _, nw = text_paths(OUTFIT, [('ONI ', CREAM), ('BLUE', FIRE)], NAME_SIZE, NAME_TRACK, 0, 0)
    _, tw = text_paths(JAKARTA, [('• DX •', MIST)], TAG_SIZE, TAG_TRACK, 0, 0)
    w = max(nw, tw)
    name, _ = text_paths(OUTFIT, [('ONI ', CREAM), ('BLUE', FIRE)], NAME_SIZE, NAME_TRACK, (w - nw) / 2, name_base)
    tag, _ = text_paths(JAKARTA, [('• DX •', MIST)], TAG_SIZE, TAG_TRACK, (w - tw) / 2, tag_base)
    open(os.path.join(OUT, 'oni-blue-wordmark-dx-text-centered-on-dark.svg'), 'w').write(
        svg(w, H, name + tag, title='ONI BLUE DX'))
    print('oni-blue-wordmark-dx-text-centered-on-dark.svg', f'{w:.0f}x{H:.0f}')

    # GitHub social preview: D2 on night, with the one-line pitch under it
    W, Hs = 1280, 640
    sc = 210 / H
    body, w, h = lockup(mark('oni-blue-mark-on-dark.svg', 'gh'), CREAM, FIRE, MIST, tag='DX')
    pitch = 'A calm, beautiful Linux that just works.  Hyprland · DMS · Fedora Silverblue'
    pa, pd = metrics(JAKARTA, 30)
    _, pw = text_paths(JAKARTA, [(pitch, MIST)], 30, 0, 0, 0)
    gap = 34
    total = h * sc + gap + 30
    oy = (Hs - total) / 2
    g, _, _ = lockup(mark('oni-blue-mark-on-dark.svg', 'gh'), CREAM, FIRE, MIST, tag='DX',
                     scale=sc, ox=(W - w * sc) / 2, oy=oy)
    p, _ = text_paths(JAKARTA, [(pitch, MIST)], 30, 0, (W - pw) / 2, oy + h * sc + gap + (30 - (pa + pd)) / 2 + pa)
    # a soft Onibi glow behind the mark
    glow = (f'<defs><radialGradient id="glow"><stop offset="0" stop-color="{FIRE}" stop-opacity=".22"/>'
            f'<stop offset="1" stop-color="{FIRE}" stop-opacity="0"/></radialGradient></defs>'
            f'<circle cx="{(W - w * sc) / 2 + H * sc / 2:.1f}" cy="{oy + H * sc / 2:.1f}" r="260" fill="url(#glow)"/>')
    open(os.path.join(OUT, 'oni-blue-social-preview.svg'), 'w').write(svg(W, Hs, glow + g + p, bg=NIGHT, title='ONI BLUE DX'))
    print('oni-blue-social-preview.svg 1280x640')


if __name__ == '__main__':
    main()
