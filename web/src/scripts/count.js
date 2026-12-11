// Counting visits with Pirsch, in the browser. What it sends and why: lib/count.js and the
// privacy page. It counts nothing on a copy of the site (localhost, a preview), when the visitor
// turned it off on the privacy page, or when their browser sends Global Privacy Control or Do
// Not Track; then Pirsch's script isn't even loaded.
//
// The site is one document under Astro's client router. Pirsch's own history tracking would
// file every new page under the last page's title (the router puts the title back only after
// it pushes the address), so it's off: Pirsch's script runs once for each page we land on, and
// each run sends that page's view. Its own link and download tracking is off too: clicks are
// caught here, on the document, so pages swapped in later need nothing of their own and a
// download is never counted twice.
//
// To watch the events in the console, even where nothing is sent:
//   sessionStorage.setItem('oni-count', 'log')
import { EVENTS, OPT_OUT_KEY, PIRSCH, blockReason, cleanMeta, downloadFrom, outboundUrl } from '../lib/count.js';

const SITE_HOST = new URL(import.meta.env.SITE).hostname;
const NAMES = new Set(EVENTS.map((e) => e.name));

let ready = false;    // Pirsch's script has run once, so window.pirsch sends
let loading = false;
let failed = false;   // it never loaded: the browser or an extension blocks it
let offHere = false;  // turned off where the browser keeps no settings: lasts for this tab
let counted = null;   // the page (path and query) whose view went last
const queue = [];

const logging = () => { try { return sessionStorage.getItem('oni-count') === 'log'; } catch { return false; } };
export const optedOut = () => { try { return offHere || Boolean(localStorage.getItem(OPT_OUT_KEY)); } catch { return offHere; } };
const dnt = () => [navigator.doNotTrack, window.doNotTrack, navigator.msDoNotTrack].some((v) => v === '1' || v === 'yes');

/** Why this browser isn't counted ('off', 'gpc', 'dnt', 'copy', 'nocode', 'blocked'), or ''. */
export const countReason = () => blockReason({
  code: PIRSCH.code, host: location.hostname, siteHost: SITE_HOST,
  optedOut: optedOut(), gpc: navigator.globalPrivacyControl === true, dnt: dnt(),
}) || (failed ? 'blocked' : '');

const send = (name, meta, nonInteractive) => {
  try { window.pirsch?.(name, { meta, non_interactive: nonInteractive })?.catch?.(() => {}); } catch { /* counting never breaks the page */ }
};
const flush = () => { for (const args of queue.splice(0)) send(...args); };

/** Count one event, a name from lib/count.js EVENTS. Until Pirsch's script has loaded, a few
 *  wait for it; then they go a moment after the page view, so Pirsch sees one visit. */
export function count(name, meta, { nonInteractive = false } = {}) {
  if (!NAMES.has(name)) { console.error(`count: “${name}” isn't in lib/count.js EVENTS`); return; }
  const why = countReason();
  if (why && !logging()) return;
  const clean = cleanMeta(meta);
  if (logging()) console.info('[count]', name, clean, why ? `not sent: ${why}` : '');
  if (why) return;
  if (ready) send(name, clean, nonInteractive);
  else if (queue.length < 20) queue.push([name, clean, nonInteractive]);
}

// One page view per page we land on: a new path or query, not a jump to a #part of it
function view() {
  const here = location.pathname + location.search;
  if (here === counted) return;
  counted = here;
  if (document.querySelector('[data-not-found]')) count('404 Page Not Found', { path: location.pathname }, { nonInteractive: true });
  // A script still on its way counts the page it lands on
  if (countReason() || loading) return;
  loading = true;
  document.getElementById('pianjs')?.remove();
  const s = document.createElement('script');
  s.id = 'pianjs';
  s.src = PIRSCH.script;
  s.dataset.code = PIRSCH.code;
  for (const off of ['data-disable-history', 'data-disable-outbound-links', 'data-disable-downloads']) s.setAttribute(off, '');
  s.dataset.astroExec = ''; // the router never runs it again by itself
  s.onload = () => {
    loading = false;
    if (!ready) { ready = true; setTimeout(flush, 300); }
  };
  s.onerror = () => {
    loading = false;
    if (ready) return;
    failed = true;
    queue.length = 0;
    document.dispatchEvent(new Event('oni-count'));
  };
  document.head.append(s);
}
const land = () => (document.prerendering ? document.addEventListener('prerenderingchange', view, { once: true }) : view());
land();
document.addEventListener('astro:after-swap', land);

// --- Clicks, copies and folds, anywhere on any page ----------------------------------------
const region = (el) => (el.closest('.topbar') ? 'bar' : el.closest('.dock') ? 'dock' : el.closest('footer') ? 'footer'
  : el.closest('main > .hero') ? 'home page’s first screen' : 'page');
// A screenshot's name: the bold start of its caption, or its picture's description
const pictureName = (zoom) => (/<b>(.*?)<\/b>/.exec(zoom.dataset.caption ?? '')?.[1] ?? zoom.querySelector('img')?.alt ?? '')
  .replace(/<[^>]+>/g, '').replace(/[.:]\s*$/, '');

function onClick(e) {
  if (e.type === 'auxclick' && e.button !== 1) return; // the middle button opens a link too
  const el = e.target instanceof Element ? e.target : null;
  if (!el || (countReason() && !logging())) return;

  const copyButton = el.closest('[data-copy]');
  if (copyButton) {
    if (e.type !== 'click') return;
    const set = copyButton.closest('.sha') && copyButton.closest('.build-set');
    if (set) {
      const iso = downloadFrom(set.querySelector('a.button')?.href ?? '', location.href);
      count('Copy Checksum', { image: set.dataset.image, arch: set.dataset.arch, version: iso?.version });
    } else count('Copy Command', { command: copyButton.dataset.copy });
    return;
  }
  const zoom = el.closest('a.zoom');
  if (zoom) { count('View Screenshot', { picture: pictureName(zoom) }); return; }

  const a = el.closest('a[href]');
  if (!a) return;
  const file = downloadFrom(a.href, location.href);
  if (file) {
    const { file: kind, ...parts } = file;
    if (kind === 'sha256') count('Download Checksum', parts);
    else count('Download ISO', { ...parts, link: a.closest('tr') ? 'list of builds' : a.matches('.button') ? 'button' : 'newest link' });
    return;
  }
  let url;
  try { url = new URL(a.href); } catch { return; }
  if (url.origin === location.origin) {
    if (url.pathname === '/download/' && location.pathname !== '/download/') count('Download Page Link', { from: region(a) });
    return;
  }
  const out = outboundUrl(a.href);
  if (out) count('Outbound Link Click', { url: out }, { nonInteractive: true });
}
// Capture: seen before any handler on the page can stop it
document.addEventListener('click', onClick, true);
document.addEventListener('auxclick', onClick, true);

// A question or fold opened (toggle doesn't bubble, so it's caught on the way down)
document.addEventListener('toggle', (e) => {
  const fold = e.target;
  if (!(fold instanceof HTMLDetailsElement) || !fold.open) return;
  const question = fold.querySelector(':scope > summary')?.textContent.replace(/\s*\(\d+\)\s*$/, '');
  count('Open Answer', { question });
}, true);

// --- The privacy page's switch ------------------------------------------------------------
const STATUS = {
  '': 'Visits from this browser are counted.',
  off: 'You turned counting off for this browser. It stays off until you turn it on here.',
  gpc: 'Your browser sends Global Privacy Control, so nothing is counted. This switch can’t change that.',
  dnt: 'Your browser sends Do Not Track, so nothing is counted. This switch can’t change that.',
  copy: 'This is a copy of the site at another address, so nothing is counted here.',
  nocode: 'Visits aren’t counted at the moment.',
  blocked: 'Your browser or an extension blocks the counter, so nothing is counted.',
};
const canKeep = () => {
  try { localStorage.setItem('oni-count-check', '1'); localStorage.removeItem('oni-count-check'); return true; } catch { return false; }
};

/** The switch: on counts this browser's visits, off stores Pirsch's own opt-out key. */
export function countChoice(box, signal) {
  const on = box.querySelector('input[value="on"]');
  const off = box.querySelector('input[value="off"]');
  const status = box.querySelector('[data-count-status]');
  const keeps = canKeep();
  const paint = () => {
    const why = countReason();
    const locked = ['gpc', 'dnt', 'copy', 'nocode'].includes(why);
    on.checked = !locked && !optedOut();
    off.checked = !on.checked;
    on.disabled = off.disabled = locked;
    status.textContent = `${STATUS[why] ?? ''}${keeps || locked ? '' : ' This browser doesn’t let sites keep settings, so your choice lasts until you close this tab.'}`;
  };
  box.addEventListener('change', (e) => {
    offHere = e.target.value === 'off';
    try {
      if (offHere) localStorage.setItem(OPT_OUT_KEY, '1');
      else localStorage.removeItem(OPT_OUT_KEY);
    } catch { /* kept for this tab only (offHere) */ }
    paint();
  }, { signal });
  document.addEventListener('oni-count', paint, { signal });
  paint();
}
