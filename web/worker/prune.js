// Old installers leave the download bucket by themselves. A cron trigger (wrangler.jsonc)
// runs this a few times a day, on Cloudflare: nothing on GitHub has to run or hold a key
// for it. For each image and architecture it keeps the newest KEEP_BUILDS builds and
// deletes the older ones, each ISO with its .sha256. The newest build always stays, so
// failed builds can't empty the download page (an R2 expiry rule would). Only names
// parseKey() reads are touched: nothing else in images/, nothing outside it. docs/WEBSITE.md
import { parseKey } from '../src/lib/editions.js';

const PREFIX = 'images/';
// A .sha256 goes up before its ISO (scripts/upload-iso.sh). One whose ISO never came is an
// upload that failed; after this long it goes too.
const ORPHAN_MS = 2 * 86_400_000;

/** Compare two versions, 45.20261209.108 style, part by part as numbers: newest first. */
const newer = (a, b) => {
  const x = a.split('.'), y = b.split('.');
  for (let i = 0; i < Math.max(x.length, y.length); i++) {
    const d = (Number(y[i]) || 0) - (Number(x[i]) || 0);
    if (d) return d;
  }
  return 0;
};

/** The keys to delete, from every object under images/ ({key, uploaded}). */
export function plan(objects, keep, now = Date.now()) {
  const n = keep >= 1 ? Math.floor(keep) : 1;   // never fewer than the newest (NaN included)
  const groups = new Map();
  const keys = new Set(objects.map((o) => o.key));
  for (const o of objects) {
    const p = parseKey(o.key);
    if (!p) continue;
    const id = `${p.image}/${p.arch}`;
    if (!groups.has(id)) groups.set(id, []);
    groups.get(id).push({ key: o.key, version: p.version });
  }
  const drop = [];
  for (const builds of groups.values()) {
    builds.sort((a, b) => newer(a.version, b.version));
    for (const b of builds.slice(n)) {
      drop.push(b.key);
      if (keys.has(`${b.key}.sha256`)) drop.push(`${b.key}.sha256`);
    }
  }
  for (const o of objects) {
    const iso = o.key.endsWith('.sha256') ? o.key.slice(0, -'.sha256'.length) : null;
    if (iso && parseKey(iso) && !keys.has(iso) && now - o.uploaded.getTime() > ORPHAN_MS) drop.push(o.key);
  }
  return drop;
}

/** List images/, delete what plan() says, and log one line about it. */
export async function prune(bucket, keep) {
  const objects = [];
  let cursor;
  do {
    const page = await bucket.list({ prefix: PREFIX, cursor });
    objects.push(...page.objects.map(({ key, uploaded }) => ({ key, uploaded })));
    cursor = page.truncated ? page.cursor : undefined;
  } while (cursor);
  const drop = plan(objects, keep);
  for (let i = 0; i < drop.length; i += 1000) await bucket.delete(drop.slice(i, i + 1000));
  console.log(JSON.stringify({ prune: { listed: objects.length, deleted: drop } }));
  return drop;
}
