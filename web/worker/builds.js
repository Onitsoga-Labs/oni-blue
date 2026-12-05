// The installer builds in the download bucket, and the HTML that lists them.
import { groupName, parseKey } from '../src/lib/editions.js';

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

/** Builds grouped by edition image and architecture, each group newest first. */
export function groupBuilds(builds) {
  const groups = new Map();
  for (const b of builds) {
    const id = `${b.image}/${b.arch}`;
    if (!groups.has(id)) groups.set(id, { image: b.image, arch: b.arch, builds: [] });
    groups.get(id).builds.push(b);
  }
  return [...groups.values()];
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

// Icons from the page's own sprite (download.astro), so the Worker sends no SVG of its own
const icon = (name) => `<svg class="icon" aria-hidden="true"><use href="#i-${name}"/></svg>`;

/** The block that replaces #builds on the download page: one section per edition and
 *  architecture, each with its newest build and every build of the last 7 days. */
export function renderBuilds(builds, shas, base) {
  if (!builds.length) {
    return `<div class="latest"><h2>No installer in the list right now</h2>
<p>New builds appear here after each night's tests. Until then, switch from another bootc system with the command below.</p></div>`;
  }
  const url = (b) => escape(fileUrl(base, b.key));
  return groupBuilds(builds).map(({ image, arch, builds: list }) => {
    const [latest] = list;
    const id = `${image}-${arch}`;
    const sha = shas[latest.key];
    const rows = list.map((b) => `<tr><td>${time(b.uploaded)}</td><td><code>${escape(b.version)}</code></td>
<td class="num">${gigabytes(b.size)}</td><td><a href="${url(b)}">ISO</a></td><td><a href="${url(b)}.sha256">SHA-256</a></td></tr>`).join('\n');
    return `<section class="build-set" data-image="${escape(image)}" data-arch="${escape(arch)}" aria-labelledby="${escape(id)}">
<div class="latest">
<p class="tags"><span class="tag">${icon(arch === 'x86_64' ? 'desktop-tower' : 'cpu')}${escape(arch)}</span><span class="tag">${icon(image.includes('-dx') ? 'code' : 'desktop')}${image.includes('-dx') ? 'DX' : 'No dev tools'}</span></p>
<h2 id="${escape(id)}">${escape(groupName(image, arch))}</h2>
<p>Newest: version <code>${escape(latest.version)}</code>, built ${time(latest.uploaded)}.</p>
<p><a class="button" href="${url(latest)}">${icon('download-simple')}Download the ISO · ${gigabytes(latest.size)}</a></p>
${sha ? `<p class="sha">SHA-256 <code>${sha}</code></p>` : ''}
</div>
<details class="all-builds">
<summary>${icon('clock-counter-clockwise')}Every build from the last 7 days (${list.length})</summary>
<p>Several builds on one day are all kept. If something is wrong with the newest, take an older one.</p>
<div class="table"><table>
<thead><tr><th scope="col">Built</th><th scope="col">Version</th><th scope="col" class="num">Size</th><th scope="col">Image</th><th scope="col">Checksum</th></tr></thead>
<tbody>
${rows}
</tbody></table></div>
</details>
</section>`;
  }).join('\n');
}
