#!/usr/bin/env python3
"""Fetch the AI Tools window's logos again: each tool's own mark, as SVG, unchanged in look.

    python3 -I scripts/update-ai-logos.py          (needs the internet; writes the folder below)

The window and the agents' launcher entries draw these through Qt's SVG renderer (SVG Tiny
1.2), which skips nested <svg> elements, styles and filters. So each file is cleaned: a
wrapper <svg> around the real one is dropped, and <style>, <script>, <foreignObject>,
<title>, event attributes and outside links go. Colors and shapes stay as the maker drew
them (OpenAI and LM Studio ask that their marks not be recolored). After a run, look at
every logo on its tile (docs/MAINTAINING.md -> AI Tools -> Logos) before committing.
A tool without a file here keeps its letter tile (LOOKS in /usr/libexec/oni-blue/ai-tools).
"""
import os
import sys
import urllib.request
import xml.etree.ElementTree as ET

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'system_files/usr/share/oni-blue/ai-tools-app/logos')
LOBE = 'https://raw.githubusercontent.com/lobehub/lobe-icons/master/packages/static-svg/icons/'
SIMPLE = 'https://raw.githubusercontent.com/simple-icons/simple-icons/develop/icons/'
LOBE_L = 'lobe-icons (MIT)'
# Tool id (the row's id in ai-tools: its command line's, else its app's or editor's) -> where its mark comes from, and its license.
# The license covers the file; the mark itself stays its maker's trademark, used here only
# to show which tool is which.
LOGOS = {
    'claude-code': (LOBE + 'claude-color.svg', LOBE_L),
    'codex': (LOBE + 'codex-color.svg', LOBE_L),
    'antigravity-cli': (LOBE + 'antigravity-color.svg', LOBE_L),
    'grok': (LOBE + 'grok.svg', LOBE_L),
    'copilot': (SIMPLE + 'githubcopilot.svg', 'simple-icons (CC0 collection; this icon MIT)'),
    'amp': (LOBE + 'amp-color.svg', LOBE_L),
    'opencode': ('https://raw.githubusercontent.com/anomalyco/opencode/dev/packages/identity/mark.svg',
                 'its own repository (MIT)'),
    'droid': ('https://factory.ai/favicon.svg', "Factory's site icon (no license stated)"),
    'hermes': (LOBE + 'hermesagent.svg', LOBE_L),
    'openclaw': (LOBE + 'openclaw-color.svg', LOBE_L),
    'grok-bot': (LOBE + 'grokbot.svg', LOBE_L),
    'nubobot': ('https://siteglade.com/favicon.svg', "Siteglade's site icon (no license stated)"),
    'zeroclaw': ('https://raw.githubusercontent.com/zeroclaw-labs/zeroclaw/master/apps/tauri/icons/icon.svg',
                 'its own repository (Apache-2.0)'),
    'nanobot': ('https://raw.githubusercontent.com/HKUDS/nanobot/main/images/nanobot_mark.svg',
                'its own repository (MIT)'),
    'moltis': ('https://raw.githubusercontent.com/moltis-org/moltis/main/crates/web/src/assets/icons/icon-base.svg',
               'its own repository (MIT)'),
    'goose': ('https://raw.githubusercontent.com/aaif-goose/goose/main/ui/desktop/src/images/icon.svg',
              'its own repository (Apache-2.0)'),
    'qwen-code': ('https://raw.githubusercontent.com/QwenLM/qwen-code/main/packages/desktop/bootstrap/qwen-code-logo.svg',
                  'its own repository (Apache-2.0)'),
    'kimi-code': (LOBE + 'kimi-color.svg', LOBE_L),
    't3': ('https://raw.githubusercontent.com/pingdotgg/t3code/main/assets/prod/logo.svg',
           'its own repository (MIT)'),
    'kilo': (LOBE + 'kilocode.svg', LOBE_L),
    'devin': (LOBE + 'devin-color.svg', LOBE_L),
    'kiro-cli': (LOBE + 'kiro-color.svg', LOBE_L),
    'zed': (SIMPLE + 'zedindustries.svg', 'simple-icons (CC0)'),
    'muse': (LOBE + 'meta-color.svg', LOBE_L),
    'crush': ('https://raw.githubusercontent.com/charmbracelet/crush/main/internal/oauth/callback/heartbit.svg',
              'its own repository (FSL-1.1-MIT; marks only to name Charm)'),
    'ollama': (SIMPLE + 'ollama.svg', 'simple-icons (CC0)'),
    'lms': ('https://lmstudio.ai/assets/marketing/brand/download/logos/lm-studio-icon-color.svg',
            "LM Studio's brand page"),
}
SVG = 'http://www.w3.org/2000/svg'
XLINK = 'http://www.w3.org/1999/xlink'
DROP = {'style', 'script', 'foreignObject', 'title', 'desc', 'metadata'}


def local(tag):
    return tag.rsplit('}', 1)[-1]


def clean(data):
    root = ET.fromstring(data)
    inner = [c for c in root if local(c.tag) == 'svg']
    if inner:                       # a wrapper around the real document (opencode, droid)
        root = inner[0]
    if not root.get('viewBox'):
        w, h = (float(root.get(k, '24').rstrip('px')) for k in ('width', 'height'))
        root.set('viewBox', f'0 0 {w:g} {h:g}')
    for k in ('width', 'height', 'style', 'class', 'role'):
        root.attrib.pop(k, None)
    for parent in list(root.iter()):
        for c in list(parent):
            if local(c.tag) in DROP:
                parent.remove(c)
    for el in root.iter():
        for k in list(el.attrib):
            v = el.attrib[k]
            if local(k).startswith('on') or (local(k) == 'href' and not v.startswith(('#', 'data:image/'))):
                del el.attrib[k]
    ET.register_namespace('', SVG)
    ET.register_namespace('xlink', XLINK)
    return ET.tostring(root, encoding='unicode') + '\n'


def main():
    os.makedirs(OUT, exist_ok=True)
    rows = []
    for tid, (url, lic) in LOGOS.items():
        req = urllib.request.Request(url, headers={'User-Agent': 'oni-blue-logos'})
        with urllib.request.urlopen(req, timeout=30) as r:
            data = r.read()
        with open(os.path.join(OUT, tid + '.svg'), 'w') as f:
            f.write(clean(data))
        rows.append(f'| `{tid}.svg` | {url} | {lic} |')
        print('ok', tid)
    with open(os.path.join(OUT, 'README.md'), 'w') as f:
        f.write('# AI Tools logos\n\n'
                'Each AI tool\'s own mark, shown in the AI Tools window so you can tell the tools apart\n'
                'at a glance. Every mark belongs to its maker and is used only to name their tool; Oni\n'
                'Blue is not made or endorsed by them. Makers who want theirs changed or removed can\n'
                'open an issue. Fetched and cleaned for Qt\'s SVG renderer by\n'
                '`scripts/update-ai-logos.py`; colors and shapes are unchanged.\n\n'
                '| File | Source | License of the file |\n|---|---|---|\n' + '\n'.join(rows) + '\n')
    return 0


if __name__ == '__main__':
    sys.exit(main())
