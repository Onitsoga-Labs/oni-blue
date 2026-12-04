// Runs only for /download… (wrangler.jsonc): fills the download page with what is in the
// bucket, so a new build shows up without a new deploy. Everything else is a plain file.
import { checksum, fileUrl, listBuilds, renderBuilds } from './builds.js';

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    // A link that always points at the newest installer
    if (url.pathname === '/download/latest') {
      const [latest] = await listBuilds(env.FILES);
      const to = latest ? fileUrl(env.FILES_URL, latest.key) : new URL('/download/', url).href;
      return new Response(null, { status: 302, headers: { location: to, 'cache-control': 'no-store' } });
    }

    if (url.pathname !== '/download/') return env.ASSETS.fetch(request);

    // Ask for the page without the visitor's cache headers: a 304 would have no body to fill
    const page = await env.ASSETS.fetch(new Request(url, { method: request.method }));
    if (!page.ok) return page;
    let block;
    try {
      const builds = await listBuilds(env.FILES);
      const sha = builds.length ? await checksum(env.FILES, builds[0]) : null;
      block = renderBuilds(builds, sha, env.FILES_URL);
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
};
