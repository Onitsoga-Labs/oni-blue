// Phosphor icons, duotone: the same family and weight as the OS (the welcome guide's
// sprite, DMS title bars). Read from @phosphor-icons/core (MIT) at build time.
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join } from 'node:path';

const require = createRequire(join(process.cwd(), 'package.json'));
const cache = new Map();

/** The inside of a Phosphor duotone icon. Its light layer gets class "tone" and keeps an
 *  opacity attribute, which still works inside <use>, where CSS can't reach. */
export function iconBody(name) {
  if (!cache.has(name)) {
    let raw;
    try { raw = readFileSync(require.resolve(`@phosphor-icons/core/assets/duotone/${name}-duotone.svg`), 'utf8'); }
    catch { throw new Error(`No Phosphor icon "${name}"`); }
    cache.set(name, raw.replace(/^<svg[^>]*>|<\/svg>\s*$/g, '').replace(/ opacity="0\.2"/g, ' class="tone" opacity="0.25"'));
  }
  return cache.get(name);
}
