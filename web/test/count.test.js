// Counting visits (lib/count.js, src/scripts/count.js): who is counted, how links become
// events, and that the privacy page lists exactly the events the site sends.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { EVENTS, PIRSCH, blockReason, cleanMeta, downloadFrom, outboundUrl } from '../src/lib/count.js';

const web = join(import.meta.dirname, '..');
const dist = join(web, 'dist');
const SITE = 'https://oniblue.onitsoga.com/download/';

test('who is counted', () => {
  const base = { code: 'abc', host: 'oniblue.onitsoga.com', siteHost: 'oniblue.onitsoga.com', optedOut: false, gpc: false, dnt: false };
  assert.equal(blockReason(base), '');
  assert.equal(blockReason({ ...base, code: '' }), 'nocode');
  assert.equal(blockReason({ ...base, host: 'localhost' }), 'copy');
  assert.equal(blockReason({ ...base, host: 'oni-blue-web.example.workers.dev' }), 'copy');
  assert.equal(blockReason({ ...base, optedOut: true }), 'off');
  assert.equal(blockReason({ ...base, gpc: true }), 'gpc');
  assert.equal(blockReason({ ...base, dnt: true }), 'dnt');
  // A copy never counts, whatever else is set
  assert.equal(blockReason({ ...base, host: 'localhost', gpc: true, optedOut: true }), 'copy');
});

test('installer links become downloads', () => {
  const iso = 'https://files.oniblue.onitsoga.com/images/oni-blue-dx-nvidia-45.20261210.113-x86_64.iso';
  assert.deepEqual(downloadFrom(iso, SITE), { file: 'iso', image: 'oni-blue-dx-nvidia', version: '45.20261210.113', arch: 'x86_64' });
  assert.deepEqual(downloadFrom(`${iso}.sha256`, SITE), { file: 'sha256', image: 'oni-blue-dx-nvidia', version: '45.20261210.113', arch: 'x86_64' });
  assert.deepEqual(downloadFrom('https://files.example/images/oni-blue-dx-45.1-aarch64.iso', SITE), { file: 'iso', image: 'oni-blue-dx', version: '45.1', arch: 'aarch64' });
  assert.deepEqual(downloadFrom('/download/latest', SITE), { file: 'iso', image: 'oni-blue-dx', arch: 'x86_64', version: 'newest' });
  assert.deepEqual(downloadFrom('/download/latest?image=oni-blue-dx-nvidia-legacy&arch=x86_64', SITE),
    { file: 'iso', image: 'oni-blue-dx-nvidia-legacy', arch: 'x86_64', version: 'newest' });
  for (const other of ['/download/', '/images/notes.txt', 'https://github.com/Onitsoga-Labs/oni-blue', 'https://files.oniblue.onitsoga.com/images/%E0%A4.iso', 'mailto:a@b.c', 'http://[bad']) {
    assert.equal(downloadFrom(other, SITE), null, other);
  }
});

test('meta is short strings, and links lose their query', () => {
  assert.deepEqual(cleanMeta({ a: 1, b: '', c: null, d: undefined, e: '  two\n words ', f: 'x'.repeat(300) }), { a: '1', e: 'two words', f: 'x'.repeat(200) });
  assert.equal(outboundUrl('https://github.com/Onitsoga-Labs/oni-blue/issues?q=token#x'), 'https://github.com/Onitsoga-Labs/oni-blue/issues');
  assert.equal(outboundUrl('mailto:someone@example.com'), '');
  assert.equal(outboundUrl('javascript:void(0)'), '');
});

test('the site sends exactly the events the privacy page lists', () => {
  const names = EVENTS.map((e) => e.name);
  assert.equal(new Set(names).size, names.length, 'an event is listed twice');
  const scripts = join(web, 'src', 'scripts');
  const used = new Set();
  for (const file of readdirSync(scripts).filter((f) => f.endsWith('.js'))) {
    for (const [, name] of readFileSync(join(scripts, file), 'utf8').matchAll(/\bcount\(\s*'([^']+)'/g)) used.add(name);
  }
  for (const name of used) assert.ok(names.includes(name), `“${name}” is sent but not in lib/count.js EVENTS`);
  for (const name of names) assert.ok(used.has(name), `“${name}” is in EVENTS but nothing sends it`);
  const page = readFileSync(join(dist, 'privacy', 'index.html'), 'utf8');
  for (const name of names) assert.ok(page.includes(`<th scope="row">${name}</th>`), `the privacy page doesn't list “${name}”`);
});

test('the script loads from Pirsch only, and only through count.js', () => {
  const headers = readFileSync(join(web, 'public', '_headers'), 'utf8');
  const csp = headers.match(/^\/\*\n(?:\s+.*\n)*?\s+Content-Security-Policy: (.*)$/m)?.[1] ?? '';
  const origin = new URL(PIRSCH.script).origin;
  assert.match(csp, new RegExp(`script-src [^;]*${origin}`), 'script-src must allow Pirsch');
  assert.match(csp, new RegExp(`connect-src [^;]*${origin}`), 'connect-src must allow Pirsch');
  for (const file of readdirSync(dist, { recursive: true }).filter((f) => f.endsWith('.html'))) {
    const html = readFileSync(join(dist, file), 'utf8');
    assert.ok(!html.includes(origin), `${file} loads Pirsch itself; only src/scripts/count.js may`);
  }
  // The welcome guide is the OS's own: it counts nothing, on the OS or here
  const guide = join(dist, 'guide-app');
  if (existsSync(guide)) {
    for (const file of readdirSync(guide, { recursive: true }).filter((f) => /\.(html|js)$/.test(f))) {
      assert.ok(!/pirsch/i.test(readFileSync(join(guide, file), 'utf8')), `guide-app/${file} mentions Pirsch`);
    }
  }
});

test('every page links to the privacy page', () => {
  for (const file of readdirSync(dist, { recursive: true }).filter((f) => f.endsWith('index.html') && !f.startsWith('guide-app'))) {
    assert.ok(readFileSync(join(dist, file), 'utf8').includes('href="/privacy/"'), `${file} has no link to /privacy/`);
  }
});
