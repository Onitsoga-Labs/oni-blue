import assert from 'node:assert/strict';
import test from 'node:test';
import { checksum, fileUrl, groupBuilds, listBuilds, renderBuilds } from '../worker/builds.js';
import { capitals } from '../src/lib/caps.js';
import { EDITIONS, GRAPHICS, MACHINES, graphicsFromRenderer, groupName, imageFor, imageParts, parseKey, rendererName } from '../src/lib/editions.js';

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
  assert.deepEqual(parseKey('images/oni-blue-dx-nvidia-45.20261207.95-x86_64.iso'), { image: 'oni-blue-dx-nvidia', version: '45.20261207.95', arch: 'x86_64' });
  assert.deepEqual(parseKey('images/oni-blue-dx-nvidia-legacy-45.20261207.95-x86_64.iso'), { image: 'oni-blue-dx-nvidia-legacy', version: '45.20261207.95', arch: 'x86_64' });
  assert.deepEqual(parseKey('images/oni-blue-nvidia-legacy-45.1-x86_64.iso'), { image: 'oni-blue-nvidia-legacy', version: '45.1', arch: 'x86_64' });
  assert.deepEqual(parseKey('images/oni-blue-dx-45.20261207.95-aarch64.iso'), { image: 'oni-blue-dx', version: '45.20261207.95', arch: 'aarch64' });
  assert.equal(parseKey('images/oni-blue-dx-nvidia-open-45.1-x86_64.iso'), null);
  assert.equal(parseKey('images/oni-blue-dx-legacy-45.1-x86_64.iso'), null);
  assert.equal(parseKey('images/oni-blue-dx-45.1-x86_64.iso.sha256'), null);
  assert.equal(parseKey('images/other-45.1-x86_64.iso'), null);
});

test('groups builds by edition and architecture, each with its own heading', async () => {
  const builds = await listBuilds(bucket([{ objects: [
    object('images/oni-blue-dx-45.2-x86_64.iso', 2), object('images/oni-blue-dx-45.1-x86_64.iso', 1),
    object('images/oni-blue-dx-45.2-aarch64.iso', 3),
  ], truncated: false }]));
  const groups = groupBuilds(builds);
  assert.deepEqual(groups.map((g) => [g.image, g.arch, g.builds.length]), [['oni-blue-dx', 'x86_64', 2], ['oni-blue-dx', 'aarch64', 1]]);
  const html = renderBuilds(builds, {}, 'https://f.example');
  assert.match(html, /data-image="oni-blue-dx" data-arch="aarch64"/);
  assert.match(html, /Oni Blue DX for ARM PCs \(aarch64\)/);
  assert.match(html, /for ARM computers that boot with UEFI/);
  assert.match(html, /Oni Blue DX for PCs with AMD or Intel graphics \(x86_64\)/);
  assert.match(html, /\(2\)<\/summary>/);
  assert.doesNotMatch(html, /Secure Boot/);
});

test('NVIDIA builds get their own section, in the picker’s order, with the Secure Boot step', async () => {
  const builds = await listBuilds(bucket([{ objects: [
    object('images/oni-blue-dx-nvidia-legacy-45.3-x86_64.iso', 3), object('images/oni-blue-dx-nvidia-45.2-x86_64.iso', 2),
    object('images/oni-blue-dx-45.4-aarch64.iso', 4), object('images/oni-blue-dx-45.1-x86_64.iso', 1),
  ], truncated: false }]));
  assert.deepEqual(groupBuilds(builds).map((g) => g.image + '/' + g.arch),
    ['oni-blue-dx/x86_64', 'oni-blue-dx-nvidia/x86_64', 'oni-blue-dx-nvidia-legacy/x86_64', 'oni-blue-dx/aarch64']);
  const sections = renderBuilds(builds, {}, 'https://f.example').split('<section').slice(1);
  const [standard, nvidia, legacy, arm] = sections;
  assert.match(nvidia, /data-image="oni-blue-dx-nvidia" data-arch="x86_64"/);
  assert.match(nvidia, /Oni Blue DX for PCs with NVIDIA GTX 16, RTX 20 and newer \(x86_64\)/);
  assert.match(legacy, /Oni Blue DX for PCs with NVIDIA GTX 900 and 10 series \(x86_64\)/);
  for (const s of [nvidia, legacy]) {
    assert.match(s, /Secure Boot: one extra step/);
    assert.match(s, /<code>universalblue<\/code>/);
    assert.match(s, /Not tested on real NVIDIA cards yet/);
  }
  for (const s of [standard, arm]) assert.doesNotMatch(s, /Secure Boot|Not tested/);
  // Every tag pairs an icon with a word
  for (const [, inner] of sections.join('').matchAll(/<span class="tag">(.*?)<\/span>/g)) assert.match(inner, /^<svg class="icon"[^>]*><use href="#i-[a-z-]+"\/><\/svg>[^<]+$/);
});

test('names every image from an edition, its graphics and its computer', () => {
  const [dx, base] = EDITIONS;
  const [pc, arm, mac, bootc] = MACHINES;
  const [standard, nvidia, legacy] = GRAPHICS;
  assert.equal(imageFor(dx, pc, standard), 'oni-blue-dx');
  assert.equal(imageFor(dx, pc, nvidia), 'oni-blue-dx-nvidia');
  assert.equal(imageFor(base, pc, legacy), 'oni-blue-nvidia-legacy');
  assert.equal(imageFor(dx, arm, nvidia), 'oni-blue-dx');
  assert.equal(imageFor(dx, mac, nvidia), 'oni-blue-dx-asahi');
  assert.equal(imageFor(dx, bootc, legacy), 'oni-blue-dx-nvidia-legacy');
  assert.deepEqual(imageParts('oni-blue-dx-nvidia-legacy'), { edition: dx, graphics: legacy, asahi: false });
  assert.deepEqual(imageParts('oni-blue-asahi'), { edition: base, graphics: standard, asahi: true });
  assert.equal(groupName('oni-blue-dx-asahi', 'aarch64'), 'Oni Blue DX for Apple Silicon Macs (aarch64)');
  assert.equal(groupName('oni-blue-nvidia', 'x86_64'), 'Oni Blue for PCs with NVIDIA GTX 16, RTX 20 and newer (x86_64)');
});

test('guesses the graphics from what the browser reports, and only then', () => {
  const cases = {
    'ANGLE (NVIDIA, NVIDIA GeForce RTX 3080 Direct3D11 vs_5_0 ps_5_0, D3D11)': 'nvidia',
    'ANGLE (NVIDIA Corporation, NVIDIA GeForce GTX 1660 SUPER/PCIe/SSE2, OpenGL 4.5.0)': 'nvidia',
    'ANGLE (NVIDIA, NVIDIA Quadro RTX 4000 Direct3D11 vs_5_0 ps_5_0, D3D11)': 'nvidia',
    'ANGLE (NVIDIA, NVIDIA RTX A2000 Laptop GPU Direct3D11 vs_5_0 ps_5_0, D3D11)': 'nvidia',
    'NVIDIA TITAN RTX': 'nvidia',
    'ANGLE (NVIDIA, NVIDIA GeForce GTX 1060 6GB Direct3D11 vs_5_0 ps_5_0, D3D11)': 'nvidia-legacy',
    'NVIDIA GeForce GTX 980, or similar': 'nvidia-legacy',
    'ANGLE (NVIDIA, NVIDIA GeForce GTX 960M Direct3D11 vs_5_0 ps_5_0, D3D11)': 'nvidia-legacy',
    'NVIDIA TITAN Xp': 'nvidia-legacy',
    'NVIDIA TITAN V': 'nvidia-legacy',
    'ANGLE (NVIDIA, NVIDIA Quadro P2000 Direct3D11 vs_5_0 ps_5_0, D3D11)': 'nvidia-other',
    'ANGLE (AMD, AMD Radeon RX 6800 XT (0x000073BF) Direct3D11 vs_5_0 ps_5_0, D3D11)': 'amd-intel',
    'ANGLE (Intel, Intel(R) UHD Graphics 620 Direct3D11 vs_5_0 ps_5_0, D3D11)': 'amd-intel',
    'Mesa Intel(R) Xe Graphics (TGL GT2)': 'amd-intel',
    'WebKit WebGL': null,
    'Apple GPU': null,
    'ANGLE (Google, Vulkan 1.3.0 (SwiftShader Device (Subzero) (0x0000C0DE)), SwiftShader driver)': null,
    '': null,
  };
  for (const [renderer, kind] of Object.entries(cases)) assert.equal(graphicsFromRenderer(renderer), kind, renderer);
  assert.equal(rendererName('ANGLE (NVIDIA, NVIDIA GeForce RTX 3080 Direct3D11 vs_5_0 ps_5_0, D3D11)'), 'NVIDIA GeForce RTX 3080');
  assert.equal(rendererName('ANGLE (NVIDIA Corporation, NVIDIA GeForce GTX 1660 SUPER/PCIe/SSE2, OpenGL 4.5.0)'), 'NVIDIA GeForce GTX 1660 SUPER');
  assert.equal(rendererName('ANGLE (AMD, AMD Radeon RX 6800 XT (0x000073BF) Direct3D11 vs_5_0 ps_5_0, D3D11)'), 'AMD Radeon RX 6800 XT');
  assert.equal(rendererName('NVIDIA GeForce GTX 980, or similar'), 'NVIDIA GeForce GTX 980');
  assert.equal(rendererName('AMD Radeon 780M Graphics (radeonsi, phoenix, ACO, DRM 3.64, 6.18.59)'), 'AMD Radeon 780M Graphics');
  assert.equal(rendererName('Mesa Intel(R) UHD Graphics 620 (KBL GT2)'), 'Intel UHD Graphics 620');
  assert.equal(rendererName('ANGLE (Intel, Intel(R) Iris(R) Xe Graphics (0x00009A49) Direct3D11 vs_5_0 ps_5_0, D3D11)'), 'Intel Iris Xe Graphics');
});

test('the download list writes the name in capitals, like the built pages', () => {
  assert.equal(capitals('<h2 title="Oni Blue">Oni Blue DX for ARM PCs</h2>', true),
    '<h2 title="ONI BLUE"><oni-text><oni-name>ONI BLUE</oni-name> DX for ARM PCs</oni-text></h2>');
  assert.equal(capitals('Oni Blue DX'), 'ONI BLUE DX');
});
