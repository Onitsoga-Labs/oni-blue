// Everything on the site you can press. Each part does nothing on pages without it.
const calm = matchMedia('(prefers-reduced-motion: reduce)');
document.documentElement.classList.add('js');

const icon = (d) => `<svg viewBox="0 0 256 256" fill="currentColor" aria-hidden="true"><path d="${d}"/></svg>`;
const X = icon('M205.7 194.3a8 8 0 0 1-11.4 11.4L128 139.3l-66.3 66.4a8 8 0 0 1-11.4-11.4l66.4-66.3-66.4-66.3a8 8 0 0 1 11.4-11.4l66.3 66.4 66.3-66.4a8 8 0 0 1 11.4 11.4L139.3 128Z');
const LEFT = icon('M165.7 202.3a8 8 0 0 1-11.4 11.4l-80-80a8 8 0 0 1 0-11.4l80-80a8 8 0 0 1 11.4 11.4L91.3 128Z');
const RIGHT = icon('M181.7 133.7l-80 80a8 8 0 0 1-11.4-11.4l74.4-74.3-74.4-74.3a8 8 0 0 1 11.4-11.4l80 80a8 8 0 0 1 0 11.4Z');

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

// --- Copy buttons ------------------------------------------------------------------
for (const button of document.querySelectorAll('[data-copy]')) {
  const text = button.querySelector('span') ?? button;
  button.addEventListener('click', async () => {
    const label = text.textContent;
    try {
      await navigator.clipboard.writeText(button.dataset.copy);
      text.textContent = 'Copied';
      button.classList.add('copied');
      burst(button);
    } catch {
      text.textContent = 'Select and copy';
    }
    setTimeout(() => { text.textContent = label; button.classList.remove('copied'); }, 2000);
  });
}

// --- Small-screen menu ---------------------------------------------------------------
const menu = document.querySelector('.menu');
menu?.addEventListener('click', () => {
  const open = menu.closest('.bar').classList.toggle('open');
  menu.setAttribute('aria-expanded', String(open));
});

// --- Arrive as you reach it -----------------------------------------------------------
const seen = new IntersectionObserver((entries) => {
  for (const e of entries) if (e.isIntersecting) { e.target.classList.add('in'); seen.unobserve(e.target); }
}, { rootMargin: '0px 0px -12% 0px' });
document.querySelectorAll('.reveal').forEach((el) => {
  if (el.matches('.cascade, .draw')) {
    el.querySelectorAll(':scope > li, :scope > div, .map > li').forEach((c, i) => c.style.setProperty('--n', Math.min(i, 14)));
  }
  seen.observe(el);
});

// --- The mark's motion (branding/BRAND.md → Motion) -----------------------------------
// Flat shapes only: things turn, move and change color, nothing fades. Anything that
// stops lands with a comet on top (a multiple of 120°). With less motion, the still mark.
const EASE = {
  inout: 'cubic-bezier(.65,0,.35,1)', sine: 'cubic-bezier(.37,0,.63,1)', in: 'cubic-bezier(.32,0,.67,0)',
  out: 'cubic-bezier(.33,1,.68,1)', long: 'cubic-bezier(.16,1,.3,1)', back: 'cubic-bezier(.34,1.56,.64,1)',
};
const tokenColor = (name) => getComputedStyle(document.documentElement).getPropertyValue(name).trim();
const parts = (m) => ({
  comets: m.querySelector('.comets'), orbit: m.querySelector('.orbit'), core: m.querySelector('.core'),
  dots: [...m.querySelectorAll('.dot')], rings: [...m.querySelectorAll('.ring')],
});
const settle = (anim) => anim.finished.then(() => { anim.commitStyles?.(); anim.cancel(); }).catch(() => {});
// A dot fades lit (sine, 0.12 s) and back, in the accent; the first dot is the top-right one
const lightDot = (dot, delay, hold = 380) => dot.animate(
  [{ fill: tokenColor('--mark-ring') }, { fill: tokenColor('--accent'), offset: 0.2 }, { fill: tokenColor('--accent'), offset: 0.8 }, { fill: tokenColor('--mark-ring') }],
  { duration: hold + 240, delay, easing: EASE.sine },
);
const pulse = (core, delay = 0) => core.animate([{ transform: 'scale(1)' }, { transform: 'scale(1.08)' }, { transform: 'scale(1)' }], { duration: 420, delay, easing: EASE.sine });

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
  dots.forEach((d, i) => {
    d.animate([{ transform: 'scale(1)' }, { transform: 'scale(1.4)' }, { transform: 'scale(1)' }], { duration: 360, delay: 1700 + i * 90, easing: EASE.back });
    lightDot(d, 1700 + i * 90, 520);
  });
  pulse(core, 3900);
}

// Update step (120° clockwise) and rollback (120° back, slower and softer), each with a
// small settle; the top-right dot lights and the center pulses once
function step(m, from, by) {
  const { comets, core, dots } = parts(m);
  const back = by < 0;
  settle(comets.animate([
    { transform: `rotate(${from}deg)`, easing: back ? EASE.sine : EASE.inout },
    { transform: `rotate(${from + by + (back ? -4 : 5)}deg)`, offset: back ? 0.74 : 0.68, easing: EASE.sine },
    { transform: `rotate(${from + by}deg)` },
  ], { duration: back ? 1800 : 1500, fill: 'forwards' }));
  lightDot(dots[0], back ? 1300 : 1000);
  pulse(core, back ? 1300 : 1000);
}

// Self-repair: the comets stop and draw in, the dots light one by one as each check
// passes, then the comets fly back out and carry on
function repair(m, onCheck) {
  const { comets, orbit, dots } = parts(m);
  comets.style.animationPlayState = 'paused';
  orbit.animate([{ transform: 'scale(1)' }, { transform: 'scale(0.62)' }], { duration: 600, easing: EASE.inout, fill: 'forwards' });
  const lit = dots.map((d, i) => {
    setTimeout(() => onCheck(i), 850 + i * 520);
    return d.animate([{ fill: tokenColor('--mark-ring') }, { fill: tokenColor('--accent') }], { duration: 120, delay: 850 + i * 520, easing: EASE.sine, fill: 'forwards' });
  });
  return new Promise((done) => setTimeout(() => {
    orbit.getAnimations().forEach((a) => a.cancel());
    orbit.animate([{ transform: 'scale(0.62)' }, { transform: 'scale(1)' }], { duration: 700, easing: EASE.back });
    comets.style.animationPlayState = '';
    setTimeout(() => { lit.forEach((a) => a.cancel()); done(); }, 900);
  }, 3000));
}

if (!calm.matches) {
  document.querySelectorAll('.mark.boot').forEach(boot);
  const once = new IntersectionObserver((entries) => {
    for (const e of entries) if (e.isIntersecting) { once.unobserve(e.target); spinup(e.target); }
  }, { threshold: 0.6 });
  document.querySelectorAll('.mark.spinup').forEach((m) => once.observe(m));
}

// Cycle while something loads: the guide's frame
for (const frame of document.querySelectorAll('.guide-frame[data-loading]')) {
  frame.querySelector('iframe').addEventListener('load', () => frame.removeAttribute('data-loading'));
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

// --- Three versions: update turns the fire 120° clockwise, rollback turns it back -----
for (const dial of document.querySelectorAll('[data-dial]')) {
  const box = dial.closest('.versions');
  const mark = dial.querySelector('.mark');
  const comets = mark.querySelector('.comets');
  const status = box.querySelector('[data-dial-status]');
  let turn = 0, behind = 1; // versions you could still roll back to, in this demo
  const turnTo = (deg) => {
    const from = turn;
    turn += deg;
    comets.getAnimations().forEach((a) => a.finish());
    if (calm.matches) comets.style.transform = `rotate(${turn}deg)`;
    else step(mark, from, deg);
  };
  // It arrives with one update step: "next" turning up into "now"
  if (!calm.matches) {
    comets.style.transform = 'rotate(-120deg)';
    const arrive = new IntersectionObserver(([e]) => { if (e.isIntersecting) { arrive.disconnect(); step(mark, -120, 120); } }, { threshold: 0.5 });
    arrive.observe(mark);
  }
  box.querySelector('[data-update]').addEventListener('click', (e) => {
    turnTo(120);
    behind += 1;
    burst(e.currentTarget);
    status.textContent = 'Updated. Next moved to the top and became Now. The version you came from is Before, one restart away.';
  });
  box.querySelector('[data-rollback]').addEventListener('click', () => {
    if (!behind) { status.textContent = 'This demo has nothing older left. On a real PC, every dated build stays available.'; return; }
    turnTo(-120);
    behind -= 1;
    status.textContent = 'Rolled back. Before is on top again. Nothing in your home folder changed.';
  });
}

// --- Where did everything go: pick where you come from, then search ---------------------
for (const finder of document.querySelectorAll('[data-finder]')) {
  const tabs = [...finder.querySelectorAll('.seg button')];
  const panes = [...finder.querySelectorAll('.map[data-pane], .linux[data-pane]')];
  const input = finder.querySelector('input');
  const empty = finder.querySelector('.map-empty');
  const more = finder.querySelector('[data-more]');
  const FEW = 8;
  let all = false;
  const filter = () => {
    const q = input.value.trim().toLowerCase();
    const pane = panes.find((p) => !p.hidden);
    const rows = pane.matches('.map') ? [...pane.querySelectorAll(':scope > li')] : [];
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

// --- Make it yours: the desktop takes its colors from the wallpaper -------------------------
const hsl = (r, g, b) => {
  r /= 255; g /= 255; b /= 255;
  const max = Math.max(r, g, b), min = Math.min(r, g, b), l = (max + min) / 2, d = max - min;
  if (!d) return [0, 0, l];
  const s = d / (1 - Math.abs(2 * l - 1));
  const h = max === r ? ((g - b) / d) % 6 : max === g ? (b - r) / d + 2 : (r - g) / d + 4;
  return [(h * 60 + 360) % 360, s, l];
};
for (const play of document.querySelectorAll('[data-play]')) {
  const wall = play.querySelector('.wall');
  const walls = [...play.querySelectorAll('[data-wall]')];
  const modes = [...play.querySelectorAll('.seg [data-mode]')];
  const range = play.querySelector('[data-opacity]');
  const out = play.querySelector('[data-opacity-out]');
  const hex = play.querySelector('[data-hex]');
  const canvas = document.createElement('canvas');
  canvas.width = 64; canvas.height = 36;
  const g = canvas.getContext('2d', { willReadFrequently: true });
  const hues = new Map();
  // The wallpaper's most colorful hue: where a palette like DMS's starts
  const hueOf = async (url) => {
    if (hues.has(url)) return hues.get(url);
    const img = new Image();
    img.src = url;
    await img.decode();
    g.drawImage(img, 0, 0, 64, 36);
    const px = g.getImageData(0, 0, 64, 36).data;
    const bins = new Array(36).fill(0);
    for (let i = 0; i < px.length; i += 4) {
      const [h, s, l] = hsl(px[i], px[i + 1], px[i + 2]);
      if (s > 0.25 && l > 0.12 && l < 0.92) bins[Math.floor(h / 10)] += s;
    }
    const top = bins.indexOf(Math.max(...bins));
    const hue = bins[top] ? top * 10 + 5 : 220;
    hues.set(url, hue);
    return hue;
  };
  const toHex = (css) => { g.fillStyle = css; return g.fillStyle.toUpperCase(); };
  let name = walls[0].dataset.wall;
  let mode = matchMedia('(prefers-color-scheme: light)').matches ? 'light' : 'dark';
  let turn = 0;
  const paint = async () => {
    const mine = ++turn;
    const pick = walls.find((w) => w.dataset.wall === name);
    const url = pick.dataset[mode];
    walls.forEach((w) => { w.setAttribute('aria-pressed', String(w === pick)); w.querySelector('img').src = w.dataset[mode]; });
    modes.forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.mode === mode)));
    const h = await hueOf(url).catch(() => 220);
    if (mine !== turn) return;
    const dark = mode === 'dark';
    const set = {
      '--m-accent': dark ? `hsl(${h} 80% 72%)` : `hsl(${h} 70% 40%)`,
      '--m-surface': dark ? `hsl(${h} 28% 12%)` : `hsl(${h} 35% 96%)`,
      '--m-container': dark ? `hsl(${h} 38% 24%)` : `hsl(${h} 60% 87%)`,
      '--m-text': dark ? `hsl(${h} 30% 93%)` : `hsl(${h} 40% 12%)`,
      '--m-muted': dark ? `hsl(${h} 15% 68%)` : `hsl(${h} 15% 38%)`,
    };
    for (const [k, v] of Object.entries(set)) play.style.setProperty(k, v);
    if (wall.getAttribute('src') !== url) {
      wall.src = url;
      if (!calm.matches) wall.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 450, easing: EASE.out });
    }
    hex.textContent = toHex(set['--m-accent']);
  };
  walls.forEach((w) => w.addEventListener('click', () => { name = w.dataset.wall; paint(); }));
  modes.forEach((b) => b.addEventListener('click', () => { mode = b.dataset.mode; paint(); }));
  range.addEventListener('input', () => { play.style.setProperty('--m-alpha', `${range.value}%`); out.textContent = `${range.value}%`; });
  paint();
}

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
