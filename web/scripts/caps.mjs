// After each build: the name is written in capitals, in the boot screen's font, everywhere
// the site shows it (owner, 2026-12-05). Done once here, on the built pages, so text
// pulled from the repo's docs gets it too.
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

// Wraps the name in page text in <oni-name>. A text run holding it goes in one <oni-text>,
// so it stays a single item in flex rows (buttons with icons). Both are made-up elements,
// so no `> span` rule can catch them. Attributes, scripts and titles are left alone.
const NAME = /ONI(\s|&nbsp;|&#160;|\u00a0)BLUE/g;
const styled = (html) => {
  let skip = null;
  return html.split(/(<!--[\s\S]*?-->|<[^>]*>)/).map((part, i) => {
    if (i % 2) {
      const tag = part.match(/^<(\/?)(head|script|style|title|textarea|option|svg)\b/i);
      if (tag && !skip && !tag[1] && !part.endsWith('/>')) skip = tag[2].toLowerCase();
      else if (tag && tag[1] && tag[2].toLowerCase() === skip) skip = null;
      return part;
    }
    if (skip || part.search(NAME) < 0) return part;
    return `<oni-text>${part.replace(NAME, '<oni-name>ONI BLUE</oni-name>')}</oni-text>`;
  }).join('');
};

const dist = join(import.meta.dirname, '..', 'dist');
let files = 0;
for (const name of readdirSync(dist, { recursive: true })) {
  if (!/\.(html|json|js|txt|xml)$/.test(name)) continue;
  const file = join(dist, name);
  const text = readFileSync(file, 'utf8');
  let next = text.replace(/Oni(\s|&nbsp;|&#160;|\u00a0)Blue/g, 'ONI$1BLUE');
  if (name.endsWith('.html')) next = styled(next);
  if (next !== text) { writeFileSync(file, next); files += 1; }
}
console.log(`caps: ONI BLUE in ${files} built files`);
