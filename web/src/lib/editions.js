// What can be downloaded, in one place for the download page and the Worker.
// An installer in the bucket is images/<image>-<version>-<arch>.iso, where <image> is an
// edition's image, plus a graphics suffix (-nvidia, -nvidia-legacy) for x86_64 PCs and
// -asahi for Apple Silicon Macs, and <arch> is x86_64 or aarch64 (scripts/upload-iso.sh).
// A new edition, graphics or architecture shows up on the page as soon as its first file
// lands; nothing here has to change unless a new kind of computer or graphics comes.

/** The editions (README.md → Editions). `planned` ones have no image yet. */
export const EDITIONS = [
  { id: 'dx', image: 'oni-blue-dx', name: 'Oni Blue DX', icon: 'code', tag: 'DX',
    text: 'The whole desktop, plus developer tools: Podman, toolbox, virt-manager and Homebrew.' },
  { id: 'base', image: 'oni-blue', name: 'Oni Blue', icon: 'desktop', tag: 'No dev tools', planned: true,
    text: 'The same desktop without the developer tools.' },
];

/** The computers people install on. `asahi`: Apple Silicon Macs, through Asahi Linux. */
export const MACHINES = [
  { id: 'pc', arch: 'x86_64', name: 'A PC with Intel or AMD', icon: 'desktop-tower',
    text: 'Most desktops and laptops, including every Windows PC that isn’t ARM.', tech: 'x86_64' },
  { id: 'arm', arch: 'aarch64', name: 'An ARM PC', icon: 'cpu',
    text: 'Snapdragon X laptops and other ARM computers.', tech: 'aarch64' },
  { id: 'mac', arch: 'aarch64', asahi: true, name: 'A Mac with M1 or M2', icon: 'apple-logo',
    text: 'Through Asahi Linux. It installs from inside macOS.', tech: 'Asahi, aarch64' },
  { id: 'bootc', name: 'Already on bootc', icon: 'terminal-window',
    text: 'Bluefin, Aurora, Bazzite and others: switch with one command.', tech: 'any' },
];

/** Graphics, for x86_64 PCs: the standard image, or one with NVIDIA's own driver.
 *  `suffix` goes after the edition's image; `pcs` names the PCs in a heading. */
export const GRAPHICS = [
  { id: 'amd-intel', suffix: '', arch: 'x86_64', icon: 'monitor', name: 'AMD or Intel',
    tag: 'AMD or Intel graphics', pcs: 'PCs with AMD or Intel graphics',
    text: 'Graphics built into the processor, or an AMD Radeon card.', tech: 'Open-source drivers' },
  { id: 'nvidia', suffix: '-nvidia', arch: 'x86_64', icon: 'graphics-card', name: 'NVIDIA GTX 16, RTX 20 or newer',
    tag: 'NVIDIA GTX 16, RTX 20+', pcs: 'PCs with NVIDIA GTX 16, RTX 20 and newer', nvidia: true,
    text: 'Runs NVIDIA’s own driver. Laptops with Intel or AMD plus NVIDIA take this one too.', tech: 'NVIDIA driver, 620 series' },
  { id: 'nvidia-legacy', suffix: '-nvidia-legacy', arch: 'x86_64', icon: 'graphics-card', name: 'NVIDIA GTX 900 or 10 series',
    tag: 'NVIDIA GTX 900 and 10', pcs: 'PCs with NVIDIA GTX 900 and 10 series', nvidia: true,
    text: 'Runs the last NVIDIA driver made for these cards. Titan X, Xp and V too.', tech: 'NVIDIA driver, 580 series' },
];

export const ARCHES = { x86_64: 'Intel or AMD', aarch64: 'ARM' };

/** The graphics choices a computer has: x86_64 PCs and bootc systems (any arch) pick one. */
export const graphicsFor = (machine) => GRAPHICS.filter((g) => !machine.arch || g.arch === machine.arch);

/** The image for an edition on a computer with some graphics: edition, then -nvidia or
 *  -nvidia-legacy (x86_64 and bootc only), then -asahi (Macs). Bucket and registry name. */
export const imageFor = (edition, machine, graphics) =>
  `${edition.image}${graphics && graphicsFor(machine).includes(graphics) ? graphics.suffix : ''}${machine.asahi ? '-asahi' : ''}`;

/** An image's parts: its edition, its graphics (the standard one without a suffix), Mac or not. */
export function imageParts(image) {
  const [, base, suffix = '', asahi] = /^(.*?)(-nvidia(?:-legacy)?)?(-asahi)?$/.exec(image);
  return { edition: EDITIONS.find((e) => e.image === base), graphics: GRAPHICS.find((g) => g.suffix === suffix), asahi: Boolean(asahi) };
}

/** images/<image>-<version>-<arch>.iso → its parts, or null for anything else. */
const FILE = /^images\/(oni-blue(?:-dx)?(?:-nvidia(?:-legacy)?)?(?:-asahi)?)-([0-9][0-9A-Za-z.]*)-(x86_64|aarch64)\.iso$/;
export function parseKey(key) {
  const m = FILE.exec(key);
  return m ? { image: m[1], version: m[2], arch: m[3] } : null;
}

/** A plain name for a group of builds: "Oni Blue DX for PCs with NVIDIA GTX 16, RTX 20 and
 *  newer (x86_64)", "Oni Blue DX for ARM PCs (aarch64)". */
export function groupName(image, arch) {
  const { edition, graphics, asahi } = imageParts(image);
  const who = asahi ? 'Apple Silicon Macs' : arch === 'x86_64' ? graphics.pcs : `${ARCHES[arch]} PCs`;
  return `${edition?.name ?? image} for ${who} (${arch})`;
}

/** What a browser's WebGL renderer says about its graphics: a GRAPHICS id, 'nvidia-other'
 *  for an NVIDIA chip of no series we know, or null when it's generic (Firefox and Safari
 *  can hide it) or not a PC's. Worked out in the browser; nothing is sent anywhere. */
export function graphicsFromRenderer(renderer = '') {
  if (/GTX\s*(9\d\d|10\d\d)(?!\d)|TITAN\s*(X|Xp|V)(?![a-z0-9])/i.test(renderer)) return 'nvidia-legacy';
  if (/\bRTX\b|GTX\s*16\d\d(?!\d)/i.test(renderer)) return 'nvidia';
  if (/NVIDIA|GeForce|Quadro/i.test(renderer)) return 'nvidia-other';
  if (/Radeon|\bAMD\b|\bATI\b|Intel/i.test(renderer)) return 'amd-intel';
  return null;
}

/** The card's name from a renderer string, without ANGLE's wrapper and driver details:
 *  "ANGLE (NVIDIA, NVIDIA GeForce RTX 3080 Direct3D11 vs_5_0 ps_5_0, D3D11)" → "NVIDIA GeForce RTX 3080". */
export function rendererName(renderer) {
  const inner = /^ANGLE \([^,]*, (.*)\)$/.exec(renderer)?.[1] ?? renderer;
  // Only the card's name means something to the visitor: no (R) or (TM) marks, and not the
  // "Mesa" prefix or driver in brackets ("AMD Radeon 780M Graphics (radeonsi, phoenix, ACO, …)")
  return inner.split(/ Direct3D|\/PCIe|, OpenGL|, or similar| \(0x/)[0]
    .replace(/\((R|TM)\)/gi, '').replace(/^Mesa /, '').replace(/\s*\([^()]*\)$/, '').trim().slice(0, 80);
}
