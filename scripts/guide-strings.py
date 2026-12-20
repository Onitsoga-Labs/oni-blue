#!/usr/bin/env python3
"""Keep the welcome guide's translation files in step with its English words.

The guide (system_files/usr/share/oni-blue/guide) has two kinds of words:
  * index.html: the page lists them itself when opened as index.html?strings
    (translateDom's own rules), read here through headless Chromium;
  * guide.js: every T('…') and N('…') with a literal string.
Each language file translations/<lang>.json (DMS's format, {"English": {"English":
"translation"}}) gets exactly these keys: a new key starts as the English words, a key
that's gone is dropped, a translation already there is kept.

    scripts/guide-strings.py            update the 22 files
    scripts/guide-strings.py --check    fail if a file is out of step (no changes)

CHROMIUM (env) names the browser; default: chromium, chromium-browser, google-chrome.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

GUIDE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'system_files', 'usr', 'share', 'oni-blue', 'guide')
OUT = os.path.join(GUIDE, 'translations')
# DMS's languages (translations/poexports in DMS's source). Change with oni-update-dms.
LANGS = ['ar', 'bg', 'de', 'eo', 'es', 'fa', 'fr', 'he', 'hu', 'id', 'it', 'ja', 'ko', 'nl', 'pl', 'pt',
         'ru', 'sv', 'tr', 'uk', 'vi', 'zh_CN', 'zh_TW']
JS_CALL = re.compile(r"\b[TN]\('((?:[^'\\]|\\.)*)'")


def js_unescape(s):
    return re.sub(r"\\(.)", lambda m: {'n': '\n', 't': '\t'}.get(m.group(1), m.group(1)), s)


def js_strings():
    src = open(os.path.join(GUIDE, 'guide.js'), encoding='utf-8').read()
    return {js_unescape(m.group(1)) for m in JS_CALL.finditer(src) if re.search(r'[A-Za-z]', m.group(1))}


def html_strings():
    browser = os.environ.get('CHROMIUM') or next((b for b in ('chromium', 'chromium-browser', 'google-chrome') if shutil.which(b)), None)
    if not browser:
        sys.exit('guide-strings: no Chromium found (set CHROMIUM)')
    url = 'file://' + os.path.realpath(os.path.join(GUIDE, 'index.html')) + '?strings'
    with tempfile.TemporaryDirectory() as prof:
        dom = subprocess.run([browser, '--headless', '--disable-gpu', '--no-sandbox', '--user-data-dir=' + prof,
                              '--virtual-time-budget=3000', '--dump-dom', url],
                             capture_output=True, text=True, timeout=120).stdout
    m = re.search(r'<pre id="strings">(.*?)</pre>', dom, re.S)
    if not m:
        sys.exit('guide-strings: the page did not list its strings')
    raw = m.group(1).replace('&lt;', '<').replace('&gt;', '>').replace('&quot;', '"').replace('&amp;', '&')
    return set(json.loads(raw))


def main():
    check = '--check' in sys.argv[1:]
    keys = sorted(html_strings() | js_strings())
    bad = []
    os.makedirs(OUT, exist_ok=True)
    for lang in LANGS:
        path = os.path.join(OUT, lang + '.json')
        try:
            old = json.load(open(path, encoding='utf-8'))
        except (OSError, ValueError):
            old = {}
        new = {}
        for k in keys:
            v = old.get(k, {}).get(k) if isinstance(old.get(k), dict) else None
            new[k] = {k: v if isinstance(v, str) and v else k}
        if new != old:
            bad.append(lang)
            if not check:
                with open(path, 'w', encoding='utf-8') as f:
                    json.dump(new, f, ensure_ascii=False, indent=2)
                    f.write('\n')
    print('strings: %d, files %s: %s' % (len(keys), 'out of step' if check else 'updated', ', '.join(bad) or 'none'))
    if check and bad:
        sys.exit(1)


main()
