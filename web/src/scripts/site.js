// Everything on the site you can press. Each part does nothing on pages without it.
// public/boot.js runs first, in <head>: it sets the look (window.oniLook) and html.js.
const calm = matchMedia('(prefers-reduced-motion: reduce)');
const hover = matchMedia('(hover: hover) and (pointer: fine)');
const root = document.documentElement;
root.classList.add('js');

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

// --- The look: wallpaper, light or dark, window opacity and frost (quick settings) ----
let look = window.oniLook?.(null, true);
const qs = document.getElementById('qs');
const fill = (range) => range.style.setProperty('--fill', `${((range.value - range.min) / (range.max - range.min)) * 100}%`);
function syncQs() {
  if (!qs || !look) return;
  const pick = (name, value) => { const input = qs.querySelector(`input[name="${name}"][value="${value}"]`); if (input) input.checked = true; };
  pick('qs-mode', look.pinnedMode ?? 'auto');
  pick('qs-wall', look.pinnedWall ?? '');
  for (const range of qs.querySelectorAll('[data-look]')) {
    const alpha = range.dataset.look === 'alpha';
    range.value = alpha ? look.alpha : (look.frost ?? 24);
    qs.querySelector(`[data-out="${range.dataset.look}"]`).textContent = alpha ? `${range.value}%` : range.value;
    fill(range);
  }
}
// A new wallpaper or mode fades in once its picture is ready, the whole page at once
async function setLook(change) {
  if (!window.oniLook) return;
  const next = window.oniLook(change, true);
  if (next.url !== look?.url) {
    const img = new Image();
    img.src = next.url;
    await img.decode().catch(() => {});
  }
  const changed = next.url !== look?.url || next.mode !== look?.mode;
  const apply = () => { look = window.oniLook(change); syncQs(); };
  if (changed && document.startViewTransition && !calm.matches) document.startViewTransition(apply);
  else apply();
}
if (qs) {
  qs.addEventListener('change', (e) => {
    const t = e.target;
    if (t.name === 'qs-mode') setLook({ mode: t.value === 'auto' ? null : t.value });
    if (t.name === 'qs-wall') setLook({ wall: t.value || null });
  });
  qs.addEventListener('input', (e) => {
    const t = e.target;
    if (!t.dataset.look) return;
    const value = Number(t.value);
    const isDefault = t.dataset.look === 'alpha' ? value === Number(root.dataset.alpha) : value === 24;
    look = window.oniLook({ [t.dataset.look]: isDefault ? null : value });
    syncQs();
  });
  qs.querySelector('[data-look-reset]').addEventListener('click', () => setLook({ mode: null, wall: null, alpha: null, frost: null }));
  syncQs();
}
// Like the desktop: the system's light or dark, and the next wallpaper when its time comes
matchMedia('(prefers-color-scheme: light)').addEventListener('change', () => setLook());
setInterval(() => { if (window.oniLook && window.oniLook(null, true).url !== look?.url) setLook(); }, 60_000);

// --- The bar's clock ------------------------------------------------------------------
const clock = document.querySelector('[data-clock]');
if (clock) {
  const day = new Intl.DateTimeFormat(undefined, { weekday: 'short', day: 'numeric', month: 'short' });
  const time = new Intl.DateTimeFormat(undefined, { hour: 'numeric', minute: '2-digit' });
  const tick = () => {
    const now = new Date();
    clock.textContent = `${day.format(now)} · ${time.format(now)}`;
    clock.dateTime = now.toISOString();
    setTimeout(tick, 60_000 - (now.getSeconds() * 1000 + now.getMilliseconds()) + 50);
  };
  tick();
}

// --- Workspaces: the bar shows where on the page you are --------------------------------
function spy(links, idOf) {
  const targets = links.map((a) => document.getElementById(idOf(a))).filter(Boolean);
  if (!targets.length) return;
  const update = () => {
    const line = innerHeight * 0.38;
    let current = targets[0].id;
    for (const t of targets) if (t.getBoundingClientRect().top <= line) current = t.id;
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
spy([...document.querySelectorAll('.spaces a')], (a) => a.dataset.space);
spy([...document.querySelectorAll('.toc a')], (a) => decodeURIComponent(a.hash.slice(1)));

// --- Focus follows the mouse, as in Hyprland; on touch, the window in the middle -------
const focus = (win) => {
  document.querySelectorAll('.win.focused').forEach((w) => { if (w !== win) w.classList.remove('focused'); });
  win?.classList.add('focused');
};
if (hover.matches) {
  document.addEventListener('pointerover', (e) => focus(e.target.closest?.('.win')));
  document.addEventListener('focusin', (e) => focus(e.target.closest?.('.win')));
} else {
  const wins = [...document.querySelectorAll('main .win')];
  const update = () => {
    const mid = innerHeight / 2;
    focus(wins.find((w) => { const r = w.getBoundingClientRect(); return r.top < mid && r.bottom > mid; }));
  };
  addEventListener('scroll', frame(update), { passive: true });
  update();
}

// --- The dock: magnifies under the pointer, steps aside while you read -----------------
const dock = document.querySelector('.dock');
if (dock) {
  const items = [...dock.querySelectorAll('.dock-item')];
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
    });
    dock.addEventListener('pointerleave', () => items.forEach((item) => item.style.setProperty('--s', 1)));
  }
  let lastY = scrollY;
  const away = frame(() => {
    const y = scrollY;
    const nearEnd = y + innerHeight > document.documentElement.scrollHeight - 160;
    const busy = dock.matches(':focus-within, :hover') || document.querySelector('.pop:popover-open');
    if (busy || nearEnd || y < 240 || y < lastY - 6) dock.classList.remove('away');
    else if (y > lastY + 6) dock.classList.add('away');
    lastY = y;
  });
  addEventListener('scroll', away, { passive: true });
  dock.addEventListener('focusin', () => dock.classList.remove('away'));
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
    if (item.url) {
      launcher.close();
      location.href = item.url;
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
  document.addEventListener('keydown', (e) => {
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
document.querySelectorAll('.reveal').forEach((el) => {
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
  document.querySelectorAll('.map[data-scenario="boot"] .mark').forEach(boot);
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

// --- Lightbox: every .zoom picture opens big; arrows walk its group --------------------
const zooms = [...document.querySelectorAll('a.zoom')];
if (zooms.length) {
  const box = document.createElement('dialog');
  box.className = 'lightbox';
  box.setAttribute('aria-label', 'Picture');
  box.innerHTML = `<figure><img alt=""><figcaption></figcaption></figure>
    <button type="button" class="close" aria-label="Close">${X}</button>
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
  const show = (i) => {
    at = (i + group.length) % group.length;
    const a = group[at];
    box.setAttribute('data-loading', '');
    img.src = a.href;
    img.alt = a.querySelector('img')?.alt ?? '';
    cap.innerHTML = a.dataset.caption ?? '';
    const shown = img.src;
    img.decode().catch(() => {}).then(() => {
      if (img.src !== shown) return;
      box.removeAttribute('data-loading');
      if (!calm.matches) img.animate([{ opacity: 0, scale: 0.96 }, { opacity: 1, scale: 1 }], { duration: 380, easing: 'cubic-bezier(.05,.7,.1,1)' });
    });
  };
  for (const a of zooms) {
    a.addEventListener('click', (e) => {
      e.preventDefault();
      group = a.dataset.group ? zooms.filter((z) => z.dataset.group === a.dataset.group) : [a];
      box.toggleAttribute('data-single', group.length < 2);
      show(group.indexOf(a));
      box.showModal();
    });
  }
  box.querySelector('.close').addEventListener('click', () => box.close());
  box.querySelector('.prev').addEventListener('click', () => show(at - 1));
  box.querySelector('.next').addEventListener('click', () => show(at + 1));
  // A click anywhere but the picture itself, a button or a link closes it
  box.addEventListener('click', (e) => { if (!e.target.closest('img, button, a')) box.close(); });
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
  document.addEventListener('click', (e) => { if (open && !e.target.closest?.('.chips')) close(); });
  document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && open) close(); });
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
  const d = location.hash.length > 1 && document.getElementById(decodeURIComponent(location.hash.slice(1)));
  if (d?.matches('details')) d.open = true;
};
addEventListener('hashchange', openAnswer);
openAnswer();

// --- Download: pick your computer and edition, see the right file -------------------------
for (const picker of document.querySelectorAll('[data-picker]')) {
  const choices = JSON.parse(picker.dataset.choices);
  const sets = [...document.querySelectorAll('.build-set')];
  const notYet = [...document.querySelectorAll('[data-not-yet]')];
  const editions = picker.querySelector('[data-editions]');
  const guessLine = picker.querySelector('[data-guess]');
  const has = (c) => sets.some((s) => s.dataset.image === c.image && s.dataset.arch === c.arch);
  const value = (name) => picker.querySelector(`input[name="${name}"]:checked`).value;
  const badge = (input, text, ok) => {
    const b = input.closest('.option').querySelector('[data-badge]');
    b.textContent = text;
    b.classList.toggle('ok', ok);
  };
  const show = () => {
    const machine = value('machine');
    const edition = value('edition');
    // What each choice has today, from what the bucket holds right now
    for (const input of picker.querySelectorAll('input[name="machine"]')) {
      if (input.value === 'bootc') { badge(input, 'Works today', true); continue; }
      const ready = choices.some((c) => c.machine === input.value && has(c));
      badge(input, ready ? 'Installer ready' : input.value === 'mac' ? 'Planned' : 'No installer yet', ready);
    }
    for (const input of picker.querySelectorAll('input[name="edition"]')) {
      const ready = choices.some((c) => c.edition === input.value && has(c));
      badge(input, ready ? 'Available' : 'Planned', ready);
    }
    editions.hidden = machine === 'bootc';
    const pick = choices.find((c) => c.machine === machine && c.edition === edition);
    const match = pick && sets.find((s) => s.dataset.image === pick.image && s.dataset.arch === pick.arch);
    // With no list at all (the Worker didn't run), leave its fallback text alone
    if (sets.length) sets.forEach((s) => { s.hidden = s !== match; });
    let reason = null;
    if (machine === 'bootc') reason = 'bootc';
    else if (!match && sets.length) {
      if (machine === 'mac') reason = 'mac';
      else if (!choices.some((c) => c.edition === edition && has(c))) reason = 'edition';
      else reason = 'arm';
    }
    notYet.forEach((n) => { n.hidden = n.dataset.notYet !== reason; });
    if (match && !calm.matches) match.animate([{ opacity: 0, translate: '0 10px' }, { opacity: 1, translate: '0 0' }], { duration: 400, easing: 'cubic-bezier(.33,1,.68,1)' });
  };
  picker.addEventListener('change', show);
  document.querySelectorAll('[data-pick-edition]').forEach((b) => b.addEventListener('click', () => {
    picker.querySelector(`input[name="edition"][value="${b.dataset.pickEdition}"]`).checked = true;
    show();
  }));

  // A first guess at this computer, worked out in the browser; nothing is sent anywhere
  (async () => {
    const ua = navigator.userAgent;
    let machine = null;
    let why;
    if (/iPhone|iPad|Android/i.test(ua)) why = 'You’re on a phone or tablet. Pick the computer you’ll install on.';
    else if (/Macintosh|Mac OS X/.test(ua)) { machine = 'mac'; why = 'This looks like a Mac. Not sure which chip it has? Apple menu → About This Mac.'; }
    else {
      const hints = await navigator.userAgentData?.getHighEntropyValues?.(['architecture']).catch(() => null);
      if (hints?.architecture === 'arm' || /aarch64|arm64/i.test(ua)) { machine = 'arm'; why = 'This looks like an ARM computer.'; }
      else if (/Windows|Linux|X11|CrOS/.test(ua)) { machine = 'pc'; why = 'This looks like a PC with Intel or AMD.'; }
    }
    if (machine) picker.querySelector(`input[name="machine"][value="${machine}"]`).checked = true;
    if (why) {
      guessLine.textContent = `${why} Your browser worked this out; nothing was sent anywhere.`;
      guessLine.hidden = false;
    }
    show();
  })();
  show();
}
