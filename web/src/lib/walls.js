// Oni Blue's own wallpapers (branding/wallpapers), each in a dark and a light version.
// scripts/pull-from-os.mjs renders them to public/os-walls/oni-blue-<name>-<mode>-<width>.webp.
import { readdirSync } from 'node:fs';
import { join } from 'node:path';
import { ROOT } from './os.js';

export const WALL_WIDTHS = [480, 1440, 2560];
const files = readdirSync(join(ROOT, 'branding/wallpapers'));
/** Every wallpaper with both a dark and a light file, by name. */
export const WALLS = [...new Set(files.map((f) => f.match(/^oni-blue-(.+)-dark\.svg$/)?.[1]).filter(Boolean))]
  .filter((name) => files.includes(`oni-blue-${name}-light.svg`)).sort();
if (WALLS.length < 2) throw new Error('walls.js: branding/wallpapers has fewer than two dark and light pairs');
/** The ones the site takes turns through. The logo wallpaper would sit behind the home page's own logo. */
export const ROTATION = WALLS.filter((name) => name !== 'mark');
export const wallUrl = (name, mode, width) => `/os-walls/oni-blue-${name}-${mode}-${width}.webp`;
export const wallName = (name) => name[0].toUpperCase() + name.slice(1);
