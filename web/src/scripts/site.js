// Everything on the site you can press. Each part does nothing on pages without it.
// public/boot.js runs first, in <head>: it sets the look (window.oniLook) and html.js.
// The site is one document: moving between pages swaps the page inside it (Astro's
// client router), so page() sets up each page as it lands and `ctl` takes down the last.
import { navigate } from 'astro:transitions/client';
import { EDITIONS, GRAPHICS, MACHINES, graphicsFor, graphicsFromRenderer, imageFor, imageParts, rendererName } from '../lib/editions.js';
// Counting visits (Pirsch): page views, and links, copies and folds on any page, are counted
// there; what only a part of a page knows (a search result, a sent message) is counted here
import { count, countChoice } from './count.js';
const calm = matchMedia('(prefers-reduced-motion: reduce)');
const hover = matchMedia('(hover: hover) and (pointer: fine)');
const root = document.documentElement;
root.classList.add('js');
// A link's #part, decoded. A broken one (#%E0%A4) would throw and stop this whole script.
const unhash = (h) => { try { return decodeURIComponent(h); } catch { return h; } };

function page(ctl) {
// Window and document listeners belong to this page and go when it does
const listen = (target) => (type, fn, opts) => target.addEventListener(type, fn, { ...opts, signal: ctl.signal });
const addEventListener = listen(window);
const onDoc = listen(document);
const whenLoaded = (fn) => (document.readyState === 'complete' ? fn() : addEventListener('load', fn, { once: true }));

const svg = (d) => `<svg viewBox="0 0 256 256" fill="currentColor" aria-hidden="true"><path d="${d}"/></svg>`;
const X = svg('M205.7 194.3a8 8 0 0 1-11.4 11.4L128 139.3l-66.3 66.4a8 8 0 0 1-11.4-11.4l66.4-66.3-66.4-66.3a8 8 0 0 1 11.4-11.4l66.3 66.4 66.3-66.4a8 8 0 0 1 11.4 11.4L139.3 128Z');
const LEFT = svg('M165.7 202.3a8 8 0 0 1-11.4 11.4l-80-80a8 8 0 0 1 0-11.4l80-80a8 8 0 0 1 11.4 11.4L91.3 128Z');
const RIGHT = svg('M181.7 133.7l-80 80a8 8 0 0 1-11.4-11.4l74.4-74.3-74.4-74.3a8 8 0 0 1 11.4-11.4l80 80a8 8 0 0 1 0 11.4Z');
const sprite = (name) => `<svg viewBox="0 0 256 256" aria-hidden="true"><use href="#i-${name}"/></svg>`;
const frame = (fn) => { let queued = false; return () => { if (!queued) { queued = true; requestAnimationFrame(() => { queued = false; fn(); }); } }; };

// --- Comets for a small win (BRAND.md: the fire, flat and blue) --------------------
function burst(from) {
  if (calm.matches) return;
  const r = from.getBoundingClientRect();
  const colors = ['var(--accent)', 'var(--onibi)', 'var(--core)'];
  for (let i = 0; i < 12; i++) {
    const dot = document.createElement('span');
    dot.className = 'burst';
    dot.style.left = `${r.left + r.width / 2}px`;
    dot.style.top = `${r.top + r.height / 2}px`;
    dot.style.background = colors[i % 3];
    document.body.append(dot);
    const a = (i / 12) * Math.PI * 2 + Math.random() * 0.4;
    const d = 40 + Math.random() * 50;
    dot.animate(
      [{ transform: 'translate(-50%, -50%) scale(1)', opacity: 1 },
       { transform: `translate(calc(-50% + ${Math.cos(a) * d}px), calc(-50% + ${Math.sin(a) * d}px)) scale(0.3)`, opacity: 0 }],
      { duration: 700 + Math.random() * 300, easing: 'cubic-bezier(.05,.7,.1,1)' },
    ).onfinish = () => dot.remove();
  }
}
const copy = async (text) => { try { await navigator.clipboard.writeText(text); return true; } catch { return false; } };
// The graphics, from what the browser's WebGL says. Firefox and Safari may only give a
// generic name; then there's no guess. Nothing leaves the page
const webglName = () => {
  try {
    const gl = document.createElement('canvas').getContext('webgl');
    if (!gl) return '';
    const info = gl.getExtension('WEBGL_debug_renderer_info');
    const name = String(gl.getParameter(info ? info.UNMASKED_RENDERER_WEBGL : gl.RENDERER) ?? '');
    gl.getExtension('WEBGL_lose_context')?.loseContext();
    return name;
  } catch { return ''; }
};

// --- Copy buttons ------------------------------------------------------------------
for (const button of document.querySelectorAll('[data-copy]')) {
  const text = button.querySelector('span') ?? button;
  button.addEventListener('click', async () => {
    const label = text.textContent;
    if (await copy(button.dataset.copy)) {
      text.textContent = 'Copied';
      button.classList.add('copied');
      burst(button);
    } else text.textContent = 'Select and copy';
    setTimeout(() => { text.textContent = label; button.classList.remove('copied'); }, 2000);
  });
}

// --- The look: light or dark (quick settings), and a wallpaper per section ------------
let look = window.oniLook?.(null, true);
const qs = document.getElementById('qs');
const walls = (root.dataset.walls || '').split(' ').filter(Boolean);
let wallAt = 0;
const [wall, wallNext] = document.querySelectorAll('.wall');
const wallUrl = (i) => window.oniWall?.(walls[i], look?.mode ?? 'dark');
// The next picture fades in over the current one once it's ready, then takes its place
let wallJob = 0;
async function showWall(i, instant) {
  if (!window.oniWall || !wall) return;
  const job = ++wallJob;
  const url = wallUrl(i);
  const img = new Image();
  img.src = url;
  await img.decode().catch(() => {});
  if (job !== wallJob || ctl.signal.aborted) return;
  if (instant || calm.matches || !wallNext) { root.style.setProperty('--wall', `url(${url})`); return; }
  wallNext.style.backgroundImage = `url(${url})`;
  const fade = wallNext.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 900, easing: 'cubic-bezier(.33,1,.68,1)' });
  await fade.finished.catch(() => {});
  if (job !== wallJob || ctl.signal.aborted) return;
  root.style.setProperty('--wall', `url(${url})`);
  wallNext.style.backgroundImage = '';
}
function wallFor(i) {
  i = Math.min(Math.max(0, i), walls.length - 1);
  if (i === wallAt) return;
  wallAt = i;
  showWall(i);
  // The one after it loads quietly, so it's ready when you get there
  if (walls[i + 1]) { const pre = new Image(); pre.src = wallUrl(i + 1); }
}
function syncQs() {
  const input = qs?.querySelector(`input[name="qs-mode"][value="${look?.pinnedMode ?? 'auto'}"]`);
  if (input) input.checked = true;
}
// A new mode fades in once its picture is ready, the whole page at once
async function setLook(change) {
  if (!window.oniLook) return;
  const next = window.oniLook(change, true);
  if (next.mode === look?.mode) { look = window.oniLook(change); syncQs(); return; }
  const img = new Image();
  img.src = window.oniWall(walls[wallAt], next.mode);
  await img.decode().catch(() => {});
  const apply = () => { look = window.oniLook(change); root.style.setProperty('--wall', `url(${img.src})`); syncQs(); };
  if (!document.startViewTransition || calm.matches) { apply(); return; }
  // One slow crossfade of the finished new look. Elements' own color transitions are off
  // meanwhile, or they'd still be changing after it and flash a second time
  root.classList.add('mode-turning');
  document.startViewTransition(apply).finished.finally(() => root.classList.remove('mode-turning'));
}
if (qs) {
  // The other mode's picture loads as the settings open, so the switch starts at once
  qs.addEventListener('toggle', () => decodeOther(), { once: true });
  const decodeOther = () => { new Image().src = window.oniWall(walls[wallAt], look?.mode === 'dark' ? 'light' : 'dark'); };
  qs.addEventListener('change', (e) => {
    if (e.target.name === 'qs-mode') setLook({ mode: e.target.value === 'auto' ? null : e.target.value });
  });
  syncQs();
}
// Like the desktop: the system's light or dark
matchMedia('(prefers-color-scheme: light)').addEventListener('change', () => setLook(), { signal: ctl.signal });

// Past the first screen (the hero, or a page's heading), a light frost goes over the
// wallpaper, so text set straight on it stays readable
const firstScreen = document.querySelector('main > .hero, main > .page-head');
if (firstScreen) {
  const check = () => root.classList.toggle('frosted', firstScreen.getBoundingClientRect().bottom < innerHeight * 0.55);
  const frost = frame(check);
  addEventListener('scroll', frost, { passive: true });
  addEventListener('resize', frost);
  // On arrival it's simply there, never fading in over a page that has already landed
  const veil = document.querySelector('.wall-frost');
  if (veil) veil.style.transition = 'none';
  check();
  requestAnimationFrame(() => requestAnimationFrame(() => veil && (veil.style.transition = '')));
}


// --- Where you are: the page in the bar, the section in its title ------------------------
function spy(links, idOf, onChange) {
  const targets = links.map((a) => document.getElementById(idOf(a))).filter(Boolean);
  if (!targets.length) return;
  const update = () => {
    const line = innerHeight * 0.5;
    let current = targets[0].id;
    targets.forEach((t, i) => { if (t.getBoundingClientRect().top <= line) { current = t.id; onChange?.(i); } });
    if (targets[0].getBoundingClientRect().top > line) onChange?.(0);
    for (const a of links) {
      const on = idOf(a) === current;
      a.classList.toggle('on', on);
      if (on) a.setAttribute('aria-current', 'location'); else a.removeAttribute('aria-current');
    }
  };
  addEventListener('scroll', frame(update), { passive: true });
  addEventListener('resize', frame(update));
  update();
}
// The hero fills the screen until you start scrolling, then draws up into its card.
// --spill is how far below its own box the screen's bottom edge is
const hero = document.querySelector('main > .hero');
if (hero) {
  const measure = () => hero.style.setProperty('--spill', `${Math.max(0, innerHeight - (hero.offsetTop + hero.offsetHeight))}px`);
  const mark = () => root.classList.toggle('scrolled', scrollY > 8);
  measure();
  mark();
  addEventListener('resize', frame(measure));
  whenLoaded(measure);
  document.fonts?.ready.then(measure);
  addEventListener('scroll', frame(mark), { passive: true });
}

// The other pages' first wallpapers load once this one is done, so a page change never
// waits on its picture
whenLoaded(() => setTimeout(() => {
  if (navigator.connection?.saveData) return;
  document.querySelectorAll('.spaces a[data-wall]').forEach((a) => { if (window.oniWall) new Image().src = window.oniWall(a.dataset.wall, look?.mode ?? 'dark'); });
  // The home hero's own picture, the size its CSS asks for
  new Image().src = `/os-walls/anime-sunrise-gorge-${devicePixelRatio > 1 ? 2560 : 1440}.webp`;
}, 600));

// The sections of this page: the bar's title names the one you're in, its list marks it,
// and each has its own wallpaper (one past the last one, it stays)
const sectionLinks = [...document.querySelectorAll('.sections a')];
const sectionTitle = document.querySelector('[data-section]');
let spaceAt = -1;
spy(sectionLinks, (a) => a.dataset.space, (i) => { spaceAt = i; });
const sectionsPop = document.getElementById('sections');
// Short sections share a wallpaper: a new one starts only once the ones before it have
// filled a screen and a half, so a quick scroll never flickers through them
let wallOf = [];
const mapWalls = () => {
  let n = 0, since = 0;
  wallOf = sectionLinks.map((a, i) => {
    const el = document.getElementById(a.dataset.space);
    if (i > 0 && since >= innerHeight * 1.5) { n += 1; since = 0; }
    since += el?.offsetHeight ?? 0;
    return n;
  });
};
mapWalls();
addEventListener('resize', frame(mapWalls));
// The wallpaper changes once you stop scrolling, not while you fly past
let settle = 0;
addEventListener('scroll', () => {
  clearTimeout(settle);
  settle = setTimeout(() => { if (!ctl.signal.aborted) wallFor(wallOf[Math.max(0, spaceAt)] ?? 0); }, 250);
}, { passive: true });
addEventListener('scroll', frame(() => {
  const label = sectionLinks[Math.max(0, spaceAt)]?.textContent;
  if (sectionTitle && label && sectionTitle.textContent !== label) { sectionTitle.textContent = label; }
}), { passive: true });
wallFor(0);
if (sectionsPop) {
  // The list opens under the title, like a window menu
  const opener = document.querySelector('.focus-title[popovertarget]');
  sectionsPop.addEventListener('beforetoggle', (e) => {
    if (e.newState !== 'open' || !opener) return;
    const r = opener.getBoundingClientRect();
    sectionsPop.style.left = `${Math.max(8, Math.min(r.left, innerWidth - sectionsPop.offsetWidth - 8, innerWidth - 288))}px`;
    sectionsPop.style.top = `${r.bottom + 10}px`;
  });
  sectionLinks.forEach((a) => a.addEventListener('click', () => sectionsPop.hidePopover()));
}

spy([...document.querySelectorAll('.toc a')], (a) => unhash(a.hash.slice(1)));

// --- Focus follows the mouse, as in Hyprland; on touch, the window in the middle -------
const focus = (win) => {
  document.querySelectorAll('.win.focused').forEach((w) => { if (w !== win) w.classList.remove('focused'); });
  win?.classList.add('focused');
};
if (hover.matches) {
  onDoc('pointerover', (e) => focus(e.target.closest?.('.win')));
  onDoc('focusin', (e) => focus(e.target.closest?.('.win')));
} else {
  const wins = [...document.querySelectorAll('main .win')];
  const update = () => {
    const mid = innerHeight / 2;
    focus(wins.find((w) => { const r = w.getBoundingClientRect(); return r.top < mid && r.bottom > mid; }));
  };
  addEventListener('scroll', frame(update), { passive: true });
  update();
}

// --- The dock: always there, and it magnifies under the pointer -----------------------
const dock = document.querySelector('.dock');
// A dock item's name, kept 8 px inside the screen: one near an edge slides in from it.
// scale: how much the item is magnified (its name grows with it, and so does the shift).
const fitTip = (item, scale = 1) => {
  const tip = item?.querySelector('.tip');
  if (!tip) return;
  const r = item.getBoundingClientRect();
  const half = (tip.offsetWidth * scale) / 2, mid = (r.left + r.right) / 2, room = 8;
  const shift = Math.max(room + half - mid, Math.min(0, innerWidth - room - half - mid));
  tip.style.setProperty('--tip-x', `${(shift / scale).toFixed(1)}px`);
};
if (dock) {
  const items = [...dock.querySelectorAll('.dock-item')];
  dock.addEventListener('pointerover', (e) => fitTip(e.target.closest('.dock-item'), Number(e.target.closest('.dock-item')?.style.getPropertyValue('--s')) || 1));
  dock.addEventListener('focusin', (e) => fitTip(e.target.closest('.dock-item')));
  if (hover.matches && !calm.matches) {
    let centers = [];
    dock.addEventListener('pointerenter', () => {
      centers = items.map((item) => { const r = item.getBoundingClientRect(); return r.left + r.width / 2; });
    });
    dock.addEventListener('pointermove', (e) => {
      items.forEach((item, i) => {
        const d = Math.abs(e.clientX - (centers[i] ?? 0));
        item.style.setProperty('--s', (1 + 0.42 * Math.max(0, 1 - d / 120)).toFixed(3));
      });
      const under = e.target.closest('.dock-item');
      if (under) fitTip(under, Number(under.style.getPropertyValue('--s')) || 1);
    });
    dock.addEventListener('pointerleave', () => items.forEach((item) => item.style.setProperty('--s', 1)));
  }
}

// Phones: slide a finger along the dock to see each icon's name above it; let go on one
// to open it, or slide off the dock to change your mind. A plain tap works as before.
if (dock && !hover.matches) {
  let current = null, slid = false;
  const under = (t) => document.elementFromPoint(t.clientX, t.clientY)?.closest('.dock-item') ?? null;
  const touch = (item) => {
    if (item === current) return;
    current?.classList.remove('touched');
    current = item;
    current?.classList.add('touched');
    fitTip(current, 1.12);   // .dock-item.touched grows to 1.12
  };
  dock.addEventListener('touchstart', (e) => { slid = false; touch(under(e.touches[0])); }, { passive: true });
  dock.addEventListener('touchmove', (e) => {
    e.preventDefault();
    const item = under(e.touches[0]);
    if (item !== current) slid = true;
    touch(item);
  }, { passive: false });
  dock.addEventListener('touchend', (e) => {
    const item = current;
    touch(null);
    if (slid) { e.preventDefault(); item?.click(); }
  });
  dock.addEventListener('touchcancel', () => touch(null));
}

// --- The launcher: one search for pages, answers, shortcuts, commands and sums ---------
const launcher = document.querySelector('dialog.launcher');
if (launcher) {
  const input = launcher.querySelector('input');
  const list = launcher.querySelector('.l-results');
  const chips = [...launcher.querySelectorAll('.l-chips button')];
  const ICON = { page: 'file-text', key: 'keyboard', cmd: 'terminal', faq: 'question', sum: 'equals' };
  const SIDE = { page: 'Open', faq: 'Answer', cmd: 'Copy', sum: 'Copy' };
  let items = null;
  let kind = '';
  let shown = [];
  let at = 0;
  const load = () => (items ??= fetch('/search.json').then((r) => r.json()).catch(() => []));

  // Sums, like the OS launcher's "=": + − × ÷ % ^ and brackets. Parsed here, never eval'd.
  const calc = (text) => {
    const s = text.replace(/\s+/g, '').replace(/×/g, '*').replace(/÷/g, '/').replace(/−/g, '-').replace(/,/g, '.');
    let i = 0;
    const num = () => {
      const m = /^(\d+\.?\d*|\.\d+)(e[+-]?\d+)?/i.exec(s.slice(i));
      if (!m) throw new Error('no number');
      i += m[0].length;
      return parseFloat(m[0]);
    };
    const atom = () => {
      if (s[i] === '(') { i++; const v = sum(); if (s[i++] !== ')') throw new Error('no )'); return v; }
      if (s[i] === '-') { i++; return -atom(); }
      if (s[i] === '+') { i++; return atom(); }
      return num();
    };
    const power = () => { const b = atom(); if (s[i] === '^') { i++; return b ** power(); } return b; };
    const product = () => {
      let v = power();
      while (s[i] === '*' || s[i] === '/' || s[i] === '%') { const op = s[i++]; const r = power(); v = op === '*' ? v * r : op === '/' ? v / r : v % r; }
      return v;
    };
    const sum = () => {
      let v = product();
      while (s[i] === '+' || s[i] === '-') { const op = s[i++]; const r = product(); v = op === '+' ? v + r : v - r; }
      return v;
    };
    const v = sum();
    if (i !== s.length || !Number.isFinite(v)) throw new Error('not a sum');
    return Number(v.toPrecision(12));
  };

  const row = (item, i) => {
    const li = document.createElement('li');
    li.id = `l-${i}`;
    li.setAttribute('role', 'option');
    if (item.kind === 'sum') li.className = 'l-sum';
    const ico = document.createElement('span');
    ico.className = 'l-ico';
    ico.innerHTML = sprite(ICON[item.kind]);
    const title = document.createElement('span');
    title.className = 'l-title';
    title.textContent = item.title;
    const text = document.createElement('span');
    text.className = 'l-text';
    text.textContent = item.text ?? '';
    const side = document.createElement('span');
    side.className = 'l-side';
    if (item.keys) {
      const k = document.createElement('kbd');
      k.textContent = item.keys;
      side.append(k);
    } else side.textContent = SIDE[item.kind];
    li.append(ico, title, text, side);
    li.addEventListener('click', () => choose(i));
    li.addEventListener('pointermove', () => { if (at !== i) select(i); });
    return li;
  };
  const select = (i) => {
    at = Math.max(0, Math.min(i, shown.length - 1));
    [...list.children].forEach((li, n) => { if (li.id) li.setAttribute('aria-selected', String(n === at)); });
    const li = list.children[at];
    if (li?.id) { input.setAttribute('aria-activedescendant', li.id); li.scrollIntoView({ block: 'nearest' }); }
    else input.removeAttribute('aria-activedescendant');
  };
  const render = async () => {
    const all = await load();
    const q = input.value.trim().toLowerCase();
    if (q.startsWith('=')) {
      let value = null;
      try { value = calc(q.slice(1)); } catch { /* still typing */ }
      shown = value === null ? [] : [{ kind: 'sum', title: `${value}`, text: `= ${q.slice(1).trim()}`, copy: `${value}` }];
    } else {
      const words = q.split(/\s+/).filter(Boolean);
      shown = all
        .filter((item) => !kind || item.kind === kind)
        .map((item, n) => {
          const hay = `${item.title} ${item.text ?? ''} ${item.keys ?? ''}`.toLowerCase();
          if (!words.every((w) => hay.includes(w))) return null;
          const title = item.title.toLowerCase();
          return { item, n, score: !q ? 0 : title.startsWith(q) ? 3 : title.includes(q) ? 2 : 1 };
        })
        .filter(Boolean)
        .sort((a, b) => b.score - a.score || a.n - b.n)
        .slice(0, q || kind ? 60 : 9)
        .map((r) => r.item);
    }
    list.replaceChildren(...shown.map(row));
    if (!shown.length) {
      const li = document.createElement('li');
      li.className = 'l-empty';
      li.textContent = q.startsWith('=') ? 'Type a sum, like = 12 * (3 + 4)' : 'Nothing by that name. Try another word, or press Esc.';
      list.append(li);
    }
    select(0);
  };
  const choose = async (i) => {
    const item = shown[i];
    if (!item) return;
    count('Search', { kind: item.kind, result: item.kind === 'sum' ? '' : item.title });
    if (item.url) {
      launcher.close();
      navigate(item.url);
      return;
    }
    const side = list.children[i]?.querySelector('.l-side');
    if (await copy(item.copy ?? item.keys ?? item.title) && side) { side.textContent = 'Copied'; burst(side); }
  };
  const open = () => {
    if (launcher.open) return;
    document.querySelectorAll('.pop:popover-open').forEach((p) => p.hidePopover());
    launcher.showModal();
    input.select();
    render();
  };
  document.querySelectorAll('[data-launcher]').forEach((b) => b.addEventListener('click', open));
  onDoc('keydown', (e) => {
    const typing = e.target.closest?.('input, textarea, select, [contenteditable]');
    const slash = e.key === '/' && !typing && !e.ctrlKey && !e.metaKey && !e.altKey;
    if (slash || (e.key.toLowerCase() === 'k' && (e.ctrlKey || e.metaKey))) { e.preventDefault(); open(); }
  });
  input.addEventListener('input', render);
  input.addEventListener('keydown', (e) => {
    if (e.key === 'ArrowDown') { e.preventDefault(); select(at + 1); }
    if (e.key === 'ArrowUp') { e.preventDefault(); select(at - 1); }
    if (e.key === 'Enter') { e.preventDefault(); choose(at); }
  });
  chips.forEach((c) => c.addEventListener('click', () => {
    kind = c.dataset.kind;
    chips.forEach((b) => b.setAttribute('aria-pressed', String(b === c)));
    render();
    input.focus();
  }));
  launcher.addEventListener('click', (e) => { if (e.target === launcher) launcher.close(); });
}

// --- Arrive as you reach it -----------------------------------------------------------
const seen = new IntersectionObserver((entries) => {
  for (const e of entries) if (e.isIntersecting) { e.target.classList.add('in'); seen.unobserve(e.target); }
}, { rootMargin: '0px 0px -8% 0px' });
// Arriving from another page, the first screen came in with the page (site.css → Moving
// between pages) and stays put; only what's further down waits to arrive as you reach it
const arrived = root.classList.contains('arrived');
document.querySelectorAll('.reveal').forEach((el) => {
  if (arrived && el.getBoundingClientRect().top > innerHeight) el.classList.add('wait');
  if (el.matches('.cascade, .draw')) el.querySelectorAll(':scope > li, :scope > div').forEach((c, i) => c.style.setProperty('--n', Math.min(i, 14)));
  seen.observe(el);
});

// --- The mark's motion (branding/BRAND.md → Motion) -----------------------------------
// Flat shapes only: things turn, move and change color, nothing fades. Anything that
// stops lands with a comet on top. The three comets are alike, so a turn by a multiple
// of 120° ends looking as it started, and no turn has to be kept afterwards.
const EASE = {
  inout: 'cubic-bezier(.65,0,.35,1)', sine: 'cubic-bezier(.37,0,.63,1)', in: 'cubic-bezier(.32,0,.67,0)',
  out: 'cubic-bezier(.33,1,.68,1)', long: 'cubic-bezier(.16,1,.3,1)', back: 'cubic-bezier(.34,1.56,.64,1)',
};
const tokenColor = (name) => getComputedStyle(root).getPropertyValue(name).trim();
const parts = (m) => ({
  comets: m.querySelector('.comets'), orbit: m.querySelector('.orbit'), core: m.querySelector('.core'),
  dots: [...m.querySelectorAll('.dot')], rings: [...m.querySelectorAll('.ring')], centers: [...m.querySelectorAll('.center')],
});
// A dot fades lit (0.12 s) and grows by a quarter, then goes back; the first is top right
const lightDot = (dot, delay, hold = 380) => {
  if (!dot) return;
  const ring = tokenColor('--mark-ring'), lit = tokenColor('--accent');
  dot.animate(
    [{ fill: ring, transform: 'scale(1)' }, { fill: lit, transform: 'scale(1.25)', offset: 0.2 }, { fill: lit, transform: 'scale(1.25)', offset: 0.8 }, { fill: ring, transform: 'scale(1)' }],
    { duration: hold + 240, delay, easing: EASE.sine },
  );
};
const pulse = (core, delay = 0) => core?.animate([{ transform: 'scale(1)' }, { transform: 'scale(1.08)' }, { transform: 'scale(1)' }], { duration: 420, delay, easing: EASE.sine });

// The bar's small mark turns along with the big one (only rotation at that size)
const barComets = document.querySelector('.brand .mark .comets');
function echo(by, duration, delay = 0) {
  if (!barComets || calm.matches) return;
  barComets.getAnimations().forEach((a) => a.cancel());
  barComets.animate([{ transform: 'rotate(0deg)' }, { transform: `rotate(${by}deg)` }], { duration, delay, easing: by < 0 ? EASE.sine : EASE.inout });
}

// Boot: built from the middle out, then it drifts (the hero)
function boot(m) {
  const { comets, orbit, core, dots, rings } = parts(m);
  core.animate([{ transform: 'scale(0)' }, { transform: 'scale(1)' }], { duration: 450, delay: 120, easing: EASE.out, fill: 'backwards' });
  dots.forEach((d, i) => {
    const dx = 200 - +d.getAttribute('cx'), dy = 200 - +d.getAttribute('cy');
    d.animate([{ transform: `translate(${dx}px, ${dy}px) scale(0.4)` }, { transform: 'none' }], { duration: 550, delay: 380 + i * 80, easing: EASE.back, fill: 'backwards' });
    lightDot(d, 1500 + i * 130);
  });
  rings.forEach((r) => {
    r.style.strokeDasharray = '1 1';
    r.animate([{ strokeDashoffset: 1 }, { strokeDashoffset: 0 }], { duration: 650, delay: 820, easing: EASE.out, fill: 'backwards' })
      .finished.then(() => { r.style.strokeDasharray = ''; });
  });
  orbit.animate([{ transform: 'scale(0)' }, { transform: 'scale(1)' }], { duration: 700, delay: 1350, easing: EASE.back, fill: 'backwards' });
  comets.animate([{ transform: 'rotate(0deg)' }, { transform: 'rotate(720deg)' }], { duration: 2300, delay: 1350, easing: EASE.long })
    .finished.then(() => m.classList.add('booted'));
  echo(720, 2300, 1350);
}

// Unlock: one quick full turn while the open center widens and lightens ("your files
// open up"), then the dots fade lit and it settles
function unlock(m) {
  const { comets, core, dots, centers } = parts(m);
  comets.animate([{ transform: 'rotate(0deg)' }, { transform: 'rotate(365deg)', offset: 0.82 }, { transform: 'rotate(360deg)' }], { duration: 1400, easing: EASE.inout });
  core.animate([{ transform: 'scale(1)' }, { transform: 'scale(1.22)', offset: 0.5 }, { transform: 'scale(1)' }], { duration: 1300, easing: EASE.sine });
  centers.forEach((c) => c.animate([{ stroke: tokenColor('--mark-ring') }, { stroke: tokenColor('--accent'), offset: 0.5 }, { stroke: tokenColor('--mark-ring') }], { duration: 1300, easing: EASE.sine }));
  dots.forEach((d, i) => lightDot(d, 1000 + i * 120));
  echo(360, 1400);
}

// Update step (120° clockwise) and rollback (120° back, slower and softer), each with a
// small settle; the top-right dot lights and the center pulses once
function step(m, by) {
  const { comets, core, dots } = parts(m);
  const back = by < 0;
  comets.getAnimations().forEach((a) => a.cancel());
  comets.animate([
    { transform: 'rotate(0deg)', easing: back ? EASE.sine : EASE.inout },
    { transform: `rotate(${by + (back ? -4 : 5)}deg)`, offset: back ? 0.74 : 0.68, easing: EASE.sine },
    { transform: `rotate(${by}deg)` },
  ], { duration: back ? 1800 : 1500 });
  lightDot(dots[0], back ? 1300 : 1000);
  pulse(core, back ? 1300 : 1000);
  echo(by, back ? 1800 : 1500);
}

// Spin-up finish: cruise, ramp up, brake long, land with "now" on top and settle (closing mark)
function spinup(m) {
  const { comets, core, dots } = parts(m);
  comets.animate([
    { transform: 'rotate(0deg)', easing: EASE.in },
    { transform: 'rotate(200deg)', offset: 0.24, easing: 'linear' },
    { transform: 'rotate(560deg)', offset: 0.4, easing: EASE.long },
    { transform: 'rotate(1445deg)', offset: 0.9, easing: EASE.sine },
    { transform: 'rotate(1440deg)' },
  ], { duration: 4500 }).finished.then(() => m.classList.add('booted'));
  dots.forEach((d, i) => lightDot(d, 1700 + i * 90, 520));
  pulse(core, 3900);
  echo(1440, 4500);
}

// Self-repair: the comets stop and draw in, the dots light one by one as each check
// passes, then the comets fly back out and carry on
function repair(m, onCheck) {
  const { comets, orbit, dots } = parts(m);
  comets.style.animationPlayState = 'paused';
  orbit.animate([{ transform: 'scale(1)' }, { transform: 'scale(0.62)' }], { duration: 600, easing: EASE.inout, fill: 'forwards' });
  const lit = dots.map((d, i) => {
    setTimeout(() => onCheck(i), 850 + i * 520);
    return d.animate([{ fill: tokenColor('--mark-ring'), transform: 'scale(1)' }, { fill: tokenColor('--accent'), transform: 'scale(1.25)' }], { duration: 120, delay: 850 + i * 520, easing: EASE.sine, fill: 'forwards' });
  });
  return new Promise((done) => setTimeout(() => {
    orbit.getAnimations().forEach((a) => a.cancel());
    orbit.animate([{ transform: 'scale(0.62)' }, { transform: 'scale(1)' }], { duration: 700, easing: EASE.back });
    comets.style.animationPlayState = '';
    setTimeout(() => { lit.forEach((a) => a.cancel()); done(); }, 900);
  }, 3000));
}

// Each scenario plays once, as its mark arrives; with less motion, the still mark
const SCENES = { unlock, step: (m) => step(m, 120), rollback: (m) => step(m, -120) };
const maps = [...document.querySelectorAll('.map[data-scenario]')];
if (calm.matches) maps.forEach((map) => map.classList.add('played'));
else {
  // Arriving from another page the logo is already built and drifting: building it again
  // would pop it in piece by piece after the page has landed
  document.querySelectorAll('.map[data-scenario="boot"] .mark').forEach((m) => (arrived ? m.classList.add('booted') : boot(m)));
  const arrive = new IntersectionObserver((entries) => {
    for (const e of entries) {
      if (!e.isIntersecting) continue;
      arrive.unobserve(e.target);
      e.target.classList.add('played');
      SCENES[e.target.dataset.scenario]?.(e.target.querySelector('.mark'));
    }
  }, { threshold: 0.7 });
  maps.filter((map) => map.dataset.scenario !== 'boot').forEach((map) => arrive.observe(map));
  const once = new IntersectionObserver((entries) => {
    for (const e of entries) if (e.isIntersecting) { once.unobserve(e.target); spinup(e.target); }
  }, { threshold: 0.6 });
  document.querySelectorAll('.mark.spinup').forEach((m) => once.observe(m));
}

// Now, Next and Before fling you to their part of the site: the comets spin a full turn
// while the page sweeps there, fast in the middle and settling at the end
let flinging = 0;
function fling(to) {
  const from = scrollY;
  // Measured again each frame: pictures loading on the way can move the target
  const destOf = () => Math.min(to.getBoundingClientRect().top + scrollY - parseFloat(getComputedStyle(to).scrollMarginTop || 0), document.documentElement.scrollHeight - innerHeight);
  const span = destOf() - from, ms = Math.min(1500, Math.max(700, Math.abs(span) * 0.3)), start = performance.now();
  const job = ++flinging;
  const stop = () => { flinging += 1; };
  addEventListener('wheel', stop, { once: true, passive: true });
  addEventListener('touchstart', stop, { once: true, passive: true });
  const step = (now) => {
    if (job !== flinging) return;
    const t = Math.min(1, (now - start) / ms);
    const e = t < 0.5 ? 16 * t ** 5 : 1 - (-2 * t + 2) ** 5 / 2;
    scrollTo({ top: from + (destOf() - from) * e, behavior: 'instant' });
    if (t < 1) requestAnimationFrame(step);
    else { removeEventListener('wheel', stop); removeEventListener('touchstart', stop); }
  };
  requestAnimationFrame(step);
  return ms;
}
document.querySelectorAll('.map .comet').forEach((a) => a.addEventListener('click', (e) => {
  const url = new URL(a.href);
  const to = url.pathname === location.pathname && document.getElementById(url.hash.slice(1));
  if (!to || calm.matches) return;
  e.preventDefault();
  history.pushState(null, '', url.hash);
  const ms = fling(to);
  a.closest('.map')?.querySelector('.mark .comets')
    ?.animate([{ transform: 'rotate(0deg)' }, { transform: 'rotate(360deg)' }], { duration: ms, easing: EASE.inout, composite: 'add' });
  echo(360, ms);
}));

// The map's labels point at their comets and follow them as they turn. The three comets
// are alike, so a label points at whichever comet is nearest its place: past halfway to
// the next place, the pointer moves to the comet arriving, and when the comets lock into
// place again every pointer stands straight
const angleOf = (el) => {
  const t = getComputedStyle(el).transform;
  if (!t || t === 'none') return 0;
  const m = new DOMMatrixReadOnly(t);
  return Math.atan2(m.b, m.a) * 180 / Math.PI;
};
for (const map of document.querySelectorAll('.map')) {
  const comets = map.querySelector('.mark .comets');
  const svg = map.querySelector('.pointers');
  if (!comets || !svg) continue;
  const chips = [...map.querySelectorAll('.comet')];
  const marks = [...svg.querySelectorAll('g')].map((g) => [g.querySelector('line'), g.querySelector('circle')]);
  let visible = false;
  const draw = () => {
    if (!visible || !map.isConnected) return;
    const box = map.getBoundingClientRect();
    const size = box.width, c = size / 2;
    svg.setAttribute('viewBox', `0 0 ${size} ${size}`);
    let spin = ((angleOf(comets) % 120) + 120) % 120;
    if (spin > 60) spin -= 120;
    chips.forEach((chip, i) => {
      const r = chip.getBoundingClientRect();
      const cx = r.left + r.width / 2 - box.left, cy = r.top + r.height / 2 - box.top;
      const a = (parseFloat(chip.style.getPropertyValue('--a')) + spin) * Math.PI / 180;
      // The comet's head sits 23% of the mark from its center
      const hx = c + Math.sin(a) * size * 0.2325, hy = c - Math.cos(a) * size * 0.2325;
      let ux = hx - cx, uy = hy - cy;
      const d = Math.hypot(ux, uy) || 1;
      ux /= d; uy /= d;
      const out = Math.min(r.width / 2 / (Math.abs(ux) || 1e-6), r.height / 2 / (Math.abs(uy) || 1e-6)) + 3;
      const gap = size * 0.095;
      const [line, dot] = marks[i];
      const ex = hx - ux * gap, ey = hy - uy * gap;
      line.setAttribute('x1', cx + ux * out); line.setAttribute('y1', cy + uy * out);
      line.setAttribute('x2', ex); line.setAttribute('y2', ey);
      dot.setAttribute('cx', ex); dot.setAttribute('cy', ey);
      line.style.visibility = dot.style.visibility = d - out - gap > 4 ? '' : 'hidden';
    });
    if (!calm.matches) requestAnimationFrame(draw);
  };
  new IntersectionObserver(([e]) => {
    const was = visible;
    visible = e.isIntersecting;
    if (visible && !was) requestAnimationFrame(draw);
  }).observe(map);
  if (calm.matches) addEventListener('resize', frame(() => { if (visible) draw(); }));
}

// Cycle while something loads: the guide's frame
for (const box of document.querySelectorAll('.guide-frame[data-loading]')) {
  box.querySelector('iframe').addEventListener('load', () => box.removeAttribute('data-loading'));
}

// --- Next: the logo is the dial. Update turns it 120° clockwise, rollback turns it back --
for (const chapter of document.querySelectorAll('[data-dial]')) {
  const mark = chapter.querySelector('.opener .mark');
  const status = chapter.querySelector('[data-dial-status]');
  // Like rpm-ostree: the boot menu holds the running version and one before it, so one
  // rollback is as far as a restart goes. Older days are dated images (RELEASES.md).
  let before = true;
  chapter.querySelector('[data-update]').addEventListener('click', (e) => {
    if (!calm.matches) step(mark, 120);
    before = true;
    burst(e.currentTarget);
    status.textContent = 'Updated. Next moved to the top and became Now. The version you came from is Before, one restart away.';
  });
  chapter.querySelector('[data-rollback]').addEventListener('click', () => {
    if (!before) {
      status.textContent = 'The boot menu keeps one version back, so one rollback is as far as a restart goes. Every build is also saved by date, and one command switches to an older day.';
      return;
    }
    if (!calm.matches) step(mark, -120);
    before = false;
    status.textContent = 'Rolled back. Before is on top again. Nothing in your home folder changed.';
  });
}

// --- Lightbox: every .zoom picture opens big; arrows walk all of them, in page order. ---
// Behind it, the page scrolls to the picture shown (and its section's wallpaper comes with
// it); on close, the last one glows for a moment so you see where you are
const zooms = [...document.querySelectorAll('a.zoom')];
if (zooms.length) {
  const box = document.createElement('dialog');
  box.className = 'lightbox';
  box.setAttribute('aria-label', 'Picture');
  box.innerHTML = `<figure><img alt=""><figcaption></figcaption></figure>
    <button type="button" class="lb-close" aria-label="Close">${X}</button>
    <button type="button" class="prev" aria-label="Previous picture">${LEFT}</button>
    <button type="button" class="next" aria-label="Next picture">${RIGHT}</button>
    <span class="lb-spin" aria-hidden="true"></span>`;
  const brand = document.querySelector('.brand .mark');
  if (brand) {
    const spin = brand.cloneNode(true);
    spin.classList.add('cycle');
    box.querySelector('.lb-spin').append(spin);
  }
  document.body.append(box);
  const img = box.querySelector('img');
  const cap = box.querySelector('figcaption');
  let group = [], at = 0;
  const show = (i, opened) => {
    at = (i + group.length) % group.length;
    const a = group[at];
    box.setAttribute('data-loading', '');
    img.src = a.href;
    img.alt = a.querySelector('img')?.alt ?? '';
    cap.innerHTML = a.dataset.caption ?? '';
    // A picture in the features showcase brings its tool up behind the lightbox first
    a.dispatchEvent(new Event('lightbox-show', { bubbles: true }));
    if (!opened) a.scrollIntoView({ behavior: calm.matches ? 'instant' : 'smooth', block: 'center' });
    const shown = img.src;
    img.decode().catch(() => {}).then(() => {
      if (img.src !== shown) return;
      box.removeAttribute('data-loading');
      if (!calm.matches && !opened) img.animate([{ opacity: 0, scale: 0.96 }, { opacity: 1, scale: 1 }], { duration: 380, easing: 'cubic-bezier(.05,.7,.1,1)' });
    });
  };
  // The picture grows out of its frame into the big view, and shrinks back into the last
  // one on close, while the backdrop fades with it (a view transition)
  const morph = async (from, to, update) => {
    if (!document.startViewTransition || calm.matches) { update(); return; }
    root.classList.add('zooming');
    if (from) from.style.viewTransitionName = 'photo';
    const turn = document.startViewTransition(() => {
      if (from) from.style.viewTransitionName = '';
      update();
      const end = to();
      if (end) end.style.viewTransitionName = 'photo';
    });
    await turn.finished.catch(() => {});
    const end = to();
    if (end) end.style.viewTransitionName = '';
    root.classList.remove('zooming');
  };
  let opening = false;
  const ready = (a) => { const full = new Image(); full.src = a.href; return full.decode().catch(() => {}); };
  for (const a of zooms) {
    a.addEventListener('pointerenter', () => ready(a), { once: true });
    a.addEventListener('click', async (e) => {
      e.preventDefault();
      if (opening || box.open) return;
      opening = true;
      group = zooms;
      box.toggleAttribute('data-single', group.length < 2);
      await Promise.race([ready(a), new Promise((done) => setTimeout(done, 1500))]);
      await morph(a.querySelector('img'), () => img, () => { show(group.indexOf(a), true); box.showModal(); });
      opening = false;
    });
  }
  const shut = async () => {
    const last = group[at];
    if (!box.open || !last) return;
    await morph(img, () => last.querySelector('img'), () => {
      box.close();
      last.scrollIntoView({ behavior: 'instant', block: 'center' });
      // Shown at once, so the picture has somewhere to land
      last.closest('.reveal')?.classList.add('in');
    });
    last.classList.remove('glow');
    void last.offsetWidth;
    last.classList.add('glow');
    last.addEventListener('animationend', () => last.classList.remove('glow'), { once: true });
  };
  box.addEventListener('cancel', (e) => { e.preventDefault(); shut(); });
  box.querySelector('.lb-close').addEventListener('click', shut);
  box.querySelector('.prev').addEventListener('click', () => show(at - 1));
  box.querySelector('.next').addEventListener('click', () => show(at + 1));
  // A click anywhere but the picture itself, a button or a link closes it
  box.addEventListener('click', (e) => { if (!e.target.closest('img, button, a')) shut(); });
  box.addEventListener('keydown', (e) => {
    if (e.key === 'ArrowLeft' && group.length > 1) show(at - 1);
    if (e.key === 'ArrowRight' && group.length > 1) show(at + 1);
  });
}

// --- "What does this do?": spots on the real desktop, and chips that light them --------
for (const stage of document.querySelectorAll('[data-spots]')) {
  const card = stage.querySelector('.spot-card');
  const body = card.querySelector('.spot-body');
  const idle = body.firstElementChild.cloneNode(true);
  const spots = [...stage.querySelectorAll('.hot')];
  const chips = [...document.querySelectorAll(`[data-for-stage="${stage.id}"] button`)];
  let open = null;
  const close = () => {
    open = null;
    card.classList.remove('open');
    body.replaceChildren(idle.cloneNode(true));
    spots.forEach((s) => s.setAttribute('aria-expanded', 'false'));
    chips.forEach((c) => c.setAttribute('aria-pressed', 'false'));
  };
  const pick = (id) => {
    if (open === id) return close();
    open = id;
    const spot = spots.find((s) => s.dataset.spot === id);
    const tpl = stage.querySelector(`template[data-spot="${id}"]`);
    body.replaceChildren(tpl.content.cloneNode(true));
    spots.forEach((s) => s.setAttribute('aria-expanded', String(s === spot)));
    chips.forEach((c) => c.setAttribute('aria-pressed', String(c.dataset.spot === id)));
    // Beside the spot, kept inside the picture
    const box = stage.querySelector('.screen').getBoundingClientRect();
    const s = spot.getBoundingClientRect();
    const x = s.left - box.left, y = s.top - box.top;
    card.style.left = `${Math.min(Math.max(x - 40, 12), box.width - Math.min(320, box.width * 0.8) - 12)}px`;
    card.style.top = y > box.height * 0.55 ? 'auto' : `${y + 44}px`;
    card.style.bottom = y > box.height * 0.55 ? `${box.height - y + 26}px` : 'auto';
    card.classList.add('open');
  };
  spots.forEach((s) => s.addEventListener('click', (e) => { e.stopPropagation(); pick(s.dataset.spot); }));
  chips.forEach((c) => c.addEventListener('click', (e) => { e.stopPropagation(); pick(c.dataset.spot); }));
  onDoc('click', (e) => { if (open && !e.target.closest?.('.chips')) close(); });
  onDoc('keydown', (e) => { if (e.key === 'Escape' && open) close(); });
}

// --- Where did everything go: pick where you come from, then search ---------------------
for (const finder of document.querySelectorAll('[data-finder]')) {
  const tabs = [...finder.querySelectorAll('.seg button')];
  const panes = [...finder.querySelectorAll('.map-list[data-pane], .linux[data-pane]')];
  const input = finder.querySelector('input');
  const empty = finder.querySelector('.map-empty');
  const more = finder.querySelector('[data-more]');
  const FEW = 8;
  let all = false;
  const filter = () => {
    const q = input.value.trim().toLowerCase();
    const pane = panes.find((p) => !p.hidden);
    const rows = pane.matches('.map-list') ? [...pane.querySelectorAll(':scope > li')] : [];
    let shown = 0;
    for (const li of rows) {
      const hit = !q || li.textContent.toLowerCase().includes(q);
      li.hidden = !hit || (!q && !all && shown >= FEW);
      shown += hit;
    }
    empty.hidden = !rows.length || shown > 0;
    more.hidden = !!q || all || rows.length <= FEW;
    more.textContent = `Show all ${rows.length}`;
  };
  more.addEventListener('click', () => { all = true; filter(); });
  tabs.forEach((t) => t.addEventListener('click', () => {
    tabs.forEach((b) => b.setAttribute('aria-pressed', String(b === t)));
    panes.forEach((p) => (p.hidden = p.dataset.pane !== t.dataset.pane));
    input.closest('.search').hidden = t.dataset.pane === 'linux';
    filter();
  }));
  input.addEventListener('input', filter);
  filter();
}

// --- Not sure what's wrong: watch the mark check itself ---------------------------------
for (const health of document.querySelectorAll('[data-health]')) {
  const mark = health.querySelector('.mark');
  const play = health.querySelector('[data-health-play]');
  const checks = [...health.querySelectorAll('.checks li')];
  const status = health.querySelector('[data-health-status]');
  const names = checks.map((c) => c.textContent.toLowerCase());
  const run = async () => {
    play.disabled = true;
    checks.forEach((c) => c.classList.remove('ok'));
    const tick = (i) => { checks[i].classList.add('ok'); status.textContent = `Checked ${names[i]}.`; };
    if (calm.matches) checks.forEach((_, i) => tick(i));
    else { status.textContent = 'Checking…'; await repair(mark, tick); }
    status.textContent = 'All four passed. On your PC, the command says what it found and what to do next.';
    play.disabled = false;
  };
  play.addEventListener('click', run);
}

// Small screens show four settings until you ask for all
document.querySelectorAll('[data-knobs-more]').forEach((b) => b.addEventListener('click', () => {
  b.previousElementSibling.classList.add('all');
  b.remove();
}));

// A question linked from the launcher opens
const openAnswer = () => {
  const d = location.hash.length > 1 ? document.getElementById(unhash(location.hash.slice(1))) : null;
  if (d?.matches('details')) d.open = true;
};
addEventListener('hashchange', openAnswer);
openAnswer();

// --- Download: the installer, in the browser -------------------------------------------------
// One question per pane under the installer's step bar (download.astro). Without JavaScript
// every pane stacks (site.css); here the browser's guess pre-answers each question, and the
// Download step shows the one installer that fits
for (const picker of document.querySelectorAll('[data-picker]')) {
  const sets = [...picker.querySelectorAll('.build-set')];
  const notYet = [...picker.querySelectorAll('[data-not-yet]')];
  const panes = [...picker.querySelectorAll('[data-pane]')];
  const chips = [...picker.querySelectorAll('[data-go]')];
  const back = picker.querySelector('[data-back]');
  const next = picker.querySelector('[data-next]');
  const finish = picker.querySelector('[data-finish]');
  const guessLine = picker.querySelector('[data-guess]');
  const graphicsLine = picker.querySelector('[data-graphics-guess]');
  const editionHint = picker.querySelector('[data-edition-hint]');
  const editionPick = picker.querySelector('.edition-pick');
  const risk = picker.querySelector('#experimental');
  let riskWanted = false;
  const byId = (list, id) => list.find((x) => x.id === id);
  const value = (name) => picker.querySelector(`input[name="${name}"]:checked`).value;
  const check = (name, id) => { picker.querySelector(`input[name="${name}"][value="${id}"]`).checked = true; };
  const has = (image, arch) => sets.some((s) => s.dataset.image === image && s.dataset.arch === arch);
  // Every installer a computer could have, over the editions and its graphics
  const images = (m) => EDITIONS.flatMap((e) => (graphicsFor(m).length ? graphicsFor(m) : [null]).map((g) => imageFor(e, m, g)));
  const badge = (input, text, ok) => {
    const b = input.closest('label').querySelector('[data-badge]');
    b.textContent = text;
    b.classList.toggle('ok', ok);
  };
  const machine = () => byId(MACHINES, value('machine'));

  // The steps this computer has: graphics for PCs and bootc systems, the USB stick for
  // anything with an installer (Macs install from macOS, bootc systems switch in place)
  let at = 'machine';
  const route = () => {
    const m = machine();
    return panes.map((p) => p.dataset.pane)
      .filter((id) => (id !== 'graphics' || graphicsFor(m).length > 0) && (id !== 'usb' || (m.arch && !m.asahi)));
  };
  const labelOf = (id) => chips.find((c) => c.dataset.go === id).querySelector('[data-label]').textContent;
  const paint = () => {
    const steps = route();
    if (!steps.includes(at)) at = 'download';
    const i = steps.indexOf(at);
    const bootc = !machine().arch;
    picker.toggleAttribute('data-switch', bootc);
    for (const c of chips) {
      const k = steps.indexOf(c.dataset.go);
      const li = c.closest('li');
      li.hidden = k < 0;
      li.dataset.state = k < i ? 'done' : k === i ? 'now' : 'next';
      if (k === i) c.setAttribute('aria-current', 'step'); else c.removeAttribute('aria-current');
      if (c.dataset.go === 'download') c.querySelector('[data-label]').textContent = bootc ? 'Switch' : 'Download';
    }
    panes.forEach((p) => { p.hidden = p.dataset.pane !== at; });
    back.hidden = i === 0;
    const after = steps[i + 1];
    next.hidden = !after;
    finish.hidden = Boolean(after) || Boolean(machine().asahi);
    // Phones show plain "Next" (site.css hides .to); the step bar names the step there
    if (after) {
      const to = Object.assign(document.createElement('span'), { className: 'to', textContent: `: ${labelOf(after)}` });
      next.querySelector('span').replaceChildren('Next', to);
    }
    // On the Download step the download itself is the main button
    next.classList.toggle('button', at !== 'download');
    next.classList.toggle('ghost', at === 'download');
  };
  // What has no installer yet for what was picked (lib/count.js → Installer Not Ready): once
  // per choice, when the visitor reaches the Download step or changes a choice on it
  let want = null;
  const told = new Set();
  const tell = () => {
    if (!want || told.has(want.key)) return;
    told.add(want.key);
    count('Installer Not Ready', want.meta);
  };
  // Moving between steps: the new pane comes in from the side you're heading to, and takes
  // the focus, so a screen reader reads its question next
  const go = (id, focus = true) => {
    const steps = route();
    if (!steps.includes(id)) return;
    const from = steps.indexOf(at);
    const to = steps.indexOf(id);
    at = id;
    paint();
    if (focus && id === 'download') tell();
    const pane = panes.find((p) => p.dataset.pane === id);
    if (!calm.matches && from !== to) {
      pane.animate([{ opacity: 0, translate: `${to < from ? -36 : 36}px 0`, filter: 'blur(6px)' }, { opacity: 1, translate: '0 0', filter: 'blur(0)' }],
        { duration: 460, easing: 'cubic-bezier(.33,1,.68,1)' });
    }
    if (focus) {
      pane.focus({ preventScroll: true });
      if (picker.getBoundingClientRect().top < 0) picker.scrollIntoView({ block: 'start', behavior: calm.matches ? 'auto' : 'smooth' });
    }
  };

  const show = () => {
    const m = machine();
    const graphics = byId(GRAPHICS, value('graphics'));
    const edition = byId(EDITIONS, value('edition'));
    // What each choice has today, from what the bucket holds right now. With no list (the
    // Worker didn't run, or the bucket is empty) the builds block says why instead
    const known = sets.length > 0;
    for (const input of picker.querySelectorAll('input[name="machine"]')) {
      const o = byId(MACHINES, input.value);
      if (!o.arch) { badge(input, 'Works today', true); continue; }
      const ready = images(o).some((image) => has(image, o.arch));
      badge(input, ready ? 'Installer ready' : o.asahi ? 'Planned' : known ? 'No installer yet' : '', ready);
    }
    for (const input of picker.querySelectorAll('input[name="graphics"]')) {
      const ready = m.arch && EDITIONS.some((e) => has(imageFor(e, m, byId(GRAPHICS, input.value)), m.arch));
      badge(input, ready ? 'Installer ready' : known && m.arch ? 'No installer yet' : '', Boolean(ready));
    }
    for (const input of picker.querySelectorAll('input[name="edition"]')) {
      const e = byId(EDITIONS, input.value);
      const ready = !e.planned || sets.some((s) => imageParts(s.dataset.image).edition === e);
      badge(input, ready ? '' : 'Planned', ready);
    }
    editionHint.textContent = edition.text;
    const image = imageFor(edition, m, graphics);
    const match = m.arch && sets.find((s) => s.dataset.image === image && s.dataset.arch === m.arch);
    // With no list at all, leave the builds block's own text alone
    if (known) sets.forEach((s) => { s.hidden = s !== match; });
    const planned = edition.planned && !sets.some((s) => imageParts(s.dataset.image).edition === edition);
    let reason = null;
    if (!m.arch) reason = planned ? 'edition' : 'bootc';
    else if (!match && known) {
      if (m.asahi) reason = 'mac';
      else if (planned) reason = 'edition';
      else if (m.arch === 'aarch64') reason = 'arm';
      else reason = graphics.nvidia ? 'nvidia' : 'build';
    }
    notYet.forEach((n) => { n.hidden = n.dataset.notYet !== reason; });
    want = reason && reason !== 'bootc' ? {
      key: `${reason} ${image} ${m.arch}`,
      meta: { image, arch: m.arch ?? 'any (bootc)', reason: ['mac', 'edition'].includes(reason) ? 'planned' : 'not built yet' },
    } : null;
    // Beside the Download button one experimental line says enough: the fold with the whole
    // text opens from its link. Steps with no button (bootc, Mac, nothing yet) keep the fold
    risk.hidden = Boolean(match) && !riskWanted;
    // The edition changes nothing on a Mac, or where no edition has an installer yet
    editionPick.hidden = Boolean(m.asahi) || ['arm', 'nvidia', 'build'].includes(reason);
    // Every switch command on the page names the picked image: an edition that has one,
    // with the graphics on PCs and bootc systems (no Mac image to switch to yet)
    const rebase = imageFor(planned ? EDITIONS.find((e) => !e.planned) : edition, { arch: m.arch }, graphics);
    for (const box of document.querySelectorAll('[data-rebase]')) {
      const code = box.querySelector('code');
      code.textContent = code.textContent.replace(/\/oni-blue[a-z-]*:/, `/${rebase}:`);
      box.querySelector('[data-copy]').dataset.copy = code.textContent;
    }
    picker.querySelectorAll('[data-graphics-tag]').forEach((t) => { t.textContent = graphics.tag; });
    paint();
    if (at === 'download' && touched) tell();
    if (match && at === 'download' && !calm.matches) match.animate([{ opacity: 0, translate: '0 10px' }, { opacity: 1, translate: '0 0' }], { duration: 400, easing: 'cubic-bezier(.33,1,.68,1)' });
  };

  // A guess never overrides what you picked yourself
  let touched = false;
  picker.addEventListener('change', (e) => {
    if (!e.target.matches('input[type="radio"]')) return;
    touched = true;
    show();
  });
  chips.forEach((c) => c.addEventListener('click', () => go(c.dataset.go)));
  back.addEventListener('click', () => { const s = route(); go(s[s.indexOf(at) - 1]); });
  next.addEventListener('click', () => { const s = route(); go(s[s.indexOf(at) + 1]); });
  // Clicking a choice picks it and goes on, once its check has shown. The arrow keys only
  // pick (the radio's own click lands on the input, not the tile); Enter goes on
  let onward = 0;
  picker.addEventListener('click', (e) => {
    if (!e.target.closest('.option') || e.target.matches('input')) return;
    clearTimeout(onward);
    onward = setTimeout(() => { if (!next.hidden) next.click(); }, calm.matches ? 0 : 340);
  });
  picker.addEventListener('keydown', (e) => {
    if (e.key !== 'Enter' || !e.target.matches('.option input')) return;
    e.preventDefault();
    if (!next.hidden) next.click();
  });
  for (const name of ['edition', 'graphics']) {
    picker.querySelectorAll(`[data-pick-${name}]`).forEach((b) => b.addEventListener('click', () => {
      check(name, b.getAttribute(`data-pick-${name}`));
      touched = true;
      show();
    }));
  }

  // Checking the download: Windows, Mac and Linux tabs, the visitor's own system first.
  // Without JavaScript all three show, each starting with its system's name
  const tabs = [...picker.querySelectorAll('[data-os]')];
  const osPanels = [...picker.querySelectorAll('[data-os-panel]')];
  const pickOs = (id, focus) => {
    for (const t of tabs) {
      const on = t.dataset.os === id;
      t.setAttribute('aria-selected', String(on));
      t.tabIndex = on ? 0 : -1;
      if (on && focus) t.focus();
    }
    osPanels.forEach((p) => { p.hidden = p.dataset.osPanel !== id; });
  };
  tabs.forEach((t, i) => {
    t.addEventListener('click', () => pickOs(t.dataset.os));
    t.addEventListener('keydown', (e) => {
      const step = { ArrowRight: 1, ArrowLeft: -1, Home: -i, End: tabs.length - 1 - i }[e.key];
      if (step === undefined) return;
      e.preventDefault();
      pickOs(tabs[(i + step + tabs.length) % tabs.length].dataset.os, true);
    });
  });
  const ua = navigator.userAgent;
  pickOs(/Macintosh|Mac OS X/.test(ua) && !/iPhone|iPad/.test(ua) ? 'mac' : /Linux|X11|CrOS/.test(ua) && !/Android/.test(ua) ? 'linux' : 'windows');

  // "What that means" beside the Download button shows the fold, even when the address
  // already ends in #experimental (then no hashchange comes)
  const openRisk = () => { riskWanted = true; risk.hidden = false; risk.open = true; };
  picker.addEventListener('click', (e) => { if (e.target.closest('a[href="#experimental"]')) openRisk(); });

  // A link to a part of the wizard (#usb, #experimental) opens its step
  const toHash = () => {
    const target = location.hash.length > 1 ? document.getElementById(unhash(location.hash.slice(1))) : null;
    const pane = target?.closest('[data-pane]');
    if (!pane || !picker.contains(pane)) return;
    if (target === risk) openRisk();
    go(pane.dataset.pane, false);
    if (target.matches('details')) target.open = true;
    requestAnimationFrame(() => target.scrollIntoView({ block: target === pane ? 'start' : 'center' }));
  };
  addEventListener('hashchange', toHash, { signal: ctl.signal });

  const guessGraphics = () => {
    const raw = webglName();
    const kind = graphicsFromRenderer(raw);
    if (!kind) return;
    const g = byId(GRAPHICS, kind);
    if (g && !touched) check('graphics', g.id);
    // Browsers draw with a laptop's built-in chip, so a laptop with NVIDIA too shows as Intel or AMD
    const hybrid = kind === 'amd-intel' ? ' If this laptop also has an NVIDIA chip, pick NVIDIA: browsers often report only the built-in one.' : '';
    graphicsLine.textContent = g
      ? `Your browser reports ${rendererName(raw)}, so we picked ${g.name}.${hybrid} Installing on a different PC? Pick its graphics. Nothing was sent anywhere.`
      : `Your browser reports ${rendererName(raw)}, an NVIDIA chip. Pick its series below. Nothing was sent anywhere.`;
    graphicsLine.hidden = false;
  };

  // A first guess at this computer, worked out in the browser; nothing is sent anywhere
  (async () => {
    let guess = null;
    let why;
    if (/iPhone|iPad|Android/i.test(ua)) why = 'You’re on a phone or tablet. Pick the computer you’ll install on.';
    else if (/Macintosh|Mac OS X/.test(ua)) { guess = 'mac'; why = 'This looks like a Mac. Not sure which chip it has? Apple menu → About This Mac.'; }
    else {
      const hints = await navigator.userAgentData?.getHighEntropyValues?.(['architecture']).catch(() => null);
      if (ctl.signal.aborted) return;
      if (hints?.architecture === 'arm' || /aarch64|arm64/i.test(ua)) { guess = 'arm'; why = 'This looks like an ARM computer, so we picked ARM.'; }
      else if (/Windows|Linux|X11|CrOS/.test(ua)) { guess = 'pc'; why = 'This looks like a PC with Intel or AMD, so we picked it.'; }
    }
    if (guess && !touched) check('machine', guess);
    if (why) {
      guessLine.textContent = `${why} Your browser worked this out; nothing was sent anywhere.`;
      guessLine.hidden = false;
    }
    if (guess === 'pc') guessGraphics();
    show();
  })();
  show();
  toHash();
  picker.dataset.ready = '';
}

// --- Made for Oni Blue (features): one tool at a time, picked in the sidebar -------------
// Tabs: arrow keys, Home and End move between them, as in DMS Settings. Without JavaScript
// the sidebar stays hidden and every tool shows
const made = document.querySelector('[data-made]');
if (made) {
  const tabs = made.querySelector('.made-tabs');
  const pill = tabs.querySelector('.made-pill');
  const buttons = [...tabs.querySelectorAll('button')];
  const panes = buttons.map((b) => document.getElementById(b.getAttribute('aria-controls')));
  tabs.setAttribute('role', 'tablist');
  tabs.setAttribute('aria-label', 'Made for Oni Blue');
  buttons.forEach((b, i) => {
    b.setAttribute('role', 'tab');
    panes[i].setAttribute('role', 'tabpanel');
    panes[i].setAttribute('aria-labelledby', b.id);
  });
  let at = Math.max(0, panes.findIndex((p) => p.classList.contains('on')));
  const place = () => {
    const b = buttons[at];
    pill.style.cssText = `--x:${b.offsetLeft}px;--y:${b.offsetTop}px;--w:${b.offsetWidth}px;--h:${b.offsetHeight}px`;
  };
  const pick = (i, focus) => {
    at = (i + buttons.length) % buttons.length;
    buttons.forEach((b, j) => { b.setAttribute('aria-selected', String(j === at)); b.tabIndex = j === at ? 0 : -1; });
    panes.forEach((p, j) => p.classList.toggle('on', j === at));
    place();
    // On phones the tabs are a row you swipe: keep the picked one in view
    const b = buttons[at];
    if (tabs.scrollWidth > tabs.clientWidth) {
      const left = b.offsetLeft - (tabs.clientWidth - b.offsetWidth) / 2;
      tabs.scrollTo({ left, behavior: calm.matches ? 'instant' : 'smooth' });
    }
    if (focus) b.focus({ preventScroll: true });
  };
  buttons.forEach((b, i) => b.addEventListener('click', () => pick(i)));
  tabs.addEventListener('keydown', (e) => {
    const i = buttons.indexOf(e.target.closest('button'));
    if (i < 0) return;
    const to = { ArrowDown: i + 1, ArrowRight: i + 1, ArrowUp: i - 1, ArrowLeft: i - 1, Home: 0, End: buttons.length - 1 }[e.key];
    if (to === undefined) return;
    e.preventDefault();
    pick(to, true);
  });
  made.addEventListener('lightbox-show', (e) => {
    const i = panes.indexOf(e.target.closest('.made-pane'));
    if (i >= 0 && i !== at) pick(i);
  });
  const hashed = panes.findIndex((p) => `#${p.id}` === unhash(location.hash));
  pick(hashed >= 0 ? hashed : at);
  // The pill takes its place before it can move, so it never slides in from the corner
  requestAnimationFrame(() => { tabs.dataset.pill = ''; });
  const sized = new ResizeObserver(() => place());
  sized.observe(tabs);
  ctl.signal.addEventListener('abort', () => sized.disconnect());
}

// --- Gaming (features): a row for each kind of graphics; this PC's is picked -------------
// Picking a row puts its image on the command. The guess is asked once the section is near,
// so the page doesn't start WebGL for nothing
const gpu = document.querySelector('[data-gpu]');
if (gpu) {
  const code = gpu.querySelector('.command code');
  const copyButton = gpu.querySelector('.command [data-copy]');
  const pick = (input) => {
    input.checked = true;
    code.textContent = `ujust graphics ${input.value}`;
    copyButton.dataset.copy = code.textContent;
  };
  gpu.addEventListener('change', (e) => { if (e.target.matches('input[name="gpu"]')) pick(e.target); });
  const guess = () => {
    const raw = webglName();
    const kind = graphicsFromRenderer(raw);
    if (!kind) return;
    const g = GRAPHICS.find((x) => x.id === kind);
    const row = g && gpu.querySelector(`[data-gpu-row="${kind}"]`);
    if (row) {
      const tag = document.createElement('b');
      tag.className = 'gpu-here';
      tag.textContent = 'This PC';
      row.querySelector('strong').after(tag);
      // A guess never overrides a row someone picked
      if (!gpu.querySelector('input[name="gpu"]:checked')) pick(row.querySelector('input'));
    }
    // Browsers draw with a laptop's built-in chip, so a laptop with NVIDIA too shows as Intel or AMD
    const hybrid = kind === 'amd-intel' ? ' On a laptop that also has NVIDIA, pick NVIDIA: browsers often report only the built-in chip.' : '';
    const line = gpu.querySelector('.gpu-guess');
    line.textContent = g
      ? `Your browser reports ${rendererName(raw)}.${hybrid} Nothing was sent anywhere.`
      : `Your browser reports ${rendererName(raw)}, an NVIDIA chip. The download page helps you find its series. Nothing was sent anywhere.`;
    line.hidden = false;
  };
  const near = new IntersectionObserver((seen) => {
    if (!seen.some((e) => e.isIntersecting)) return;
    near.disconnect();
    guess();
  }, { rootMargin: '600px 0px' });
  near.observe(gpu);
  ctl.signal.addEventListener('abort', () => near.disconnect());
}

// --- Privacy: count this browser's visits, or not (count.js) ------------------------------
document.querySelectorAll('[data-count-choice]').forEach((box) => countChoice(box, ctl.signal));

// --- Contact form (worker/contact.js) ------------------------------------------------------
// GET /api/contact says whether it's on. Turnstile, the spam check, loads only once someone
// starts writing, so just opening the page talks to nobody else.
for (const form of document.querySelectorAll('[data-contact]')) {
  const box = form.closest('section');
  const status = form.querySelector('[data-status]');
  const send = form.querySelector('button[type="submit"]');
  const check = form.querySelector('[data-check]');
  const hint = form.querySelector('[data-topic-hint]');
  const sent = box.querySelector('[data-sent]');
  const off = box.querySelector('[data-off]');
  let widget = null;
  let token = '';
  let started = null;
  const say = (text, kind = '') => { status.textContent = text; status.dataset.kind = kind; };
  const turnOff = () => { form.hidden = true; sent.hidden = true; off.hidden = false; };
  const config = fetch('/api/contact', { signal: ctl.signal }).then((r) => r.json()).catch(() => ({ on: false }));
  config.then((c) => { if (!ctl.signal.aborted && !c.on) turnOff(); });

  // Cloudflare's script, once per visit: it stays loaded across pages
  const turnstile = () => (window.oniTurnstile ??= new Promise((done, fail) => {
    const s = document.createElement('script');
    s.src = 'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit';
    s.async = true;
    s.onload = () => done(window.turnstile);
    s.onerror = () => { window.oniTurnstile = null; fail(new Error('turnstile')); };
    document.head.append(s);
  }));
  const start = () => (started ??= (async () => {
    const c = await config;
    if (ctl.signal.aborted || !c.on) return;
    check.dataset.loading = '';
    try {
      const ts = await turnstile();
      if (ctl.signal.aborted) return;
      widget = ts.render(check, {
        sitekey: c.siteKey, action: 'contact', size: 'flexible',
        theme: root.dataset.mode === 'light' ? 'light' : 'dark',
        callback: (t) => { token = t; if (status.dataset.kind === 'wait') say(''); },
        'expired-callback': () => { token = ''; },
        'error-callback': () => { token = ''; say('The spam check didn’t load. Reload the page and try again.', 'error'); },
      });
    } catch {
      if (!ctl.signal.aborted) turnOff();
    } finally {
      delete check.dataset.loading;
    }
  })());
  form.addEventListener('focusin', start, { signal: ctl.signal });
  ctl.signal.addEventListener('abort', () => { try { if (widget !== null) window.turnstile?.remove(widget); } catch { /* already gone with its page */ } });

  form.addEventListener('change', (e) => {
    if (e.target.name === 'topic') hint.textContent = e.target.dataset.hint;
  });

  const TROUBLE = {
    invalid: 'Something in the form isn’t right. Check your message and email, then send again.',
    turnstile: 'The spam check didn’t pass. Wait for it to finish, then send again.',
    rate_limited: 'Too many messages at once. Wait a minute, then send again.',
    off: 'The form is off right now. Open an issue on GitHub instead.',
    send_failed: 'The email didn’t go out. Try again in a few minutes.',
  };
  form.addEventListener('submit', async (e) => {
    e.preventDefault();
    if (!form.reportValidity()) return;
    start();
    if (!token) return say('One moment: the spam check is still running. Send again when it’s done.', 'wait');
    send.disabled = true;
    say('Sending…');
    const body = Object.fromEntries(new FormData(form));
    delete body['cf-turnstile-response'];
    body.token = token;
    try {
      const res = await fetch('/api/contact', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body), signal: ctl.signal });
      const out = await res.json().catch(() => ({}));
      if (res.ok && out.ok) {
        count('Contact Form Sent', { topic: body.topic });
        form.reset();
        hint.textContent = form.querySelector('input[name="topic"]:checked')?.dataset.hint ?? '';
        say('');
        form.hidden = true;
        sent.hidden = false;
        sent.focus();
        burst(sent.querySelector('.icon'));
      } else if (out.error === 'off') turnOff();
      else say(TROUBLE[out.error] ?? TROUBLE.send_failed, 'error');
    } catch {
      if (!ctl.signal.aborted) say('That didn’t send. Check your connection, then send again.', 'error');
    } finally {
      send.disabled = false;
      token = '';
      if (widget !== null) window.turnstile?.reset(widget);
    }
  });
  box.querySelector('[data-again]')?.addEventListener('click', () => {
    sent.hidden = true;
    form.hidden = false;
    form.querySelector('textarea').focus();
  });
}
}

// --- Moving between pages: the same document, a new page in it ----------------------------
let ctl = new AbortController();
page(ctl);
// The first page is set up: boot.js's fallback (js-failed) isn't needed
window.oniSite = true;
const decoded = (url) => { const img = new Image(); img.src = url; return img.decode().catch(() => {}); };
const firstWall = (doc) => window.oniWall?.(doc.documentElement.dataset.walls.split(' ')[0], root.dataset.mode);
// The next page's pictures are ready before it takes the screen, so nothing arrives late
document.addEventListener('astro:before-preparation', (e) => {
  const load = e.loader;
  e.loader = async () => {
    await load();
    const waits = [decoded(firstWall(e.newDocument))];
    if (e.newDocument.querySelector('main > .hero')) waits.push(decoded(`/os-walls/anime-sunrise-gorge-${devicePixelRatio > 1 ? 2560 : 1440}.webp`));
    const shot = e.newDocument.querySelector('main img[loading="eager"]');
    if (shot) { const img = new Image(); img.sizes = shot.sizes; img.srcset = shot.srcset; img.src = shot.getAttribute('src'); waits.push(img.decode().catch(() => {})); }
    await Promise.race([Promise.all(waits), new Promise((done) => setTimeout(done, 1500))]);
  };
});
// The new page keeps the look: light or dark, and its wallpaper and frost from the first frame
document.addEventListener('astro:before-swap', (e) => {
  ctl.abort();
  const next = e.newDocument.documentElement;
  next.classList.add('js', 'arrived', 'swapping');
  if (root.dataset.theme) next.dataset.theme = root.dataset.theme;
  next.dataset.mode = root.dataset.mode;
  next.style.setProperty('--wall', `url(${firstWall(e.newDocument)})`);
});
document.addEventListener('astro:after-swap', () => { ctl = new AbortController(); page(ctl); });
document.addEventListener('astro:page-load', () => requestAnimationFrame(() => root.classList.remove('swapping')));
