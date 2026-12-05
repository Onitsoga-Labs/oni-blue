// After each build: the Frost Rule (DESIGN.md). On this site, see-through means frosted
// glass, never plain transparency. Fails the build (so nothing deploys) when site.css has
//   - a see-through background on something that doesn't blur what's behind it, or
//   - something left half-faded at rest (opacity between 0 and 1 outside an animation), or
//   - a blur the browser won't run: -webkit-backdrop-filter (the minifier then drops the
//     standard property, and Chrome and Firefox ignore the prefixed one), or a built
//     stylesheet in dist/ with fewer blurs than site.css asks for.
// See-through layers that only sit on a frosted surface use the --tint tokens instead
// (rows in a window, buttons in the bar); the tokens are defined in site.css's :root.
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { ROOT } from '../src/lib/os.js';

const FILE = 'web/src/styles/site.css';
const css = readFileSync(join(ROOT, FILE), 'utf8').replace(/\/\*[\s\S]*?\*\//g, '');
// Faded on purpose, and not a surface: the light layer of a Phosphor duotone icon
const FADED_OK = new Set(['.icon .tone']);
// A wash over the element's own picture, on an opaque base: nothing behind it shows through
const WASH_OK = new Set(['.hero::before']);

// Every style rule, with its selector and declarations (skipping @keyframes)
const rules = [];
let i = 0;
(function walk(inKeyframes) {
  let prelude = '';
  while (i < css.length) {
    const c = css[i++];
    if (c === '}') return;
    if (c === ';') { prelude = ''; continue; }
    if (c !== '{') { prelude += c; continue; }
    const head = prelude.trim();
    prelude = '';
    if (head.startsWith('@')) { walk(inKeyframes || /^@(-webkit-)?keyframes/.test(head)); continue; }
    let depth = 1, body = '';
    while (i < css.length && depth) {
      const d = css[i++];
      if (d === '{') depth++;
      if (d === '}') depth--;
      if (depth) body += d;
    }
    if (!inKeyframes) rules.push({ selectors: head.split(',').map((s) => s.trim()), body });
  }
})(false);

const decls = (body) => body.split(';').map((d) => d.split(':')).filter((d) => d.length > 1)
  .map(([p, ...v]) => [p.trim(), v.join(':').trim()]);
const blurs = (body) => decls(body).some(([p, v]) => p === 'backdrop-filter' && v !== 'none');
// A color you can see through: mixed with transparent, an alpha channel, or a color-mix
// whose parts add up to less than 100%. The frosted surfaces' own tokens count too.
const seeThrough = (value) => {
  if (/var\(--(win|shell)\)/.test(value)) return true;
  if (/rgba?\([^)]*\/\s*(0?\.\d+|\d{1,2}%)|hsla?\([^)]*\/|#[0-9a-f]{8}\b/i.test(value)) return true;
  for (const [, inside] of value.matchAll(/color-mix\(([^()]*(?:\([^()]*\)[^()]*)*)\)/g)) {
    if (/\btransparent\b/.test(inside)) return true;
    const parts = [...inside.matchAll(/(\d+(?:\.\d+)?)%/g)].map((m) => Number(m[1]));
    if (parts.length === 2 && parts[0] + parts[1] < 100) return true;
  }
  return false;
};

const frosted = new Set(rules.filter((r) => blurs(r.body)).flatMap((r) => r.selectors));
const problems = [];
for (const rule of rules) {
  for (const [prop, value] of decls(rule.body)) {
    if (/^background(-color|-image)?$/.test(prop) && seeThrough(value) && !blurs(rule.body)) {
      const bare = rule.selectors.filter((s) => !frosted.has(s));
      if (bare.length && !bare.every((s) => WASH_OK.has(s))) problems.push(`${bare.join(', ')}: see-through background (${value}) without a backdrop blur. Add it to the glass list, or use a --tint token if it only sits on a frosted surface`);
    }
    if (prop === 'opacity' && Number(value) > 0 && Number(value) < 1 && !rule.selectors.every((s) => FADED_OK.has(s))) {
      problems.push(`${rule.selectors.join(', ')}: opacity ${value} at rest. Use a solid color mix (like --on-wall) or frosted glass instead`);
    }
  }
}

// The blur has to reach the browser: unprefixed, and still there after the build
if (/-webkit-backdrop-filter/.test(css)) problems.push('-webkit-backdrop-filter: write only backdrop-filter. Given both, the minifier keeps just the prefixed one, which Chrome and Firefox ignore');
const count = (text) => (text.match(/(^|[^-])backdrop-filter\s*:\s*(?!none)/g) || []).length;
const assets = join(ROOT, 'web/dist/_astro');
const built = readdirSync(assets).filter((f) => f.endsWith('.css')).map((f) => readFileSync(join(assets, f), 'utf8')).join('\n');
if (count(built) < count(css)) problems.push(`the built CSS (dist/_astro) has ${count(built)} backdrop-filter blurs; site.css has ${count(css)}. The build dropped some`);

if (problems.length) {
  console.error(`check-glass: ${FILE} breaks the Frost Rule (DESIGN.md) in ${problems.length} place(s):\n  - ${problems.join('\n  - ')}`);
  process.exit(1);
}
console.log(`check-glass: every see-through surface in ${FILE} is frosted (${frosted.size} frosted selectors)`);
