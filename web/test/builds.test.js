import assert from 'node:assert/strict';
import test from 'node:test';
import { checksum, fileUrl, groupBuilds, listBuilds, renderBuilds } from '../worker/builds.js';
import { parseKey } from '../src/lib/editions.js';

const object = (key, day) => ({ key, size: 5_378_736_128, uploaded: new Date(`2026-12-0${day}T10:00:00Z`) });
const bucket = (pages, files = {}) => ({
  list: async ({ cursor }) => pages[cursor ?? 0],
  get: async (key) => (key in files ? { text: async () => files[key] } : null),
});

test('lists every ISO across pages, newest first, and nothing else', async () => {
  const builds = await listBuilds(bucket([
    { objects: [object('images/oni-blue-dx-45.20261201.7-x86_64.iso', 1), object('images/oni-blue-dx-45.20261201.7-x86_64.iso.sha256', 1)], truncated: true, cursor: 1 },
    { objects: [object('images/oni-blue-dx-45.20261203.9-x86_64.iso', 3), object('images/<script>.iso', 4), object('images/oni-blue-dx-45.20261203.8-x86_64.iso', 2)], truncated: false },
  ]));
  assert.deepEqual(builds.map((b) => b.version), ['45.20261203.9', '45.20261203.8', '45.20261201.7']);
});

test('reads a checksum only when the file holds one', async () => {
  const sha = 'a'.repeat(64);
  const b = bucket([], { 'x.iso.sha256': `${sha}  x.iso\n`, 'y.iso.sha256': '<html>' });
  assert.equal(await checksum(b, { key: 'x.iso' }), sha);
  assert.equal(await checksum(b, { key: 'y.iso' }), null);
  assert.equal(await checksum(b, { key: 'z.iso' }), null);
});

test('links every build to the files address, and says so when there is none', () => {
  const builds = [{ key: 'images/oni-blue-dx-45.20261203.9-x86_64.iso', version: '45.20261203.9', size: 5_378_736_128, uploaded: new Date('2026-12-03T10:00:00Z') }];
  const builds2 = builds.map((b) => ({ ...b, ...parseKey(b.key) }));
  const html = renderBuilds(builds2, { [builds[0].key]: 'b'.repeat(64) }, 'https://files.example');
  assert.match(html, /href="https:\/\/files\.example\/images\/oni-blue-dx-45\.20261203\.9-x86_64\.iso"/);
  assert.match(html, /\.iso\.sha256"/);
  assert.match(html, /5\.4 GB/);
  assert.match(html, /3 Dec 2026, 10:00 UTC/);
  assert.match(renderBuilds([], null, ''), /No installer/);
});

test('encodes file addresses', () => {
  assert.equal(fileUrl('https://f.example', 'images/a b"<.iso'), 'https://f.example/images/a%20b%22%3C.iso');
});

test('reads every edition and architecture from file names', () => {
  assert.deepEqual(parseKey('images/oni-blue-dx-45.20261205.87-x86_64.iso'), { image: 'oni-blue-dx', version: '45.20261205.87', arch: 'x86_64' });
  assert.deepEqual(parseKey('images/oni-blue-45.1-aarch64.iso'), { image: 'oni-blue', version: '45.1', arch: 'aarch64' });
  assert.deepEqual(parseKey('images/oni-blue-dx-asahi-45.1-aarch64.iso'), { image: 'oni-blue-dx-asahi', version: '45.1', arch: 'aarch64' });
  assert.equal(parseKey('images/oni-blue-dx-45.1-x86_64.iso.sha256'), null);
  assert.equal(parseKey('images/other-45.1-x86_64.iso'), null);
});

test('groups builds by edition and architecture, each with its own heading', async () => {
  const builds = await listBuilds(bucket([{ objects: [
    object('images/oni-blue-dx-45.2-x86_64.iso', 2), object('images/oni-blue-dx-45.1-x86_64.iso', 1),
    object('images/oni-blue-dx-45.2-aarch64.iso', 3),
  ], truncated: false }]));
  const groups = groupBuilds(builds);
  assert.deepEqual(groups.map((g) => [g.image, g.arch, g.builds.length]), [['oni-blue-dx', 'aarch64', 1], ['oni-blue-dx', 'x86_64', 2]]);
  const html = renderBuilds(builds, {}, 'https://f.example');
  assert.match(html, /data-image="oni-blue-dx" data-arch="aarch64"/);
  assert.match(html, /Oni Blue DX for ARM PCs \(aarch64\)/);
  assert.match(html, /Oni Blue DX for Intel or AMD PCs \(x86_64\)/);
  assert.match(html, /\(2\)<\/summary>/);
});
