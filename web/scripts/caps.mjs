// After each build: the name is written in capitals everywhere the site shows it (owner,
// 2026-12-05). Done once here, on the built pages, so text pulled from the OS's own files
// (the guide, its translations, GUIDE.md) gets it too without changing the OS.
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const dist = join(import.meta.dirname, '..', 'dist');
let files = 0;
for (const name of readdirSync(dist, { recursive: true })) {
  if (!/\.(html|json|js|txt|xml)$/.test(name)) continue;
  const file = join(dist, name);
  const text = readFileSync(file, 'utf8');
  const next = text.replace(/Oni(\s|&nbsp;|&#160;| )Blue/g, 'ONI$1BLUE');
  if (next !== text) { writeFileSync(file, next); files += 1; }
}
console.log(`caps: ONI BLUE in ${files} built files`);
