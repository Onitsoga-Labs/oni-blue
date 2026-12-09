// The installer builds in the download bucket, and the HTML that lists them.
import { EDITIONS, GRAPHICS, groupName, imageParts, parseKey } from '../src/lib/editions.js';

const PREFIX = 'images/';

/** Every installer in the bucket, newest first, with its edition image and architecture. */
export async function listBuilds(bucket) {
  const builds = [];
  let cursor;
  do {
    const page = await bucket.list({ prefix: PREFIX, cursor });
    for (const o of page.objects) {
      const parts = parseKey(o.key);
      if (parts) builds.push({ key: o.key, ...parts, size: o.size, uploaded: o.uploaded });
    }
    cursor = page.truncated ? page.cursor : undefined;
  } while (cursor);
  return builds.sort((a, b) => b.uploaded - a.uploaded);
}

// Groups in the order the picker offers them, so the page reads well without JavaScript too:
// edition, then x86_64 by graphics, then ARM, then Macs
const rank = ({ image, arch }) => {
  const { edition, graphics, asahi } = imageParts(image);
  return EDITIONS.indexOf(edition) * 100 + (asahi ? 50 : arch === 'aarch64' ? 40 : 0) + GRAPHICS.indexOf(graphics);
};

/** Builds grouped by edition image and architecture, each group newest first. */
export function groupBuilds(builds) {
  const groups = new Map();
  for (const b of builds) {
    const id = `${b.image}/${b.arch}`;
    if (!groups.has(id)) groups.set(id, { image: b.image, arch: b.arch, builds: [] });
    groups.get(id).builds.push(b);
  }
  return [...groups.values()].sort((a, b) => rank(a) - rank(b));
}

/** The SHA-256 from a build's .sha256 file, or null. */
export async function checksum(bucket, build) {
  const file = await bucket.get(`${build.key}.sha256`);
  const m = file && /^[0-9a-f]{64}/.exec(await file.text());
  return m ? m[0] : null;
}

const escape = (s) => String(s).replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
export const gigabytes = (bytes) => `${(bytes / 1e9).toFixed(1)} GB`;
const when = new Intl.DateTimeFormat('en-GB', { dateStyle: 'medium', timeStyle: 'short', timeZone: 'UTC' });
const time = (date) => `<time datetime="${date.toISOString()}">${when.format(date)} UTC</time>`;
export const fileUrl = (base, key) => `${base}/${key.split('/').map(encodeURIComponent).join('/')}`;

// Icons from the page's own sprite (download.astro → SPRITE), so the Worker sends no SVG of its own
export const SPRITE = ['download-simple', 'clock-counter-clockwise', 'desktop-tower', 'cpu', 'apple-logo', 'code', 'desktop',
  'monitor', 'graphics-card', 'flask', 'lock-key', 'caret-right', 'copy', 'file-text'];
const icon = (name) => `<svg class="icon" aria-hidden="true"><use href="#i-${name}"/></svg>`;
const tag = (name, text) => `<span class="tag">${icon(name)}${escape(text)}</span>`;

// NVIDIA installs with Secure Boot on: the one screen after the first restart
const MOK = ['Enroll MOK', 'Continue', 'Yes', 'Type <code>universalblue</code>', 'Reboot'];
const secureBoot = `<div class="secure-boot">
<h3>${icon('lock-key')}Secure Boot: one extra step after you install</h3>
<p>After the first restart a blue screen appears. It waits for you. Choose:</p>
<ol class="path">${MOK.map((s, i) => `<li>${i ? icon('caret-right') : ''}<b>${s}</b></li>`).join('')}</ol>
<p>You do this once. With AMD or Intel graphics you never see this screen.</p>
</div>`;

/** The block that replaces #builds on the download page: one section per edition, graphics
 *  and architecture, each with its newest build, and a table of every build when the bucket
 *  keeps more than one (KEEP_BUILDS, prune.js). */
export function renderBuilds(builds, shas, base) {
  if (!builds.length) {
    return `<div class="latest"><h2>No installer in the list right now</h2>
<p>New builds appear here after each night’s tests. Until then, switch from another bootc system with the command below.</p></div>`;
  }
  const url = (b) => escape(fileUrl(base, b.key));
  return groupBuilds(builds).map(({ image, arch, builds: list }) => {
    const [latest] = list;
    const id = `${image}-${arch}`;
    const sha = shas[latest.key];
    const { edition, graphics, asahi } = imageParts(image);
    const nvidia = arch === 'x86_64' && graphics.nvidia;
    const tags = [
      tag(asahi ? 'apple-logo' : arch === 'x86_64' ? 'desktop-tower' : 'cpu', arch),
      arch === 'x86_64' ? tag(graphics.icon, graphics.tag) : '',
      edition ? tag(edition.icon, edition.tag) : '',
      nvidia ? tag('flask', 'Not tested on real NVIDIA cards yet') : '',
    ].join('');
    const rows = list.map((b) => `<tr><td>${time(b.uploaded)}</td><td><code>${escape(b.version)}</code></td>
<td class="num">${gigabytes(b.size)}</td><td><a href="${url(b)}">ISO</a></td><td><a href="${url(b)}.sha256">SHA-256</a></td></tr>`).join('\n');
    return `<section class="build-set" data-image="${escape(image)}" data-arch="${escape(arch)}" aria-labelledby="${escape(id)}">
<div class="latest">
<p class="tags">${tags}</p>
<h2 id="${escape(id)}">${escape(groupName(image, arch))}</h2>
${arch === 'aarch64' && !asahi ? '<p>This installer is for ARM computers that boot with UEFI, such as ARM workstations. On Snapdragon X laptops, whether it works depends on the model.</p>' : ''}
<div class="get">
<a class="button big" href="${url(latest)}">${icon('download-simple')}Download the ISO · ${gigabytes(latest.size)}</a>
<p class="risk">${icon('flask')}<span>Very experimental: try it on a spare PC or in a virtual machine. Installing erases the whole disk. <a href="#experimental">What that means</a></span></p>
</div>
<p class="meta">Version <code>${escape(latest.version)}</code>, built ${time(latest.uploaded)}</p>
${sha ? `<p class="sha"><span>SHA-256</span><code>${sha}</code><button type="button" data-copy="${sha}">${icon('copy')}<span>Copy</span></button><a href="${url(latest)}.sha256">${icon('file-text')}SHA-256 file</a></p>` : ''}
${nvidia ? secureBoot : ''}
</div>
${list.length > 1 ? `<details class="all-builds">
<summary>${icon('clock-counter-clockwise')}Every build here (${list.length})</summary>
<p>If something is wrong with the newest, take an older one.</p>
<div class="table"><table>
<thead><tr><th scope="col">Built</th><th scope="col">Version</th><th scope="col" class="num">Size</th><th scope="col">Image</th><th scope="col">Checksum</th></tr></thead>
<tbody>
${rows}
</tbody></table></div>
</details>` : ''}
</section>`;
  }).join('\n');
}
