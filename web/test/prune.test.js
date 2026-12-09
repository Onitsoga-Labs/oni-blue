import assert from 'node:assert/strict';
import test from 'node:test';
import { plan, prune } from '../worker/prune.js';

const NOW = Date.parse('2026-12-10T12:00:00Z');
const at = (hoursAgo) => new Date(NOW - hoursAgo * 3_600_000);
const iso = (image, version, arch = 'x86_64', hoursAgo = 1) => [
  { key: `images/${image}-${version}-${arch}.iso.sha256`, uploaded: at(hoursAgo) },
  { key: `images/${image}-${version}-${arch}.iso`, uploaded: at(hoursAgo) },
];

test('keeps the newest build per image and architecture, deletes older ones with their checksums', () => {
  const objects = [
    ...iso('oni-blue-dx', '45.20261209.108', 'x86_64', 30),
    ...iso('oni-blue-dx', '45.20261210.109', 'x86_64', 2),
    ...iso('oni-blue-dx', '45.20261209.108', 'aarch64', 30),
    ...iso('oni-blue-dx-nvidia', '45.20261209.108', 'x86_64', 30),
    ...iso('oni-blue-dx-nvidia', '45.20261210.109', 'x86_64', 2),
  ];
  assert.deepEqual(plan(objects, 1, NOW).sort(), [
    'images/oni-blue-dx-45.20261209.108-x86_64.iso',
    'images/oni-blue-dx-45.20261209.108-x86_64.iso.sha256',
    'images/oni-blue-dx-nvidia-45.20261209.108-x86_64.iso',
    'images/oni-blue-dx-nvidia-45.20261209.108-x86_64.iso.sha256',
  ]);
});

test('orders by version, not by upload time or text: .108 is newer than .99', () => {
  const objects = [...iso('oni-blue-dx', '45.20261209.108', 'x86_64', 5), ...iso('oni-blue-dx', '45.20261209.99', 'x86_64', 1)];
  assert.deepEqual(plan(objects, 1, NOW), ['images/oni-blue-dx-45.20261209.99-x86_64.iso', 'images/oni-blue-dx-45.20261209.99-x86_64.iso.sha256']);
});

test('an image that stopped building keeps its last installer, however old', () => {
  assert.deepEqual(plan(iso('oni-blue-dx-nvidia-legacy', '45.20261101.3', 'x86_64', 24 * 60), 1, NOW), []);
});

test('KEEP_BUILDS 2 keeps two, and 0 or nonsense still keeps one', () => {
  const objects = ['45.20261208.1', '45.20261209.2', '45.20261210.3'].flatMap((v) => iso('oni-blue-dx', v));
  assert.deepEqual(plan(objects, 2, NOW), ['images/oni-blue-dx-45.20261208.1-x86_64.iso', 'images/oni-blue-dx-45.20261208.1-x86_64.iso.sha256']);
  assert.equal(plan(objects, 0, NOW).length, 4);
  assert.equal(plan(objects, NaN, NOW).length, 4);
});

test('a checksum whose ISO is still uploading stays; one left by a failed upload goes after 2 days', () => {
  const objects = [
    ...iso('oni-blue-dx', '45.20261209.108', 'x86_64', 30),
    { key: 'images/oni-blue-dx-45.20261210.109-x86_64.iso.sha256', uploaded: at(1) },
    { key: 'images/oni-blue-dx-45.20261205.90-x86_64.iso.sha256', uploaded: at(72) },
  ];
  assert.deepEqual(plan(objects, 1, NOW), ['images/oni-blue-dx-45.20261205.90-x86_64.iso.sha256']);
});

test('never touches a name it does not know', () => {
  const objects = [
    ...iso('oni-blue-dx', '45.20261210.109'),
    { key: 'images/README.txt', uploaded: at(500) },
    { key: 'images/notes.sha256', uploaded: at(500) },
    { key: 'images/oni-blue-dx-45.20261201.1-x86_64.img', uploaded: at(500) },
    { key: 'images/other-45.20261201.1-x86_64.iso', uploaded: at(500) },
  ];
  assert.deepEqual(plan(objects, 1, NOW), []);
});

test('prune lists every page, deletes in one call and lists only images/', async () => {
  const pages = [
    { objects: iso('oni-blue-dx', '45.20261209.108', 'x86_64', 30).map((o) => ({ ...o, size: 1 })), truncated: true, cursor: 'p2' },
    { objects: iso('oni-blue-dx', '45.20261210.109', 'x86_64', 2).map((o) => ({ ...o, size: 1 })), truncated: false },
  ];
  const calls = { list: [], delete: [] };
  const bucket = {
    list: async (opts) => { calls.list.push(opts); return pages[opts.cursor ? 1 : 0]; },
    delete: async (keys) => { calls.delete.push(keys); },
  };
  const log = console.log; console.log = () => {};
  try { await prune(bucket, 1); } finally { console.log = log; }
  assert.deepEqual(calls.list.map((o) => o.prefix), ['images/', 'images/']);
  assert.deepEqual(calls.delete, [['images/oni-blue-dx-45.20261209.108-x86_64.iso', 'images/oni-blue-dx-45.20261209.108-x86_64.iso.sha256']]);
});

test('prune with nothing to delete calls no delete', async () => {
  let deleted = false;
  const bucket = { list: async () => ({ objects: iso('oni-blue-dx', '45.20261210.109'), truncated: false }), delete: async () => { deleted = true; } };
  const log = console.log; console.log = () => {};
  try { await prune(bucket, 1); } finally { console.log = log; }
  assert.equal(deleted, false);
});
