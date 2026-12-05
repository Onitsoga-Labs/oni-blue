// The site's wallpapers, the same pictures the OS ships, and which one each section shows.
// scripts/pull-from-os.mjs renders them to public/os-walls/ as sized WebP:
//   - Oni Blue's own (branding/wallpapers), a dark and a light version each:
//     oni-blue-<name>-<mode>-<width>.webp
//   - Colorful ones from the installer's set (installer/.../wallpapers/inspired), sorted
//     "any" by the owner (they suit both modes): <name>-<width>.webp
import { existsSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { ROOT } from './os.js';

export const WALL_WIDTHS = [480, 1440, 2560];
const files = readdirSync(join(ROOT, 'branding/wallpapers'));
/** Every Oni Blue wallpaper with both a dark and a light file, by name. */
export const WALLS = [...new Set(files.map((f) => f.match(/^oni-blue-(.+)-dark\.svg$/)?.[1]).filter(Boolean))]
  .filter((name) => files.includes(`oni-blue-${name}-light.svg`)).sort();
if (WALLS.length < 2) throw new Error('walls.js: branding/wallpapers has fewer than two dark and light pairs');

export const INSPIRED = join(ROOT, 'installer/files/usr/share/oni-blue/wallpapers/inspired');
/** Colorful ones, calm enough to sit behind text (all "any" in the installer's groups.json) */
export const COLORFUL = [
  'anime-blue-hour-wetlands', 'photo-golden-cypress-sea', 'pixel-oni-starship-cabin', 'painterly-twilight-overpass',
  'anime-sunrise-gorge', 'photo-moonlit-basalt-crag', 'cinematic-misty-jungle-canyon', 'anime-post-rain-poppies',
];
for (const name of COLORFUL) {
  if (!existsSync(join(INSPIRED, `${name}.webp`))) throw new Error(`walls.js: ${name}.webp left the installer's wallpapers; pick another for COLORFUL`);
}

// Oni Blue's own first (procession is the OS default), then a colorful one, and so on.
// The logo wallpaper would sit behind the home page's own logo.
const own = ['procession', ...WALLS.filter((n) => n !== 'procession' && n !== 'mark')].map((n) => `oni-blue-${n}`);
export const SEQUENCE = own.flatMap((name, i) => [name, COLORFUL[i % COLORFUL.length]]);
/** One wallpaper per section of a page, starting on one of Oni Blue's own. Each page starts
 *  elsewhere. The home page's hero has its own background, so its first is a colorful one:
 *  procession's comets would sit right under the logo's. */
export function wallsFor(path, count) {
  const start = path === '/' ? 1 : ([...path].reduce((h, c) => (h * 31 + c.charCodeAt(0)) >>> 0, 7) % own.length) * 2;
  return Array.from({ length: Math.max(1, count) }, (_, i) => SEQUENCE[(start + i) % SEQUENCE.length]);
}
