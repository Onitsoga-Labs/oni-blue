// Runs for /download… and /api/… (wrangler.jsonc): fills the download page with what is in
// the bucket, so a new build shows up without a new deploy, and sends the contact form. It
// also answers any address with no file (the 404 page). Everything else is a plain file.
// On its cron (wrangler.jsonc) it deletes old installers.
import { checksum, fileUrl, groupBuilds, listBuilds, renderBuilds } from './builds.js';
import { contact } from './contact.js';
import { prune } from './prune.js';
import { capitals } from '../src/lib/caps.js';

// One bucket listing a minute per Worker instance, not one per visitor (R2 bills each list)
let listed = { at: 0, builds: null };
async function builds(bucket) {
  if (!listed.builds || Date.now() - listed.at > 60_000) listed = { at: Date.now(), builds: await listBuilds(bucket) };
  return listed.builds;
}

// The 404 page for an address with no file, never cached. _headers gives /_astro/ files a
// year's cache, and Cloudflare's own 404 page took it too: a browser that asked for a new
// script while a deploy was still spreading kept the 404 for a year, and that page's
// scripts stayed broken for it (2026-12-09). The page keeps its _headers (CSP and the rest).
export async function notFound(request, env) {
  const page = await env.ASSETS.fetch(new Request(new URL('/404', request.url)));
  const headers = new Headers(page.headers);
  headers.set('cache-control', 'no-store');
  headers.delete('etag');
  return new Response(request.method === 'HEAD' ? null : page.body, { status: 404, headers });
}
const asset = async (request, env) => {
  const res = await env.ASSETS.fetch(request);
  return res.status === 404 ? notFound(request, env) : res;
};

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === '/api/contact') return contact(request, env);
    if (url.pathname.startsWith('/api/')) return new Response('Not found', { status: 404 });

    // A link that always points at the newest installer: Oni Blue DX for x86_64 unless
    // ?image= and ?arch= ask for another (oni-blue-dx-nvidia, oni-blue-dx-nvidia-legacy,
    // oni-blue, oni-blue-dx-asahi, aarch64…). Any image parseKey() reads works; with none
    // in the bucket yet, it goes to the download page, which says so.
    if (url.pathname === '/download/latest') {
      const image = url.searchParams.get('image') ?? 'oni-blue-dx';
      const arch = url.searchParams.get('arch') ?? 'x86_64';
      const [latest] = (await builds(env.FILES)).filter((b) => b.image === image && b.arch === arch);
      const to = latest ? fileUrl(env.FILES_URL, latest.key) : new URL('/download/', url).href;
      return new Response(null, { status: 302, headers: { location: to, 'cache-control': 'no-store' } });
    }

    if (url.pathname !== '/download/') return asset(request, env);

    // Ask for the page without the visitor's cache headers: a 304 would have no body to fill
    const page = await env.ASSETS.fetch(new Request(url, { method: request.method }));
    if (!page.ok) return page;
    let block;
    try {
      const all = await builds(env.FILES);
      const newest = groupBuilds(all).map((g) => g.builds[0]);
      const sums = await Promise.all(newest.map((b) => checksum(env.FILES, b)));   // at once, not one by one
      const shas = Object.fromEntries(newest.map((b, i) => [b.key, sums[i]]));
      block = capitals(renderBuilds(all, shas, env.FILES_URL), true);
    } catch (error) {
      console.error('download list failed', error);
      return page; // the page's own fallback text
    }
    const filled = new HTMLRewriter()
      .on('#builds', { element: (el) => void el.setInnerContent(block, { html: true }) })
      .transform(page);
    const headers = new Headers(filled.headers);
    headers.delete('etag');
    headers.set('cache-control', 'public, max-age=300');
    return new Response(filled.body, { status: filled.status, headers });
  },

  // Old installers out of the bucket (prune.js). No web request reaches this.
  async scheduled(controller, env, ctx) {
    ctx.waitUntil(prune(env.FILES, Number(env.KEEP_BUILDS) || 1));
  },
};
