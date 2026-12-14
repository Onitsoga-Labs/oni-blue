#!/usr/bin/env python3
"""Refresh the welcome guide's icon sprite.

The guide draws every icon from one <svg> sprite of Phosphor icons (duotone, MIT)
inside index.html, between <!--ph--> and <!--/ph-->. This collects every icon name
the page and guide.js use and rebuilds the sprite from Phosphor's own SVG files.
Run it after adding an icon anywhere in the guide.

    scripts/guide-icons.py PHOSPHOR_DUOTONE_DIR

PHOSPHOR_DUOTONE_DIR is the assets/duotone folder of the @phosphor-icons/core package
(for example after `npm pack @phosphor-icons/core` and unpacking it). Names it finds:
#ph-NAME references, ph('NAME') calls, ico: 'NAME', data-ph="NAME", and any quoted
word in guide.js that is a Phosphor icon (the icon maps).
"""
import os
import re
import sys

GUIDE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'system_files', 'usr', 'share', 'oni-blue', 'guide')


def main():
    if len(sys.argv) != 2 or not os.path.isdir(sys.argv[1]):
        sys.exit(__doc__)
    ph = sys.argv[1]
    have = lambda n: os.path.exists(os.path.join(ph, n + '-duotone.svg'))   # noqa: E731
    page, js = os.path.join(GUIDE, 'index.html'), os.path.join(GUIDE, 'guide.js')
    html, j = open(page).read(), open(js).read()
    body = re.sub(r'<!--ph-->.*?<!--/ph-->', '', html, flags=re.S)
    names = set(re.findall(r'#ph-([a-z0-9-]+)', body + j))
    names |= set(re.findall(r"\bph\('([a-z0-9-]+)'", j))
    names |= set(re.findall(r"\bico: '([a-z0-9-]+)'", j))
    names |= set(re.findall(r'data-ph="([a-z0-9-]+)"', body))
    names |= {w for w in re.findall(r"'([a-z][a-z0-9-]+)'", j) if have(w)}
    missing = sorted(n for n in names if not have(n))
    if missing:
        sys.exit('not Phosphor icons: ' + ', '.join(missing))

    def symbol(n):
        inner = re.search(r'<svg[^>]*>(.*)</svg>', open(os.path.join(ph, n + '-duotone.svg')).read(), re.S).group(1)
        return '<symbol id="ph-%s" viewBox="0 0 256 256">%s</symbol>' % (n, inner)

    sprite = ('<!--ph--><svg class="ph-sprite" aria-hidden="true" style="position:absolute;width:0;height:0;overflow:hidden">'
              '<!-- Phosphor Icons, duotone (MIT): https://phosphoricons.com -->'
              + ''.join(symbol(n) for n in sorted(names)) + '</svg><!--/ph-->')
    if '<!--ph-->' in html:
        html = re.sub(r'<!--ph-->.*?<!--/ph-->', lambda _m: sprite, html, flags=re.S)
    else:
        html = re.sub(r'(<body[^>]*>)', lambda m: m.group(1) + '\n' + sprite, html, count=1)
    open(page, 'w').write(html)
    print('icons:', len(names))


main()
