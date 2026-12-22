#!/usr/bin/python3 -I
"""Offline test of scripts/community.py: the report on a submission and the new versions it
prepares, with an invented project in place of GitHub. Must end with "failed 0".
  scripts/test-community.py
"""
import contextlib
import datetime
import hashlib
import importlib.machinery
import importlib.util
import io
import json
import os
import sys
import tempfile

here = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
loader = importlib.machinery.SourceFileLoader('community', os.path.join(here, 'community.py'))
c = importlib.util.module_from_spec(importlib.util.spec_from_loader('community', loader))
loader.exec_module(c)
passed = failed = 0


def check(what, ok, got=None):
    global passed, failed
    passed, failed = passed + bool(ok), failed + (not ok)
    print(f"  {'PASS' if ok else 'FAIL'} {what}" + ('' if ok else f'\n       got: {got!r}'))


def ago(days):
    return (datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(days=days)).strftime('%Y-%m-%dT%H:%M:%SZ')


def sha(b):
    return hashlib.sha256(b).hexdigest()


hub, files, virus = {}, {}, []
c.api = lambda path: hub.get(path)


def download(url, path):
    if url not in files:
        raise OSError('404')
    with open(path, 'wb') as f:
        f.write(files[url])
    return sha(files[url])


c.download = download
c.scan = lambda m, t, d, path, work: (not virus, '**ClamAV: Test.Virus.**' if virus else 'ClamAV found nothing.')


def release(v, *names, **more):
    r = dict(tag_name='v' + v, published_at=ago(3), assets=[dict(name=n) for n in names], **more)
    hub[f'repos/somebody/demo/releases/tags/v{v}'] = hub['repos/somebody/demo/releases/latest'] = r
    for n in names:
        files[f'https://github.com/somebody/demo/releases/download/v{v}/{n}'] = (v + n).encode()


with tempfile.TemporaryDirectory() as tmp:
    c.TOOLS = tmp
    langs = [n[:-5] for n in os.listdir(os.path.join(c.APP, 'translations')) if n.endswith('.json')]
    f = 'demo-1.0-x86_64.tar.gz'
    good = dict(id='demo-tool', name='Demo Tool', by='Somebody', about='Does a demo in the terminal.', needs='Nothing.',
                site='https://demo.test', docs='', license='MIT', repo='somebody/demo', type='cli', command='demo-tool',
                version='1.0', tag='v1.0', submitted_by='somebody',
                downloads=dict(x86_64=dict(file=f, sha256=sha(('1.0' + f).encode()), program='demo-1.0/demo-tool')),
                translations={n: dict(about='Demo.', needs='Demo.') for n in langs})
    path = os.path.join(tmp, 'demo-tool.json')
    project = dict(full_name='somebody/demo', created_at=ago(400), pushed_at=ago(2), stargazers_count=900,
                   license=dict(spdx_id='MIT'))

    def report(author='somebody', p=None, text=None, **change):
        hub['repos/somebody/demo'] = dict(project, **(p or {}))
        with open(path, 'w', encoding='utf-8') as out:
            out.write(text if text is not None else json.dumps(dict(good, **change)))
        return c.report(path, author)

    hub['repos/somebody/demo/contributors?per_page=100'] = [dict(login='Helper')]
    release('1.0', f)
    print('== The report')
    text, ok = report()
    check('a good one: no problems found', ok and 'no problems found' in text and 'Look at this' not in text, text)
    for what, kw, words, fine in (
            ('a wrong checksum must be fixed', dict(downloads=dict(x86_64=dict(good['downloads']['x86_64'], sha256='0' * 64))), "doesn't match", False),
            ('a release that is not there', dict(tag='v9', version='9'), 'no release v9', False),
            ('a file that is not in the release', dict(downloads=dict(x86_64=dict(good['downloads']['x86_64'], file='no.tar.gz'))), 'has no file no.tar.gz', False),
            ('missing languages', dict(translations={}), f'{len(langs)} languages', False),
            ('someone else sent it', dict(author='stranger'), 'stranger opened this', True),
            ('not one of its developers', dict(submitted_by='stranger', author='stranger'), "isn't one of the project's developers", True),
            ('a new project with no stars', dict(p=dict(created_at=ago(5), stargazers_count=0)), '5 days old, 0 stars', True),
            ('an archived project', dict(p=dict(archived=True)), 'archived', True),
            ('another license', dict(p=dict(license=dict(spdx_id='GPL-3.0'))), 'GPL-3.0', True),
            ('a project that moved', dict(p=dict(full_name='other/demo')), 'now other/demo', False),
            ('not JSON', dict(text='{'), 'not valid JSON', False),
            ('the same field twice', dict(text='{"id": "a", "id": "b"}'), 'twice', False)):
        text, ok = report(**kw)
        check(what, words in text and ok == fine and 'no problems found' not in text, (ok, text))
    text, ok = report(submitted_by='helper', author='helper')
    check('a contributor is one of its developers', 'helper works on the project' in text, text)
    virus.append(1)
    text, ok = report()
    check('a virus shows under "Look at this"', 'Test.Virus' in text.split('**Fine**')[0], text)
    virus.clear()
    text, ok = report(text=json.dumps(dict(good, **{'x](http://evil.test) @everyone <img>': 1})))
    check('markup in a field name stays out of the comment',
          not ok and '](http' not in text and '<img' not in text and '@' not in text, text)
    del hub['repos/somebody/demo']
    check('no such project', c.report(path, '')[1] is False)

    print('== New versions')
    m = c.ai_tools(tmp)
    c.ai_tools = lambda folder: m
    check('the newest already: nothing', c.newest(m, good) is None)
    f2 = f.replace('1.0', '1.1')
    release('1.1', f2)
    new = c.newest(m, good)
    d = (new or {}).get('downloads', {}).get('x86_64', {})
    check('a newer release: version, tag, file, program and checksum', new and (new['version'], new['tag']) == ('1.1', 'v1.1')
          and d == dict(file=f2, sha256=sha(('1.1' + f2).encode()), program='demo-1.1/demo-tool'), new)
    check('its words stay as approved', new and new['about'] == good['about'] and new['translations'] == good['translations'])

    def updates(t):
        with open(path, 'w', encoding='utf-8') as out:
            json.dump(t, out)
        so, se = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(so), contextlib.redirect_stderr(se):
            c.updates()
        return so.getvalue(), se.getvalue(), json.load(open(path, encoding='utf-8'))['version']
    got = updates(good)
    check('updates writes it into the file and names it', got[0] == 'demo-tool 1.1\n' and got[2] == '1.1', got)
    got = updates(dict(good, withdrawn=True))
    check('a withdrawn tool gets none', got[0] == '' and got[2] == '1.0', got)
    release('1.2', 'renamed.tar.gz')
    got = updates(good)
    check('files named another way: a warning, and the file stays', got[0] == '' and 'has no file' in got[1] and got[2] == '1.0', got)

print(f'\npassed {passed}, failed {failed}')
sys.exit(1 if failed else 0)
