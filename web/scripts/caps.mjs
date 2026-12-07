// After each build: the name in capitals on every built page (src/lib/caps.js). Done once
// here, on the built pages, so text pulled from the repo's docs gets it too.
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { capitals } from '../src/lib/caps.js';

const dist = join(import.meta.dirname, '..', 'dist');
let files = 0;
for (const name of readdirSync(dist, { recursive: true })) {
  if (!/\.(html|json|js|txt|xml)$/.test(name)) continue;
  const file = join(dist, name);
  const text = readFileSync(file, 'utf8');
  const next = capitals(text, name.endsWith('.html'));
  if (next !== text) { writeFileSync(file, next); files += 1; }
}
console.log(`caps: ONI BLUE in ${files} built files`);
