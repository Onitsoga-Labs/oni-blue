import assert from 'node:assert/strict';
import test from 'node:test';
import { checksum, fileUrl, listBuilds, renderBuilds } from '../worker/builds.js';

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
  const html = renderBuilds(builds, 'b'.repeat(64), 'https://files.example');
  assert.match(html, /href="https:\/\/files\.example\/images\/oni-blue-dx-45\.20261203\.9-x86_64\.iso"/);
  assert.match(html, /\.iso\.sha256"/);
  assert.match(html, /5\.4 GB/);
  assert.match(html, /3 Dec 2026, 10:00 UTC/);
  assert.match(renderBuilds([], null, ''), /No installer/);
});

test('encodes file addresses', () => {
  assert.equal(fileUrl('https://f.example', 'images/a b"<.iso'), 'https://f.example/images/a%20b%22%3C.iso');
});
