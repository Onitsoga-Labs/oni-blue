// Counting visits with Pirsch (pirsch.io): no cookies, no IP addresses kept. The browser side
// is src/scripts/count.js; the privacy page (src/pages/privacy.astro) lists EVENTS as they are
// here, so what it tells visitors and what the site sends can't drift apart
// (test/count.test.js checks both ways).
import { parseKey } from './editions.js';

/** Pirsch's script and this site's identification code (Pirsch → Settings → Integration).
 *  The code is public: it's in every page. Empty, nothing loads and nothing is counted. */
export const PIRSCH = {
  script: 'https://api.pirsch.io/pa.js',
  code: '0sGK59L26kW9kFsbxCwr8qXolafHfBcu',
};

/** Pirsch's own opt-out: with this key in localStorage its script sends nothing, and
 *  src/scripts/count.js doesn't even load it. The site has no switch for it (owner,
 *  2026-12-11); the team sets it by hand to leave its own visits out (docs/WEBSITE.md). */
export const OPT_OUT_KEY = 'disable_pirsch';

/** Every event the site sends, with what it carries besides the page it happened on. */
export const EVENTS = [
  { name: 'Download ISO', when: 'You click a link to an installer.',
    sends: 'The installer’s image (such as oni-blue-dx-nvidia), its chip type (x86_64 or aarch64), its version, and which link you used: the big button, the list of builds, or the “newest” link.' },
  { name: 'Download Checksum', when: 'You click an installer’s SHA-256 file.',
    sends: 'The installer’s image, chip type and version.' },
  { name: 'Copy Checksum', when: 'You copy an installer’s SHA-256 on the download page.',
    sends: 'The installer’s image, chip type and version.' },
  { name: 'Copy Command', when: 'You press Copy beside a command.',
    sends: 'The command, as the page shows it.' },
  { name: 'Installer Not Ready', when: 'The download step has no installer yet for what you picked.',
    sends: 'The image you picked, its chip type, and why there’s none: planned, or not built yet.' },
  { name: 'Download Page Link', when: 'You click a link to the download page.',
    sends: 'Where that link was: the bar, the dock, the footer, the home page’s first screen, or further down a page.' },
  { name: 'Outbound Link Click', when: 'You follow a link to another site.',
    sends: 'The link’s address, without anything after a ? or #.' },
  { name: 'Open Answer', when: 'You open a question or a fold, such as “How do I check?”.',
    sends: 'The question’s words.' },
  { name: 'View Screenshot', when: 'You open a screenshot to see it big.',
    sends: 'The screenshot’s name.' },
  { name: 'Search', when: 'You open or copy a result in the site’s search.',
    sends: 'The kind of result and its name. Never what you typed, and for a sum only that it was a sum.' },
  { name: 'Contact Form Sent', when: 'Your message on the contact page went out.',
    sends: 'The topic you picked: question, idea, problem or other. Never your message or your email address.' },
  { name: '404 Page Not Found', when: 'You land on an address with no page.',
    sends: 'The address you tried.' },
];

/** Why this browser isn't counted, or '' when it is. In order: the site isn't set up yet, it's
 *  a copy at another address (a preview, the dev server, a mirror), or Pirsch's own opt-out key
 *  is set. Do Not Track and Global Privacy Control count as Pirsch counts them by default: they
 *  change nothing, since nothing counted says who anyone is (owner, 2026-12-11). */
export function blockReason({ code, host, siteHost, optedOut }) {
  if (!code) return 'nocode';
  if (host !== siteHost) return 'copy';
  if (optedOut) return 'off';
  return '';
}

/** An installer link's parts: { file: 'iso' | 'sha256', image, arch, version }, or null.
 *  Bucket links (…/images/<image>-<version>-<arch>.iso, on any host) and the site's own
 *  /download/latest?image=&arch= (its version is "newest"). */
export function downloadFrom(href, base) {
  let url;
  try { url = new URL(href, base); } catch { return null; }
  if (url.origin === new URL(base).origin && url.pathname === '/download/latest') {
    return { file: 'iso', image: url.searchParams.get('image') ?? 'oni-blue-dx', arch: url.searchParams.get('arch') ?? 'x86_64', version: 'newest' };
  }
  let path;
  try { path = decodeURIComponent(url.pathname).replace(/^\/+/, ''); } catch { return null; }
  const sha = path.endsWith('.sha256');
  const parts = parseKey(sha ? path.slice(0, -'.sha256'.length) : path);
  return parts && { file: sha ? 'sha256' : 'iso', ...parts };
}

/** Meta for Pirsch: strings only, short, nothing empty. */
export function cleanMeta(meta = {}) {
  const out = {};
  for (const [key, value] of Object.entries(meta)) {
    if (value === undefined || value === null || value === '') continue;
    out[key] = String(value).replace(/\s+/g, ' ').trim().slice(0, 200);
  }
  return out;
}

/** A link's address for the Outbound Link Click event: no query or fragment, which can hold
 *  anything (a token, a search). */
export function outboundUrl(href) {
  try {
    const url = new URL(href);
    return /^https?:$/.test(url.protocol) ? `${url.origin}${url.pathname}` : '';
  } catch { return ''; }
}
