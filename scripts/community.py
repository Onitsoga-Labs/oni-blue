#!/usr/bin/python3 -I
"""Checks on the AI tools people submit (community/README.md; docs/MAINTAINING.md ->
Community tools). A submission is data: nothing here runs what's in one, except `try` and
`start`, which .github/workflows/community-try.yml runs only inside a throwaway container.

  scripts/community.py check FILE...           the file itself: every field, translations
  scripts/community.py report FILE [AUTHOR]    a Markdown report: the file, its project and
                                               release on GitHub, the download and a virus scan
  scripts/community.py try FILE                in a container only: install it and say what changed
  scripts/community.py start FILE              then, with no network: start a command, say what it made
  scripts/community.py updates                 write newer releases into the files; prints each id changed
Exits 1 when something must be fixed first. GITHUB_TOKEN raises GitHub's hourly limit.
"""
import datetime
import hashlib
import importlib.machinery
import importlib.util
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request

REPO = os.path.join(os.path.dirname(os.path.realpath(__file__)), '..')
TOOLS = os.path.join(REPO, 'community', 'tools')
LIB = os.path.join(REPO, 'system_files', 'usr', 'libexec', 'oni-blue', 'ai-tools')
APP = os.path.join(REPO, 'system_files', 'usr', 'share', 'oni-blue', 'ai-tools-app')
MOST = 1 << 30          # the biggest download we take: 1 GB
API = 'https://api.github.com/'


def ai_tools(community):
    """The same code a PC runs, so a submission can't pass here and fail there."""
    os.environ.update(ONI_AI_FACTS=os.path.join(APP, 'facts.json'), ONI_AI_COMMUNITY=community)
    sys.dont_write_bytecode = True
    loader = importlib.machinery.SourceFileLoader('ai_tools', LIB)
    m = importlib.util.module_from_spec(importlib.util.spec_from_loader('ai_tools', loader))
    loader.exec_module(m)
    return m


def load(path):
    if os.path.getsize(path) > 100_000:
        raise ValueError('the file is too big')

    def once(pairs):
        if len({k for k, _ in pairs}) != len(pairs):
            raise ValueError('the same field is there twice')
        return dict(pairs)
    with open(path, encoding='utf-8') as f:
        return json.load(f, object_pairs_hook=once)


def stem(path):
    return os.path.basename(path).removesuffix('.json')


def problems(m, path):
    """(what must be fixed, the submission or None)."""
    try:
        t = load(path)
    except (OSError, ValueError, RecursionError) as e:
        return [f'This is not valid JSON: {plain(e)}'], None
    bad = m.community_bad(t, stem(path))
    if not bad:
        for n in sorted(os.listdir(TOOLS)):
            if n.endswith('.json') and n != os.path.basename(path):
                try:
                    if load(os.path.join(TOOLS, n)).get('command') == t['command']:
                        bad.append(f"`command`: {n} already uses {t['command']}")
                except (ValueError, AttributeError):
                    pass
    return bad, t if not bad else None


def plain(s):
    """Text from outside, safe in Markdown: one line, no markup, no mentions."""
    return re.sub(r'[^\w .,:;/+()=-]', '', str(s).replace('\n', ' '))[:200]


def api(path):
    req = urllib.request.Request(API + path, headers={'Accept': 'application/vnd.github+json', 'User-Agent': 'oni-blue-community'})
    if os.environ.get('GITHUB_TOKEN'):
        req.add_unredirected_header('Authorization', 'Bearer ' + os.environ['GITHUB_TOKEN'])
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        raise


def download(url, path):
    """Its SHA-256."""
    h, n = hashlib.sha256(), 0
    with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'oni-blue-community'}), timeout=60) as r, \
            open(path, 'wb') as f:
        while chunk := r.read(1 << 20):
            n += len(chunk)
            if n > MOST:
                raise ValueError('the download is over 1 GB')
            h.update(chunk)
            f.write(chunk)
    return h.hexdigest()


def appimage_files(path, dest):
    """Unpack an AppImage without running it: the file system starts where its ELF part ends."""
    with open(path, 'rb') as f:
        h = f.read(64)
    if h[:4] != b'\x7fELF' or h[4] != 2:
        return False
    off = struct.unpack_from('<Q', h, 40)[0] + struct.unpack_from('<H', h, 58)[0] * struct.unpack_from('<H', h, 60)[0]
    return subprocess.run(['unsquashfs', '-q', '-n', '-no-xattrs', '-o', str(off), '-d', dest, path],
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0


def scan(m, t, d, path, work):
    """(fine, what to say): ClamAV over the download and what's inside it."""
    if not shutil.which('clamscan'):
        return False, 'No virus scan: ClamAV is not installed here.'
    look, note = [path], ''
    inside = os.path.join(work, 'inside')
    if m.packing(t, d) == 'appimage':
        if appimage_files(path, inside):
            look.append(inside)
        else:
            note = ' Its inside could not be opened, so only the outside was scanned.'
    r = subprocess.run(['clamscan', '-r', '--infected', '--no-summary', '--max-filesize=2000M', '--max-scansize=2000M',
                        '--alert-exceeds-max=yes', *look], capture_output=True, text=True)
    if r.returncode == 0:
        return not note, 'ClamAV found nothing.' + note
    found = sorted({plain(l.rsplit(': ', 1)[-1]) for l in r.stdout.splitlines() if l.endswith('FOUND')})
    return False, f"**ClamAV: {', '.join(found) or 'the scan failed'}.**"


def days(when):
    return (datetime.datetime.now(datetime.timezone.utc) - datetime.datetime.fromisoformat(when.replace('Z', '+00:00'))).days


def report(path, author):
    """Markdown for the owner. Returns (text, nothing must be fixed)."""
    m = ai_tools(TOOLS)
    bad, t = problems(m, path)
    if bad:
        return '\n'.join([f'### `{plain(stem(path))}`: needs changes', ''] + [f'- {b}' for b in bad]), False
    fix, look, fine = [], [], []           # must change; worth a look; good
    missing = m.untranslated(t)
    if missing:
        fix.append(f"It needs `about` and `needs` in {len(missing)} languages before it shows in the app. Oni Blue adds these.")
    if author and author.lower() != t['submitted_by'].lower():
        look.append(f"`submitted_by` is {t['submitted_by']}, but {plain(author)} opened this.")

    p = api('repos/' + t['repo'])
    if not p:
        return f"### `{t['id']}`: needs changes\n\n- `repo`: GitHub has no public project {t['repo']}", False
    if p['full_name'].lower() != t['repo'].lower():
        fix.append(f"The project is now {plain(p['full_name'])}. Use that name in `repo`.")
    if p.get('archived') or p.get('disabled'):
        look.append('The project is archived: nobody works on it any more.')
    if p.get('fork'):
        look.append(f"It's a copy (fork) of {plain((p.get('parent') or {}).get('full_name', 'another project'))}.")
    age, stars, quiet = days(p['created_at']), p['stargazers_count'], days(p['pushed_at'])
    (look if age < 90 or stars < 50 or quiet > 365 else fine).append(
        f"Project: {age} days old, {stars} stars, last change {quiet} days ago.")
    has = (p.get('license') or {}).get('spdx_id') or 'none'
    if has != t['license']:
        look.append(f"GitHub reads its license as {plain(has)}; the file says {t['license'] or 'closed source'}.")
    else:
        fine.append(f'License: {plain(has)}.')
    owner = t['repo'].split('/')[0].lower()
    people = [c.get('login', '').lower() for c in api(f"repos/{t['repo']}/contributors?per_page=100") or []]
    if t['submitted_by'].lower() == owner or t['submitted_by'].lower() in people:
        fine.append(f"{t['submitted_by']} works on the project.")
    else:
        look.append(f"{t['submitted_by']} isn't one of the project's developers on GitHub.")

    rel = api(f"repos/{t['repo']}/releases/tags/{urllib.parse.quote(t['tag'], safe='')}")
    if not rel or rel.get('draft'):
        fix.append(f"`tag`: the project has no release {t['tag']}.")
        rel = {'assets': []}
    else:
        if rel.get('prerelease'):
            look.append('This release is marked as a test version (pre-release).')
        if t['version'] not in t['tag']:
            look.append(f"`version` {t['version']} isn't part of the tag {t['tag']}.")
        fine.append(f"Released {days(rel['published_at'])} days ago.")
    files = []
    for arch, d in t['downloads'].items():
        a = next((x for x in rel['assets'] if x['name'] == d['file']), None)
        if not a:
            if rel.get('published_at'):
                fix.append(f"`downloads.{arch}`: the release has no file {d['file']}.")
            continue
        with tempfile.TemporaryDirectory() as w:
            f = os.path.join(w, 'download')
            try:
                got = download(m.approved_url(t, d), f)
            except (OSError, ValueError) as e:
                fix.append(f"`downloads.{arch}`: it didn't download ({plain(e)}).")
                continue
            files.append(f"- {arch}: {d['file']}, {os.path.getsize(f) / 1e6:.1f} MB, "
                         f"[look it up on VirusTotal](https://www.virustotal.com/gui/file/{got})")
            if got != d['sha256']:
                fix.append(f"`downloads.{arch}.sha256` doesn't match. The file's is `{got}`.")
                continue
            clean, words = scan(m, t, d, f, w)
            (fine if clean else look).append(f'{arch}: the checksum matches. {words}')
    out = [f"### `{t['id']}`: " + ('needs changes' if fix else 'read this before you merge' if look else 'no problems found'), '',
           f"`{t['name']}` {t['version']} by `{t['by']}`: {plain(t['about'])}", '',
           f"Project: https://github.com/{t['repo']} · Website: `{t['site']}`"]
    for head, lines in (('Must be fixed', fix), ('Look at this', look), ('Fine', fine)):
        if lines:
            out += ['', f'**{head}**', *(f'- {l}' for l in lines)]
    if files:
        out += ['', '**Downloads**', *files]
    out += ['', 'No check can prove a program is safe. Merging puts this version, and only this one, in AI Tools.']
    return '\n'.join(out), not fix


def tree(top):
    return {os.path.join(d, n) for d, _, fs in os.walk(top) for n in fs}


def contained():
    if not os.path.exists('/run/.containerenv'):
        sys.exit('This runs what was submitted. Only in a container: see .github/workflows/community-try.yml')


def try_it(path):
    """Install it the way a PC does and list the files."""
    contained()
    t = load(path)
    with tempfile.TemporaryDirectory() as only:
        # It's listed only when translated: English stands in, for this run
        langs = [n[:-5] for n in os.listdir(os.path.join(APP, 'translations')) if n.endswith('.json')]
        with open(os.path.join(only, stem(path) + '.json'), 'w', encoding='utf-8') as f:
            json.dump(dict(t, translations={n: dict(about=t['about'], needs=t['needs']) for n in langs}), f)
        m = ai_tools(only)
        rows = [r for r in m.ROWS if r['community']]
        if t.get('withdrawn'):
            print('Withdrawn: nothing to install.')
            return True
        if not rows:
            sys.exit(f"{stem(path)} isn't listed: its file has a problem, or the system already has {plain(t.get('command'))}")
        p = rows[0]['cli'] or rows[0]['app']
        if m.ARCH not in p['arch']:
            print(f'Not made for {m.ARCH}: not tried here.')
            return True
        home = os.path.expanduser('~')
        before = tree(home)
        ok = m.install_cli(p) if rows[0]['cli'] else m.install_app(p)
        new = sorted(tree(home) - before)
        own = os.path.join(m.APPS_DIR, p['id']) + '/'
        print(f"\nInstall: {'worked' if ok else 'FAILED'}. New files outside its own folder:")
        for f in (f for f in new if not f.startswith(own)):
            print('  ~' + f[len(home):])
        entries = [os.path.basename(f) for f in new if f.endswith('.desktop') and '/share/applications/' in f and not f.startswith(own)]
        if entries:
            print("Menu entries (must not have another app's name):", ', '.join(entries))
        return bool(ok)


def start(path):
    """What a command does when it's only asked its version. An app needs a screen: not tried."""
    contained()
    t, home = load(path), os.path.expanduser('~')
    prog = os.path.join(home, '.local', 'bin', t['command'])
    if t['type'] != 'cli' or not os.path.exists(prog):
        print('Not a command, or not installed here: not started.')
        return
    before = tree(home)
    print(f"{t['command']} --version, with no network, 20 seconds at most:", flush=True)
    r = subprocess.run(['timeout', '20', prog, '--version'], stdin=subprocess.DEVNULL)
    print(f'It ended with {r.returncode}. Files it made:')
    for f in sorted(tree(home) - before) or ['  none']:
        print(f if f == '  none' else '  ~' + f[len(home):])


def newest(m, t):
    """The submission with the project's newest release in it, None when it has that already."""
    rel = api(f"repos/{t['repo']}/releases/latest")
    if not rel or rel['tag_name'] == t['tag']:
        return None
    tag = rel['tag_name']
    # The version is written in the tag the way it was before: v1.2.0 -> 1.2.0
    i = t['tag'].find(t['version'])
    head, tail = (t['tag'][:i], t['tag'][i + len(t['version']):]) if i >= 0 else ('', '')
    if not (tag.startswith(head) and tag.endswith(tail)):
        raise ValueError(f'its tags are named another way now ({plain(tag)})')
    ver = tag[len(head):len(tag) - len(tail)]
    new = dict(t, version=ver, tag=tag, downloads={})
    for arch, d in t['downloads'].items():
        name = d['file'].replace(t['tag'], tag).replace(t['version'], ver)
        if not any(a['name'] == name for a in rel['assets']):
            raise ValueError(f'{plain(tag)} has no file {plain(name)}')
        new['downloads'][arch] = dict(d, file=name)
        if 'program' in d:
            new['downloads'][arch]['program'] = d['program'].replace(t['tag'], tag).replace(t['version'], ver)
        with tempfile.TemporaryDirectory() as w:
            new['downloads'][arch]['sha256'] = download(m.approved_url(new, new['downloads'][arch]), os.path.join(w, 'f'))
    bad = m.community_bad(new, t['id'])
    if bad:
        raise ValueError(plain('; '.join(bad)))
    return new


def updates():
    m = ai_tools(TOOLS)
    for n in sorted(os.listdir(TOOLS)):
        path = os.path.join(TOOLS, n)
        if not n.endswith('.json'):
            continue
        bad, t = problems(m, path)
        if bad or t.get('withdrawn'):
            continue
        try:
            new = newest(m, t)
        except (OSError, ValueError) as e:          # this one waits; the others still go on
            print(f"::warning::{t['id']}: no update prepared: {plain(e)}", file=sys.stderr)
            continue
        if new:
            with open(path, 'w', encoding='utf-8') as f:
                f.write(json.dumps(new, ensure_ascii=False, indent=2) + '\n')
            print(t['id'], new['version'])


def main(a):
    if a[:1] == ['check'] and len(a) > 1:
        m, ok = ai_tools(TOOLS), True
        for path in a[1:]:
            bad, t = problems(m, path)
            miss = m.untranslated(t) if t else []
            bad += [f"no translation yet: {', '.join(miss)}"] if miss else []
            ok = ok and not bad
            print(f"{path}: {'OK' if not bad else ''}", *(f'  - {b}' for b in bad), sep='\n' if bad else '')
        return 0 if ok else 1
    if a[:1] == ['report'] and len(a) in (2, 3):
        text, ok = report(a[1], a[2] if len(a) > 2 else '')
        print(text)
        return 0 if ok else 1
    if a[:1] == ['try'] and len(a) == 2:
        return 0 if try_it(a[1]) else 1
    if a[:1] == ['start'] and len(a) == 2:
        start(a[1])
        return 0
    if a == ['updates']:
        updates()
        return 0
    print(__doc__)
    return 2


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
