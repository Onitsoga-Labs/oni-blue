// The installer builds in the download bucket, and the HTML that lists them.

const PREFIX = 'images/';
const NAME = /^images\/oni-blue-dx-([0-9][0-9A-Za-z.]*)-x86_64\.iso$/;

/** Every ISO in the bucket, newest first. */
export async function listBuilds(bucket) {
  const builds = [];
  let cursor;
  do {
    const page = await bucket.list({ prefix: PREFIX, cursor });
    for (const o of page.objects) {
      const m = NAME.exec(o.key);
      if (m) builds.push({ key: o.key, version: m[1], size: o.size, uploaded: o.uploaded });
    }
    cursor = page.truncated ? page.cursor : undefined;
  } while (cursor);
  return builds.sort((a, b) => b.uploaded - a.uploaded);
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

/** The block that replaces #builds on the download page. */
export function renderBuilds(builds, sha, base) {
  if (!builds.length) {
    return `<div class="latest"><h2>No installer in the list right now</h2>
<p>New builds appear here after each night's tests. Until then, switch from another bootc system with the command below.</p></div>`;
  }
  const [latest] = builds;
  const url = (b) => escape(fileUrl(base, b.key));
  const rows = builds.map((b) => `<tr><td>${time(b.uploaded)}</td><td><code>${escape(b.version)}</code></td>
<td class="num">${gigabytes(b.size)}</td><td><a href="${url(b)}">ISO</a></td><td><a href="${url(b)}.sha256">SHA-256</a></td></tr>`).join('\n');
  const check = sha ? `<p class="sha">SHA-256 <code>${sha}</code></p>` : '';
  return `<div class="latest">
<h2>Newest build</h2>
<p>Version <code>${escape(latest.version)}</code>, built ${time(latest.uploaded)}.</p>
<p><a class="button" href="${url(latest)}">Download the ISO · ${gigabytes(latest.size)}</a></p>
${check}
</div>
<h2 id="all-builds">Every build from the last 7 days</h2>
<p>Several builds on one day are all kept. If something is wrong with the newest, take an older one.</p>
<div class="table"><table>
<thead><tr><th scope="col">Built</th><th scope="col">Version</th><th scope="col" class="num">Size</th><th scope="col">Image</th><th scope="col">Checksum</th></tr></thead>
<tbody>
${rows}
</tbody></table></div>`;
}
