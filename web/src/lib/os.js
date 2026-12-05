// Facts about the OS, read from the OS's own files each time the site builds, so the
// site never states a version, a default or a shortcut the OS doesn't have. When one of
// these files moves or changes shape, the build stops here and says which.
// scripts/check-sync.mjs checks the rest after the build (links, shortcuts, editions).
import { readFileSync } from 'node:fs';
import { join } from 'node:path';

export const ROOT = join(process.cwd(), '..');
const read = (path) => readFileSync(join(ROOT, path), 'utf8');
const need = (value, what) => {
  if (value === undefined || value === null || Number.isNaN(value)) throw new Error(`os.js: no ${what} any more; update web/src/lib/os.js`);
  return value;
};

/** The Fedora release the image is built on (Containerfile). */
export const FEDORA = need(read('Containerfile').match(/^ARG FEDORA_VERSION=(\d+)/m)?.[1], 'ARG FEDORA_VERSION in Containerfile');

const dms = JSON.parse(read('system_files/etc/skel/.config/dms/settings.json'));
const session = JSON.parse(read('system_files/etc/skel/.local/state/dms/session.json'));
/** New windows' opacity in percent (DMS Settings → Hyprland → Window opacity). */
export const WINDOW_OPACITY = need(dms.hyprlandWindowOpacity, 'hyprlandWindowOpacity in skel dms/settings.json');
/** How often the wallpaper changes, in minutes. */
export const WALLPAPER_MINUTES = need(session.wallpaperCyclingInterval / 60, 'wallpaperCyclingInterval in skel dms/session.json');

// --- Keyboard shortcuts ------------------------------------------------------------
const BINDS_FILE = 'system_files/etc/skel/.config/hypr/dms/binds.lua';
const ALIAS = { period: '.', comma: ',', slash: '/', esc: 'escape', del: 'delete', control: 'ctrl', win: 'super', meta: 'super' };
/** "Ctrl+Shift+Esc" and "CTRL + SHIFT + Escape" both become "ctrl+escape+shift". */
export const normKey = (combo) => combo.split('+').map((k) => k.trim().toLowerCase()).filter(Boolean)
  .map((k) => ALIAS[k] ?? k).sort().join('+');
/** Every shortcut the OS binds, with what it does. */
const binds = read(BINDS_FILE);
export const BINDS = new Map([...binds.matchAll(/hl\.bind\("([^"]+)",[^\n]*?description = "([^"]+)"/g)]
  .map(([, combo, what]) => [normKey(combo), what]));
// The numbered ones come from a loop: for i = 1, 10 do … hl.bind("SUPER + " .. key, …) (10 is 0)
for (const [, from, to, body] of binds.matchAll(/^for i = (\d+), (\d+) do\n([\s\S]*?)^end/gm)) {
  for (const [, prefix, what] of body.matchAll(/hl\.bind\("([^"]+)" \.\. key[^\n]*?description = "([^"]+)"/g)) {
    for (let i = Number(from); i <= Number(to); i++) BINDS.set(normKey(`${prefix}${i % 10}`), `${what}${i}`);
  }
}
need(BINDS.size || undefined, `hl.bind(...) lines in ${BINDS_FILE}`);
/** A shortcut as the site writes it, after checking the OS binds it. */
export function key(combo) {
  if (!BINDS.has(normKey(combo))) throw new Error(`The site names ${combo}, but ${BINDS_FILE} doesn't bind it`);
  return combo;
}

/** "SUPER + SHIFT + S" → "Super+Shift+S", as the site and the OS's cheat sheet write it. */
const NICE = { super: 'Super', shift: 'Shift', ctrl: 'Ctrl', alt: 'Alt', period: '.', comma: ',', slash: '/', space: 'Space', tab: 'Tab', escape: 'Esc', delete: 'Del', left: '←', right: '→', up: '↑', down: '↓' };
export const keyLabel = (combo) => combo.split('+').map((k) => k.trim()).filter(Boolean)
  .map((k) => NICE[k.toLowerCase()] ?? (k.length === 1 ? k.toUpperCase() : k)).join('+');
/** Every bound shortcut with a plain description, for the site's launcher. */
export const SHORTCUTS = [...binds.matchAll(/hl\.bind\("([^"]+)",[^\n]*?description = "([^"]+)"/g)]
  .filter(([, combo]) => !/mouse|XF86/.test(combo))
  .map(([, combo, what]) => ({ keys: keyLabel(combo), what }));
for (const [, from, to, body] of binds.matchAll(/^for i = (\d+), (\d+) do\n([\s\S]*?)^end/gm)) {
  for (const [, prefix, what] of body.matchAll(/hl\.bind\("([^"]+)" \.\. key[^\n]*?description = "([^"]+)"/g)) {
    SHORTCUTS.push({ keys: `${keyLabel(prefix)}+${from}…${Number(to) % 10}`, what: `${what.trim()} ${from} to ${to}` });
  }
}

// --- ujust commands: the recipes in the OS's justfile, with the first sentence of their comment
// (recipes kept only for old installs say "shortcut:" and are left out) ---
const JUST_FILE = 'system_files/usr/share/oni-blue/just/oni-blue.just';
// Every recipe name, old-install ones included (check-sync: the site only names real ones)
export const RECIPES = new Set([...read(JUST_FILE).matchAll(/^([a-z][a-z0-9-]*)(?: [^\n]*?)?:(?!=)/gm)].map((m) => m[1]));
export const UJUST = [...read(JUST_FILE).matchAll(/((?:^#[^\n]*\n)+)(?:\[[^\n]*\]\n)*^([a-z][a-z0-9-]*)(?: [^\n]*?)?:(?!=)/gm)]
  .filter(([, notes, name]) => name !== 'default' && !/^# shortcut:/m.test(notes))
  .map(([, notes, name]) => ({ name, what: notes.replace(/^#\s*/gm, '').replace(/\s+/g, ' ').trim().split(/(?<=\.) /)[0] }));
need(UJUST.length || undefined, `recipes in ${JUST_FILE}`);
