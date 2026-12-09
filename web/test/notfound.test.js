// A miss gets the 404 page with status 404 and no cache, whatever _headers says for the path
import { test } from 'node:test';
import assert from 'node:assert/strict';
import worker from '../worker/index.js';

const env = {
  ASSETS: {
    async fetch(request) {
      const { pathname } = new URL(request.url);
      const year = { 'cache-control': 'public, max-age=31536000, immutable', 'content-type': 'text/html' };
      if (pathname === '/404') return new Response('<h1>Not here</h1>', { headers: { 'cache-control': 'public, max-age=0, must-revalidate', 'content-type': 'text/html', 'content-security-policy': "default-src 'self'" } });
      if (pathname === '/_astro/there.js') return new Response('ok', { headers: { ...year, 'content-type': 'text/javascript' } });
      return new Response('', { status: 404, headers: year });
    },
  },
};
const get = (path, method = 'GET') => worker.fetch(new Request(`https://oniblue.onitsoga.com${path}`, { method }), env);

test('a missing script: the 404 page, not cached', async () => {
  const res = await get('/_astro/Base.NOPE1234.js');
  assert.equal(res.status, 404);
  assert.equal(res.headers.get('cache-control'), 'no-store');
  assert.equal(res.headers.get('content-security-policy'), "default-src 'self'");
  assert.equal(await res.text(), '<h1>Not here</h1>');
});

test('a missing page under /download/ gets it too', async () => {
  const res = await get('/download/nothing');
  assert.equal(res.status, 404);
  assert.equal(res.headers.get('cache-control'), 'no-store');
});

test('HEAD: no body', async () => {
  const res = await get('/nope', 'HEAD');
  assert.equal(res.status, 404);
  assert.equal(await res.text(), '');
});

test('a file that is there keeps its own headers', async () => {
  const res = await get('/_astro/there.js');
  assert.equal(res.status, 200);
  assert.match(res.headers.get('cache-control'), /immutable/);
});
