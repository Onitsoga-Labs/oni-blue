// What can be downloaded, in one place for the download page and the Worker.
// An installer in the bucket is images/<image>-<version>-<arch>.iso, where <image> is an
// edition's image (plus -asahi for Apple Silicon Macs) and <arch> is x86_64 or aarch64
// (scripts/upload-iso.sh). A new edition or architecture shows up on the page as soon as
// its first file lands; nothing here has to change unless a new kind of computer comes.

/** The editions (README.md → Editions). `planned` ones have no image yet. */
export const EDITIONS = [
  { id: 'dx', image: 'oni-blue-dx', name: 'Oni Blue DX', icon: 'code',
    text: 'The whole desktop, plus developer tools: Podman, toolbox, virt-manager and Homebrew.' },
  { id: 'base', image: 'oni-blue', name: 'Oni Blue', icon: 'desktop', planned: true,
    text: 'The same desktop without the developer tools.' },
];

/** The computers people install on. `asahi`: Apple Silicon Macs, through Asahi Linux. */
export const MACHINES = [
  { id: 'pc', arch: 'x86_64', name: 'A PC with Intel or AMD', icon: 'desktop-tower',
    text: 'Most desktops and laptops, including every Windows PC that isn’t ARM.', tech: 'x86_64' },
  { id: 'arm', arch: 'aarch64', name: 'An ARM PC', icon: 'cpu',
    text: 'Snapdragon X laptops and other ARM computers.', tech: 'aarch64' },
  { id: 'mac', arch: 'aarch64', asahi: true, name: 'A Mac with Apple M1 or M2', icon: 'apple-logo',
    text: 'Through Asahi Linux. It installs from inside macOS.', tech: 'Asahi, aarch64' },
  { id: 'bootc', name: 'Already on a bootc system', icon: 'terminal-window',
    text: 'Bluefin, Aurora, Bazzite and others: switch with one command.', tech: 'any' },
];

export const ARCHES = { x86_64: 'Intel or AMD', aarch64: 'ARM' };

/** The bucket file name for an edition on a computer. */
export const imageFor = (edition, machine) => `${edition.image}${machine.asahi ? '-asahi' : ''}`;

/** images/<image>-<version>-<arch>.iso → its parts, or null for anything else. */
const FILE = /^images\/(oni-blue(?:-dx)?(?:-asahi)?)-([0-9][0-9A-Za-z.]*)-(x86_64|aarch64)\.iso$/;
export function parseKey(key) {
  const m = FILE.exec(key);
  return m ? { image: m[1], version: m[2], arch: m[3] } : null;
}

/** A plain name for a group of builds: "Oni Blue DX for Intel or AMD PCs (x86_64)". */
export function groupName(image, arch) {
  const asahi = image.endsWith('-asahi');
  const edition = EDITIONS.find((e) => e.image === image.replace(/-asahi$/, ''));
  const who = asahi ? 'Apple Silicon Macs' : `${ARCHES[arch]} PCs`;
  return `${edition?.name ?? image} for ${who} (${arch})`;
}
