// Each page's link preview picture (og:image), drawn at build time by pages/og/[card].jpg.js.
// 1200 x 630 is the size Facebook, LinkedIn, X, Slack, Discord and WhatsApp all show
// without cropping. The picture is the page as a visitor sees it: one of the page's
// wallpapers, a frosted window like the site's (DESIGN.md), the logo, and the page's own
// headline and lead. Text is drawn as outlines from the site's fonts with opentype.js, so
// it looks the same on any build machine, with or without fonts installed.
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import opentype from 'opentype.js';
import sharp from 'sharp';
import { capitals } from './caps.js';
import { iconBody } from './icons.js';
import { ROOT, WINDOW_OPACITY } from './os.js';
import { SWITCH } from './switch.js';
import { wallsFor } from './walls.js';

export const OG_WIDTH = 1200;
export const OG_HEIGHT = 630;

/** One card per page: its address, its h1 with the accent phrase in *stars* (as the page
 *  colors it) and its lead. test/og.test.js checks each title against the built page's h1,
 *  and that every page has a card. */
export const CARDS = {
  home: { path: '/', title: 'A calm, beautiful Linux that *just works.*', lead: 'A finished Hyprland desktop on Fedora Silverblue. Every update can be rolled back.' },
  features: { path: '/features/', title: 'What comes with *Oni Blue*', lead: 'All of this is set up on the first start. There’s nothing to wire together yourself.' },
  download: { path: '/download/', title: 'Download *Oni Blue*', lead: 'Pick your computer and graphics, and get the right installer for it, with its checksum.' },
  guide: { path: '/guide/', title: 'Welcome to *Oni Blue*', lead: 'This is the same guide that opens at your first login, running in your browser.' },
  ...Object.fromEntries(SWITCH.map((s) => [`switch-${s.from}`, { path: `/switch/${s.from}/`, title: s.heading, lead: s.cardLead ?? s.lead }])),
  board: { path: '/board/', title: 'What we’re *working on*', lead: 'Every change to Oni Blue starts as a card on this board, live as it happens.' },
  contact: { path: '/contact/', title: 'Write to us', lead: 'Ask a question, share an idea or tell us what went wrong. Your message goes to the people who make Oni Blue.' },
  privacy: { path: '/privacy/', title: 'What this site *counts*', lead: 'We count visits with Pirsch, without cookies. Nothing in the count says who you are.' },
};

/** The card a page shares (pages without one, like the 404, share the home page's) */
export function ogFor(path) {
  const name = Object.keys(CARDS).find((k) => CARDS[k].path === path) ?? 'home';
  const { title, lead } = CARDS[name];
  const heading = title.replaceAll('*', '');
  return { src: `/og/${name}.jpg`, alt: capitals(`${heading}${/[.!?]$/.test(heading) ? '' : '.'} ${lead}`) };
}

// The window, as the site draws one: the panel at the OS's window opacity over the
// wallpaper blurred and saturated (--glass), a 1 px edge (--edge), the xl radius
const WIN = { x: 56, y: 56, w: OG_WIDTH - 112, h: OG_HEIGHT - 112, r: 21 };
const PAD = 64;
const INNER = WIN.w - PAD * 2;

const fileFont = (file) => {
  const b = readFileSync(file);
  return opentype.parse(b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength));
};
let kit;
function load() {
  if (kit) return kit;
  const css = readFileSync(join(ROOT, 'web/src/styles/os-tokens.css'), 'utf8').split('@media')[0];
  const token = (name) => css.match(new RegExp(`--${name}:\\s*(#[0-9A-Fa-f]{6})\\b`))?.[1]
    ?? (() => { throw new Error(`og.js: --${name} is not a color in os-tokens.css`); })();
  const plex = (w) => fileFont(join(ROOT, `web/node_modules/@fontsource/ibm-plex-sans/files/ibm-plex-sans-latin-${w}-normal.woff`));
  const mark = readFileSync(join(ROOT, 'branding/wordmark/oni-blue-wordmark-on-dark.svg'), 'utf8').replace(/<title>[^<]*<\/title>/, '');
  kit = {
    color: { panel: token('panel'), text: token('cream'), muted: token('mist'), accent: token('onibi'), ink: token('night') },
    light: plex(300), regular: plex(400), medium: plex(500),
    // The name, set in its own font as on the page (fonts.css: oni-name)
    name: fileFont(join(ROOT, 'web/public/os-fonts/OutfitName.ttf')),
    mark, markSize: mark.match(/viewBox="0 0 ([\d.]+) ([\d.]+)"/).slice(1).map(Number),
  };
  return kit;
}

/** Runs of text in one style each. *Stars* mark the accent phrase; the name gets its font. */
function runs(text, font, fill, accent) {
  const out = [];
  text.split('*').forEach((part, i) => {
    capitals(part).split(/(ONI BLUE)/).forEach((bit) => {
      if (!bit) return;
      const name = bit === 'ONI BLUE';
      out.push({ text: bit, font: name ? kit.name : font, track: name ? 0.02 : 0, fill: i % 2 ? accent : fill });
    });
  });
  return out;
}

// Glyphs are placed one by one with the font's kerning. opentype.js's own shaping stops on
// a substitution table in Plex, and a line of Latin text needs none of it.
function glyphs(run, text) {
  return [...text].map((c) => {
    const g = run.font.charToGlyph(c);
    if (g.index === 0 && !/\s/.test(c)) throw new Error(`og.js: no glyph for "${c}" in the card font`);
    return g;
  });
}
function place(run, text, size, x, y) {
  const scale = size / run.font.unitsPerEm;
  const gs = glyphs(run, text);
  let d = '';
  gs.forEach((g, i) => {
    if (y !== undefined) d += g.getPath(x, y, size).toPathData(1);
    x += g.advanceWidth * scale + run.track * size;
    if (gs[i + 1]) x += run.font.getKerningValue(g, gs[i + 1]) * scale;
  });
  return { x, d };
}
const advance = (run, text, size) => place(run, text, size, 0).x;

/** Greedy word wrap over styled runs; a run's words keep its style. */
function wrap(parts, size, width) {
  const words = parts.flatMap((r) => r.text.split(/(?<= )/).map((t) => ({ ...r, text: t })));
  const lines = [[]];
  let used = 0;
  for (const w of words) {
    const wide = advance(w, w.text.trimEnd(), size);
    if (used && used + wide > width) { lines.push([]); used = 0; }
    lines.at(-1).push(w);
    used += advance(w, w.text, size);
  }
  return lines;
}

/** Wrapped as evenly as the same number of lines allows, so no word sits alone */
function balance(parts, size, width) {
  const count = wrap(parts, size, width).length;
  let lo = 0, hi = width;
  while (hi - lo > 1) {
    const mid = (lo + hi) / 2;
    if (wrap(parts, size, mid).length === count) hi = mid; else lo = mid;
  }
  return wrap(parts, size, hi);
}

function draw(lines, size, x, y, step) {
  return lines.map((line, i) => {
    let at = x;
    return line.map((w) => {
      const { x: next, d } = place(w, w.text, size, at, y + i * step);
      at = next;
      return `<path fill="${w.fill}" d="${d}"/>`;
    }).join('');
  }).join('');
}

/** The card as a JPEG */
export async function card(name) {
  const c = CARDS[name];
  if (!c) throw new Error(`og.js: no card "${name}"`);
  const { color, light, regular, medium, mark, markSize } = load();

  const left = WIN.x + PAD;
  const markH = 56;
  const markW = markH * markSize[0] / markSize[1];

  // The bar's Download button, top right, as on every page of the site
  const label = runs('Download', medium, color.ink, color.ink);
  const bh = 60, icon = 28, labelSize = 28;
  const bw = 26 + icon + 10 + advance(label[0], 'Download', labelSize) + 28;
  const bx = WIN.x + WIN.w - PAD - bw, by = WIN.y + PAD + (markH - bh) / 2;
  const button = `<rect x="${bx}" y="${by}" width="${bw}" height="${bh}" rx="${bh / 2}" fill="${color.accent}"/>
    <svg x="${bx + 26}" y="${by + (bh - icon) / 2}" width="${icon}" height="${icon}" viewBox="0 0 256 256" fill="${color.ink}">${iconBody('download-simple')}</svg>
    ${draw([label], labelSize, bx + 26 + icon + 10, by + bh / 2 + labelSize * 0.36, 0)}`;

  // The headline and lead, centered under the top row: the headline as big as fits in two
  // lines and in the window, the lead in at most two
  const leadSize = 34, leadStep = leadSize * 1.4, gap = 26;
  const lead = balance(runs(c.lead, regular, color.muted, color.accent), leadSize, INNER);
  if (lead.length > 2) throw new Error(`og.js: the "${name}" lead needs more than two lines`);
  const room = [WIN.y + PAD + markH + 44, WIN.y + WIN.h - PAD];
  const fits = (s) => {
    const lines = wrap(runs(c.title, light, color.text, color.accent), s, INNER).length;
    return lines <= 2 && lines * s * 1.1 + gap + lead.length * leadStep <= room[1] - room[0];
  };
  const size = [84, 78, 72, 66, 60].find(fits);
  if (!size) throw new Error(`og.js: the "${name}" title doesn't fit in two lines`);
  const title = balance(runs(c.title, light, color.text, color.accent), size, INNER);
  const titleStep = size * 1.1;
  const block = title.length * titleStep + gap + lead.length * leadStep;
  const top = room[0] + (room[1] - room[0] - block) / 2;
  const titleY = top + size * 0.9;
  const leadY = top + title.length * titleStep + gap + leadSize * 0.95;

  const overlay = `<svg xmlns="http://www.w3.org/2000/svg" width="${OG_WIDTH}" height="${OG_HEIGHT}">
    <rect x="${WIN.x}" y="${WIN.y}" width="${WIN.w}" height="${WIN.h}" rx="${WIN.r}" fill="${color.panel}" fill-opacity="${WINDOW_OPACITY / 100}"/>
    <rect x="${WIN.x + 0.5}" y="${WIN.y + 0.5}" width="${WIN.w - 1}" height="${WIN.h - 1}" rx="${WIN.r}" fill="none" stroke="${color.text}" stroke-opacity=".13"/>
    ${mark.replace(/^<svg [^>]*?(viewBox="[^"]+")[^>]*>/, `<svg x="${left}" y="${WIN.y + PAD}" width="${markW}" height="${markH}" $1>`)}
    ${button}
    ${draw(title, size, left, titleY, titleStep)}
    ${draw(lead, leadSize, left, leadY, leadStep)}
  </svg>`;
  // A soft shadow under the window (--e3)
  const shadow = `<svg xmlns="http://www.w3.org/2000/svg" width="${OG_WIDTH}" height="${OG_HEIGHT}"><filter id="s" x="-10%" y="-10%" width="120%" height="130%"><feGaussianBlur stdDeviation="14"/></filter>
    <rect x="${WIN.x}" y="${WIN.y + 10}" width="${WIN.w}" height="${WIN.h}" rx="${WIN.r}" fill="#02060F" fill-opacity=".45" filter="url(#s)"/></svg>`;

  const wall = wallFile(c.path);
  const bg = await sharp(wall).resize(OG_WIDTH, OG_HEIGHT, { fit: 'cover' }).toBuffer();
  const mask = `<svg xmlns="http://www.w3.org/2000/svg" width="${WIN.w}" height="${WIN.h}"><rect width="${WIN.w}" height="${WIN.h}" rx="${WIN.r}"/></svg>`;
  const glass = await sharp(bg).extract({ left: WIN.x, top: WIN.y, width: WIN.w, height: WIN.h })
    .blur(28).modulate({ saturation: 1.5 })
    .composite([{ input: Buffer.from(mask), blend: 'dest-in' }]).png().toBuffer();
  return sharp(bg)
    .composite([{ input: Buffer.from(shadow) }, { input: glass, left: WIN.x, top: WIN.y }, { input: Buffer.from(overlay) }])
    .jpeg({ quality: 86, mozjpeg: true }).toBuffer();
}

/** The page's first colorful wallpaper (walls.js), as scripts/pull-from-os.mjs rendered it.
 *  Oni Blue's own are deep navy, and under the window they look like an empty card. */
function wallFile(path) {
  const name = wallsFor(path, 2).find((n) => !n.startsWith('oni-blue-'));
  const file = join(ROOT, 'web/public/os-walls', `${name}-1440.webp`);
  if (!existsSync(file)) throw new Error(`og.js: no 1440 px wallpaper for ${name} in public/os-walls`);
  return file;
}
