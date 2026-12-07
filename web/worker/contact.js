// The contact form (/contact/), as Dice Linked and Love Allergy do it: POST /api/contact checks
// Cloudflare Turnstile, then sends one email through Cloudflare Email Sending (the EMAIL
// binding). Nothing is stored. GET /api/contact tells the page whether the form is on and
// which Turnstile site key to use.
//
// Setup, once (docs/WEBSITE.md -> Contact form):
//   - wrangler secret put TURNSTILE_SECRET: the secret of the shared Onitsoga Labs widget that
//     TURNSTILE_SITE_KEY (wrangler.jsonc) belongs to, with oniblue.onitsoga.com on its hostnames.
//   - wrangler secret put CONTACT_TO: the inbox. A secret, so the address stays out of this
//     public repository.
// Until both are set, the page says the form is off and points to GitHub.
// Under wrangler dev (localhost) Turnstile's always-pass test keys stand in, and wrangler writes
// the email to .wrangler/tmp instead of sending it.
import { MESSAGE_MAX, MESSAGE_MIN, TOPICS } from '../src/lib/contact.js';

const HOSTS = new Set(['oniblue.onitsoga.com']);
const TEST_SITE_KEY = '1x00000000000000000000AA';
const EMAIL = /^[^\s@<>"',;]+@[^\s@<>"',;]+\.[^\s@<>"',;]+$/;

// workers_dev and preview URLs are off (wrangler.jsonc), so only wrangler dev answers on localhost
const isLocal = (url) => url.hostname === 'localhost' || url.hostname === '127.0.0.1';
const siteKey = (env, local) => (local ? TEST_SITE_KEY : env.TURNSTILE_SITE_KEY || '');
const isOn = (env, local) => local || !!(env.TURNSTILE_SITE_KEY && env.TURNSTILE_SECRET && env.EMAIL && env.CONTACT_FROM && env.CONTACT_TO);
const json = (body, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json', 'cache-control': 'no-store' } });

/** The checked form, or null. Fields: topic, message, email (may be ''), token. */
export function readForm(body) {
  if (!body || typeof body !== 'object') return null;
  const text = (k, max) => (typeof body[k] === 'string' ? body[k].trim().slice(0, max + 1) : '');
  const topic = TOPICS.find((t) => t.id === body.topic);
  const message = text('message', MESSAGE_MAX);
  const email = text('email', 254);
  const token = text('token', 4096);
  if (!topic || message.length < MESSAGE_MIN || message.length > MESSAGE_MAX) return null;
  if (email && (email.length > 254 || !EMAIL.test(email))) return null;
  if (!token || token.length > 4096) return null;
  return { topic, message, email, token };
}

/** The email: one plain-text message to the inbox, Reply-To the sender when they gave an address. */
export function composeMail(form, from, to) {
  const firstLine = form.message.split('\n')[0].replace(/\s+/g, ' ').trim();
  const subject = `ONI BLUE website · ${form.topic.label}: ${firstLine.length > 60 ? `${firstLine.slice(0, 59)}…` : firstLine}`;
  const text = `${form.message}\n\n--\nTopic: ${form.topic.label}\nReply to: ${form.email || 'no address given'}\nSent from the contact form on oniblue.onitsoga.com\n`;
  return { from: { name: 'ONI BLUE website', email: from }, to, subject, text, ...(form.email ? { replyTo: form.email } : {}) };
}

async function turnstileOk(env, token, ip, local) {
  if (local) return true; // the test site key always passes, and local workerd often can't reach siteverify
  const body = new FormData();
  body.append('secret', env.TURNSTILE_SECRET);
  body.append('response', token);
  if (ip) body.append('remoteip', ip);
  try {
    const res = await fetch('https://challenges.cloudflare.com/turnstile/v0/siteverify', { method: 'POST', body });
    const data = await res.json();
    // The token must come from this site's own page, for this form
    const ok = !!data.success && HOSTS.has(data.hostname) && (!data.action || data.action === 'contact');
    if (!ok) console.warn('contact: Turnstile said no', (data['error-codes'] || []).join(',') || '-', data.hostname || '-');
    return ok;
  } catch (error) {
    console.warn('contact: siteverify failed', String(error));
    return false;
  }
}

export async function contact(request, env) {
  const url = new URL(request.url);
  const local = isLocal(url);
  if (request.method === 'GET') return json({ on: isOn(env, local), siteKey: isOn(env, local) ? siteKey(env, local) : '' });
  if (request.method !== 'POST') return new Response(null, { status: 405, headers: { allow: 'GET, POST' } });

  // Only this site's own page may post here
  if (request.headers.get('origin') !== url.origin) return json({ error: 'origin' }, 403);
  if (!isOn(env, local)) return json({ error: 'off' }, 503);

  const raw = await request.text();
  if (raw.length > 20_000) return json({ error: 'invalid' }, 413);
  let body;
  try { body = JSON.parse(raw); } catch { return json({ error: 'invalid' }, 400); }
  // The hidden field only bots fill in: say it went, send nothing
  if (typeof body?.website === 'string' && body.website !== '') return json({ ok: true });
  const form = readForm(body);
  if (!form) return json({ error: 'invalid' }, 400);

  const ip = request.headers.get('cf-connecting-ip') || '';
  if (env.CONTACT_LIMIT) {
    const { success } = await env.CONTACT_LIMIT.limit({ key: ip || 'unknown' });
    if (!success) return json({ error: 'rate_limited' }, 429);
  }
  if (!(await turnstileOk(env, form.token, ip, local))) return json({ error: 'turnstile' }, 400);

  try {
    await env.EMAIL.send(composeMail(form, env.CONTACT_FROM || 'no-reply@onitsoga.com', env.CONTACT_TO || 'contact@localhost'));
  } catch (error) {
    // The binding's code (E_SENDER_NOT_VERIFIED and the like) says what to fix; the message itself is never logged
    console.error(JSON.stringify({ event: 'contact_send_failed', code: error?.code ?? null, error: String(error?.message ?? error).slice(0, 200) }));
    return json({ error: 'send_failed' }, 502);
  }
  return json({ ok: true });
}
