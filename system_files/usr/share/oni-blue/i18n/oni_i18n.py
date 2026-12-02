#!/usr/bin/python3 -I
"""Oni Blue's translations for helper text (notifications, dialogs, window messages).

Same language order and files as OniI18n.qml: DMS's Language setting, then the system
locale (LC_ALL, LC_MESSAGES, LANG), then English. Strings live in
translations/<lang>.json in DMS's format: {"English": {"English": "translation"}}.

  shell:   /usr/share/oni-blue/i18n/oni-tr "Only %1 left on %2" "$free" "$disk"
  python:  tr = load_tr('/usr/share/oni-blue/<app>/translations'); tr('Done.')
"""
import json
import os
import re
import sys

SHARED = os.path.join(os.path.dirname(os.path.realpath(__file__)), 'translations')


def locale():
    state = os.environ.get('XDG_STATE_HOME') or os.path.expanduser('~/.local/state')
    raw = ''
    try:
        with open(os.path.join(state, 'dms', 'session.json'), encoding='utf-8') as f:
            raw = json.load(f).get('locale') or ''
    except (OSError, ValueError, AttributeError):
        pass
    for v in ('LC_ALL', 'LC_MESSAGES', 'LANG'):
        raw = raw or os.environ.get(v, '')
    raw = raw.split('.')[0].split('@')[0]
    return 'en' if raw in ('', 'C', 'POSIX') else raw


def is_rtl():
    """Arabic, Persian and Hebrew read right to left."""
    return re.split('[_-]', locale())[0] in ('ar', 'fa', 'he', 'iw')


def load(folder=SHARED):
    """The translation table for the person's language, or {} (English)."""
    loc = locale()
    for c in (loc, loc.replace('_', '-'), re.split('[_-]', loc)[0]):
        if not c or c.startswith('en'):
            continue
        try:
            with open(os.path.join(folder, c + '.json'), encoding='utf-8') as f:
                return json.load(f)
        except (OSError, ValueError):
            continue
    return {}


def fill(text, args):
    """%1, %2 ... like QML's .arg()."""
    return re.sub(r'%(\d+)', lambda m: str(args[int(m.group(1)) - 1]) if 0 < int(m.group(1)) <= len(args) else m.group(0), text)


def load_tr(folder=SHARED):
    table = load(folder)

    def tr(text, *args):
        b = table.get(text)
        return fill((b.get(text) if isinstance(b, dict) else None) or text, args)
    return tr


if __name__ == '__main__':
    # oni-tr [--dir FOLDER] TEXT [ARG...]
    a = sys.argv[1:]
    folder = SHARED
    if a[:1] == ['--dir'] and len(a) > 1:
        folder, a = a[1], a[2:]
    if not a:
        sys.exit('usage: oni-tr [--dir FOLDER] TEXT [ARG...]')
    print(load_tr(folder)(a[0], *a[1:]))
