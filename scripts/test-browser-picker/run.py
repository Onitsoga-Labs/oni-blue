#!/usr/bin/env python3
"""Offline check of the browser picker's profile avatars, on a fake home in output/:
a pak's avatars are found next to the program, through a launcher script, and inside
an AppImage (a fake runtime that answers --appimage-mount), and a profile with a
picked avatar gets that picture. GNOME Web, the image's browser, is found and, as the
only browser, opens a link straight away. Only one picker opens at a time.
Run: python3 scripts/test-browser-picker/run.py"""
import importlib.machinery
import json
import os
import pathlib
import shutil
import struct
import sys
import threading
import time
import zlib

REPO = pathlib.Path(__file__).resolve().parents[2]
T = REPO / 'output' / 'test-browser-picker'
shutil.rmtree(T, ignore_errors=True)
T.mkdir(parents=True)
os.environ.update(HOME=str(T), XDG_CONFIG_HOME=str(T / '.config'), XDG_CACHE_HOME=str(T / '.cache'),
                  XDG_DATA_HOME=str(T / '.local/share'), XDG_RUNTIME_DIR=str(T))
bp = importlib.machinery.SourceFileLoader(
    'bp', str(REPO / 'system_files/usr/libexec/oni-blue/browser-picker')).load_module()


def png(size, tag):
    chunk = lambda k, d: struct.pack('>I', len(d)) + k + d + struct.pack('>I', zlib.crc32(k + d))
    return (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', size, size, 8, 6, 0, 0, 0))
            + chunk(b'tEXt', tag.encode()) + chunk(b'IEND', b''))


def pak(path):
    """A version 5 pak: noise, 27 old avatars (64 px), 29 new ones (128 px), noise."""
    res = {100: b'x' * 10}
    res.update({200 + i: png(64, f'old{i}') for i in range(27)})
    res.update({227 + i: png(128, f'new{27 + i}') for i in range(29)})
    res[256] = b'y'
    ids = sorted(res)
    off = 12 + 6 * (len(ids) + 1)
    head, body = b'', b''
    for r in ids:
        head += struct.pack('<HI', r, off + len(body))
        body += res[r]
    head += struct.pack('<HI', 0, off + len(body))
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(struct.pack('<IIHH', 5, 1, len(ids), 0) + head + body)


fails = 0


def ck(name, ok):
    global fails
    print(('ok   ' if ok else 'FAIL ') + name)
    fails += not ok


# 1. Native: the pak sits next to the program
pak(T / 'opt/browser/chrome_200_percent.pak')
prog = T / 'opt/browser/browser'
prog.write_bytes(b'\x7fELF' + b'\0' * 60)
ck('pak next to the program', bp.pak_files('x', [str(prog)], 'x.desktop') == [str(T / 'opt/browser/chrome_200_percent.pak')])

# 2. A launcher script that starts an AppImage by $HOME path (like our Thorium launcher)
app = T / 'Applications/Browser.AppImage'
app.parent.mkdir(parents=True)
mnt = T / 'mnt'
pak(mnt / 'opt/browser/chrome_200_percent.pak')
# The fake AppImage: ELF + "AI\2" header bytes for is_appimage, run through sh by the test
app.write_bytes(b'\x7fELF\x02\x01\x01\x00AI\x02\n')
wrap = T / 'bin/browser-wrapper'
wrap.parent.mkdir()
wrap.write_text('#!/bin/sh\nexec "$HOME/Applications/Browser.AppImage" "$@"\n')
wrap.chmod(0o755)
ck('launcher script leads to the AppImage', bp.pak_files('appbrowser', [str(wrap)], 'appbrowser.desktop') == [str(app)])

# 3. Inside the AppImage: the runtime mounts it and prints the folder
runtime = T / 'bin/fake-runtime'
runtime.write_text(f'#!/bin/sh\n[ "$1" = --appimage-mount ] || exit 1\necho {mnt}\nexec sleep 30\n')
runtime.chmod(0o755)
real_popen = bp.subprocess.Popen
bp.subprocess.Popen = lambda args, **kw: real_popen([str(runtime)] + args[1:], **kw)
found = bp.appimage_avatars(str(app))
ck('avatars read from the mounted AppImage', len(found) == 56 and b'new30' in found[30] and b'old26' in found[26])
app.chmod(0o666)
try:
    bp.appimage_avatars(str(app))
    ck('an AppImage anyone can change is never run', False)
except ValueError:
    ck('an AppImage anyone can change is never run', True)
app.chmod(0o755)
# A runtime that never answers: given up after the timeout, and its whole group is gone
runtime.write_text('#!/bin/sh\nsleep 30 &\nexec sleep 30\n')
real_select = bp.select.select
bp.select.select = lambda r, w, x, t: real_select(r, w, x, 0.5)
try:
    bp.appimage_avatars(str(app))
    ck('a hanging runtime times out', False)
except TimeoutError:
    ck('a hanging runtime times out', True)
bp.select.select = real_select
runtime.write_text(f'#!/bin/sh\n[ "$1" = --appimage-mount ] || exit 1\necho {mnt}\nexec sleep 30\n')

# 4. A Chromium-family profile with a picked avatar gets that picture, a fresh one the person
root = T / '.config/appbrowser'
root.mkdir(parents=True)
(root / 'Local State').write_text(json.dumps({'profile': {'info_cache': {
    'Default': {'name': 'Personal', 'avatar_icon': 'chrome://theme/IDR_PROFILE_AVATAR_30'},
    'Profile 1': {'name': 'Work', 'avatar_icon': 'chrome://theme/IDR_PROFILE_AVATAR_26'}}}}))
profs = bp.chromium_profiles(str(root), avatars=bp.Avatars('appbrowser', [str(app)], 'appbrowser.desktop'))
bp.subprocess.Popen = real_popen
p0, p1 = profs
ck('picked avatar shows its picture', p0['photo'].endswith('appbrowser-30.png') and b'new30' in open(p0['photo'], 'rb').read())
ck('placeholder avatar draws the person', p1['photo'] == '' and p1['person'])
ck('copies are kept with the AppImage signature', (T / '.cache/oni-blue/browser-avatars/appbrowser.sig').read_text().strip()
   == f'{app.stat().st_size}:{int(app.stat().st_mtime)}')

# 5. GNOME Web (in the image): found by its menu entry, one profile, and as the only
# browser a link opens in it straight away (when links ask only if there's a choice), a
# new window without one, private in incognito
apps = T / 'share/applications'
apps.mkdir(parents=True)
(apps / 'org.gnome.Epiphany.desktop').write_text('[Desktop Entry]\nName=Web\nExec=epiphany %U\nIcon=org.gnome.Epiphany\n')
os.environ['XDG_DATA_DIRS'] = str(T / 'share')
calls = []
real_call = bp.subprocess.call
bp.subprocess.call = lambda args, **kw: calls.append(args) or 0
web = bp.installed(light=True)
ck('GNOME Web is found', [(b['id'], b['name'], [p['id'] for p in b['profiles']]) for b in web]
   == [('epiphany', 'GNOME Web', [''])])
bp.main(['https://example.org/'])
ck('"Always ask" (the default since 2026-11-28) still shows the picker', calls and calls[0][-3:] == ['qs', '-p', bp.QML])
calls.clear()
bp.set_setting('ask', '"choice"')
bp.main(['https://example.org/'])
ck('"Ask if there\'s a choice": the only browser opens a link straight away',
   calls == [[bp.LAUNCH, 'epiphany', 'https://example.org/']])
calls.clear()
bp.main(['--launch', 'epiphany', '', '--private'])
bp.main(['--launch', 'epiphany', ''])
ck('private and new window', calls == [[bp.LAUNCH, 'epiphany', '--incognito-mode'], [bp.LAUNCH, 'epiphany', '--new-window']])

# 6. One picker at a time (2026-12-07): two would take the keyboard from each other.
# Super+B with one up opens no second one; a link waits for it to close, never lost.
bp.set_setting('ask', '"always"')
logged = []
bp.log = logged.append   # not the host's journal
held = bp.lock_picker(None)
calls.clear()
bp.main(['--show'])
ck('Super+B with a picker up opens no second one, and says so in the log',
   calls == [] and logged == ["one is open already, so this one (new window) isn't opened"])
threading.Timer(0.5, held.close).start()
t0 = time.monotonic()
bp.main(['https://example.org/'])
ck('a link waits for the open picker to close, then asks', len(calls) == 1
   and calls[0][-3:] == ['qs', '-p', bp.QML] and time.monotonic() - t0 >= 0.4)
calls.clear()
bp.main(['--show'])
ck('Super+B opens it when none is up', len(calls) == 1)
bp.subprocess.call = real_call

shutil.rmtree(T, ignore_errors=True)
print('all passed' if not fails else f'{fails} failed')
sys.exit(1 if fails else 0)
