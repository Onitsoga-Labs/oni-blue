import assert from 'node:assert/strict';
import test from 'node:test';
import { composeMail, contact, readForm } from '../worker/contact.js';

const SITE = 'https://oniblue.onitsoga.com';
const LOCAL = 'http://localhost:8787';
const good = { topic: 'problem', message: 'The installer stops at 40%.\nSecond line.', email: 'pat@example.com', token: 'tok', website: '' };

// A production env with everything set; `sent` collects what EMAIL.send got
function prod(over = {}) {
  const sent = [];
  const env = {
    TURNSTILE_SITE_KEY: '0xSITEKEY', TURNSTILE_SECRET: 'secret', CONTACT_FROM: 'no-reply@onitsoga.com', CONTACT_TO: 'inbox@example.com',
    EMAIL: { send: async (m) => { sent.push(m); } },
    CONTACT_LIMIT: { limit: async () => ({ success: true }) },
    ...over,
  };
  return { env, sent };
}
const post = (base, body, origin = base) =>
  new Request(`${base}/api/contact`, { method: 'POST', headers: { origin, 'content-type': 'application/json', 'cf-connecting-ip': '192.0.2.1' }, body: typeof body === 'string' ? body : JSON.stringify(body) });
const answer = async (res) => ({ status: res.status, body: await res.json() });

// siteverify, faked for the production paths
function fakeSiteverify(reply) {
  const real = globalThis.fetch;
  globalThis.fetch = async (url) => {
    assert.equal(String(url), 'https://challenges.cloudflare.com/turnstile/v0/siteverify');
    return new Response(JSON.stringify(reply));
  };
  return () => { globalThis.fetch = real; };
}

test('reads only a complete, sensible form', () => {
  assert.equal(readForm(good).topic.label, 'Problem');
  assert.equal(readForm({ ...good, email: '' }).email, '');
  assert.equal(readForm({ ...good, topic: 'spam' }), null);
  assert.equal(readForm({ ...good, message: 'hi' }), null);
  assert.equal(readForm({ ...good, message: 'x'.repeat(4001) }), null);
  assert.equal(readForm({ ...good, email: 'not an email' }), null);
  assert.equal(readForm({ ...good, email: 'a@b.c\r\nBcc: x@y.z' }), null);
  assert.equal(readForm({ ...good, token: '' }), null);
  assert.equal(readForm(null), null);
});

test('the email: topic and first line in the subject, Reply-To only with an address', () => {
  const mail = composeMail(readForm(good), 'no-reply@onitsoga.com', 'inbox@example.com');
  assert.equal(mail.subject, 'ONI BLUE website · Problem: The installer stops at 40%.');
  assert.equal(mail.replyTo, 'pat@example.com');
  assert.deepEqual(mail.from, { name: 'ONI BLUE website', email: 'no-reply@onitsoga.com' });
  assert.match(mail.text, /^The installer stops at 40%\.\nSecond line\.\n\n--\nTopic: Problem\nReply to: pat@example\.com/);
  const quiet = composeMail(readForm({ ...good, email: '', message: 'y'.repeat(80) }), 'f@x.y', 't@x.y');
  assert.equal('replyTo' in quiet, false);
  assert.equal(quiet.subject, `ONI BLUE website · Problem: ${'y'.repeat(59)}…`);
});

test('GET says whether the form is on, with the site key only when it is', async () => {
  assert.deepEqual((await answer(await contact(new Request(`${SITE}/api/contact`), prod().env))).body, { on: true, siteKey: '0xSITEKEY' });
  assert.deepEqual((await answer(await contact(new Request(`${SITE}/api/contact`), prod({ TURNSTILE_SECRET: undefined }).env))).body, { on: false, siteKey: '' });
  assert.deepEqual((await answer(await contact(new Request(`${SITE}/api/contact`), prod({ CONTACT_TO: '' }).env))).body, { on: false, siteKey: '' });
  // wrangler dev: Turnstile's always-pass test key
  assert.deepEqual((await answer(await contact(new Request(`${LOCAL}/api/contact`), {}))).body, { on: true, siteKey: '1x00000000000000000000AA' });
});

test('turns away other sites, a switched-off form and bad input', async () => {
  const { env, sent } = prod();
  assert.deepEqual(await answer(await contact(post(SITE, good, 'https://evil.example'), env)), { status: 403, body: { error: 'origin' } });
  assert.deepEqual(await answer(await contact(post(SITE, good, null), env)), { status: 403, body: { error: 'origin' } });
  assert.deepEqual(await answer(await contact(post(SITE, good), prod({ TURNSTILE_SECRET: '' }).env)), { status: 503, body: { error: 'off' } });
  assert.deepEqual(await answer(await contact(post(SITE, '{nope'), env)), { status: 400, body: { error: 'invalid' } });
  assert.deepEqual(await answer(await contact(post(SITE, { ...good, topic: 'x' }), env)), { status: 400, body: { error: 'invalid' } });
  assert.equal((await contact(post(SITE, { ...good, message: 'z'.repeat(30_000) }), env)).status, 413);
  assert.equal((await contact(new Request(`${SITE}/api/contact`, { method: 'PUT' }), env)).status, 405);
  assert.equal(sent.length, 0);
});

test('a filled-in hidden field looks sent and sends nothing', async () => {
  const { env, sent } = prod();
  assert.deepEqual(await answer(await contact(post(SITE, { ...good, website: 'http://spam.example' }), env)), { status: 200, body: { ok: true } });
  assert.equal(sent.length, 0);
});

test('rate limited per visitor', async () => {
  const keys = [];
  const { env, sent } = prod({ CONTACT_LIMIT: { limit: async ({ key }) => { keys.push(key); return { success: false }; } } });
  assert.deepEqual(await answer(await contact(post(SITE, good), env)), { status: 429, body: { error: 'rate_limited' } });
  assert.deepEqual(keys, ['192.0.2.1']);
  assert.equal(sent.length, 0);
});

test('sends only when Turnstile passed on this site, for this form', async () => {
  for (const [reply, ok] of [
    [{ success: true, hostname: 'oniblue.onitsoga.com', action: 'contact' }, true],
    [{ success: false, 'error-codes': ['invalid-input-response'] }, false],
    [{ success: true, hostname: 'evil.example', action: 'contact' }, false],
    [{ success: true, hostname: 'oniblue.onitsoga.com', action: 'login' }, false],
  ]) {
    const restore = fakeSiteverify(reply);
    try {
      const { env, sent } = prod();
      const res = await answer(await contact(post(SITE, good), env));
      assert.deepEqual(res, ok ? { status: 200, body: { ok: true } } : { status: 400, body: { error: 'turnstile' } }, JSON.stringify(reply));
      assert.equal(sent.length, ok ? 1 : 0);
      if (ok) assert.equal(sent[0].to, 'inbox@example.com');
    } finally { restore(); }
  }
});

test('a failed send says so', async () => {
  const restore = fakeSiteverify({ success: true, hostname: 'oniblue.onitsoga.com', action: 'contact' });
  try {
    const { env } = prod({ EMAIL: { send: async () => { throw Object.assign(new Error('nope'), { code: 'E_SENDER_NOT_VERIFIED' }); } } });
    const real = console.error;
    console.error = () => {};
    try { assert.deepEqual(await answer(await contact(post(SITE, good), env)), { status: 502, body: { error: 'send_failed' } }); }
    finally { console.error = real; }
  } finally { restore(); }
});
