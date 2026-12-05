// After each build: the site and the OS must agree, or the build fails and nothing
// deploys. What's checked (docs/WEBSITE.md → Staying in sync):
//   - every link into the repo on GitHub points at a file or folder that exists
//   - every shortcut the site shows (<kbd>Ctrl+Shift+Esc</kbd>) is bound on the OS
//   - every link to the site from the OS, docs or README reaches a page that exists
//   - the editions on the download page match the README's Editions table
//   - every `ujust` command the site shows is a recipe in the OS's justfile
//   - every launcher result (search.json) opens a page, and a section on it that exists
import { existsSync, lstatSync, readFileSync, readdirSync } from 'node:fs';
import { join, relative } from 'node:path';
import { BINDS, RECIPES, ROOT, normKey } from '../src/lib/os.js';
import { EDITIONS } from '../src/lib/editions.js';

const dist = join(ROOT, 'web/dist');
const problems = [];
const walk = (dir, keep) => readdirSync(dir).flatMap((name) => {
  const path = join(dir, name);
  const stat = lstatSync(path);
  if (stat.isSymbolicLink()) return [];
  if (stat.isDirectory()) return ['node_modules', '.git', 'dist', '.astro'].includes(name) ? [] : walk(path, keep);
  return keep(path) ? [path] : [];
});

// Pages the site builds (the guide-app is the OS's own guide, checked on the OS side)
const pages = walk(dist, (p) => p.endsWith('.html') && !p.includes('/guide-app/'));
for (const page of pages) {
  const html = readFileSync(page, 'utf8');
  const where = relative(dist, page);
  for (const [, path] of html.matchAll(/https:\/\/github\.com\/Onitsoga-Labs\/oni-blue\/(?:blob|tree)\/main\/([^"#?\s<]*)/g)) {
    if (!existsSync(join(ROOT, decodeURIComponent(path)))) problems.push(`${where}: links to ${path} on GitHub, which isn't in the repo`);
  }
  for (const [, combo] of html.matchAll(/<kbd>([^<]+)<\/kbd>/g)) {
    const text = combo.replace(/&#43;/g, '+');
    if (text.includes('+') && !BINDS.has(normKey(text))) problems.push(`${where}: shows ${text}, which the OS doesn't bind (binds.lua)`);
  }
  for (const [, code] of html.matchAll(/<code[^>]*>([\s\S]*?)<\/code>/g)) {
    for (const [, name] of code.matchAll(/\bujust ([a-z][a-z0-9-]*)/g)) {
      if (!RECIPES.has(name)) problems.push(`${where}: shows ujust ${name}, which isn't a recipe in oni-blue.just`);
    }
  }
}

// The launcher's results: each one opens a page that exists, at a section that exists
const ids = new Map();
const idsOf = (url) => {
  const file = join(dist, url.endsWith('/') ? `${url}index.html` : url);
  if (!ids.has(file)) ids.set(file, existsSync(file) ? new Set([...readFileSync(file, 'utf8').matchAll(/\sid="([^"]+)"/g)].map((m) => m[1])) : null);
  return ids.get(file);
};
for (const { title, url } of JSON.parse(readFileSync(join(dist, 'search.json'), 'utf8'))) {
  if (!url) continue;
  const [path, hash] = url.split('#');
  const found = idsOf(path);
  if (!found) problems.push(`search.json: "${title}" opens ${path}, which the site doesn't have`);
  else if (hash && !found.has(hash)) problems.push(`search.json: "${title}" opens ${url}, but ${path} has no id="${hash}"`);
}

// Links to the site from the OS side
const SITE = /https:\/\/oniblue\.onitsoga\.com(\/[^\s)"'<>`\]]*)?/g;
const WORKER = [/^\/download\/latest$/];
const textFiles = [join(ROOT, 'README.md'), ...['docs', 'system_files', 'installer', 'scripts', 'branding']
  .flatMap((d) => walk(join(ROOT, d), (p) => /\.(md|txt|json|qml|js|sh|html|lua|py|desktop|just)$/.test(p)))];
for (const file of textFiles) {
  for (const [, path = '/'] of readFileSync(file, 'utf8').matchAll(SITE)) {
    const clean = path.replace(/[.,;:]+$/, '');
    if (WORKER.some((r) => r.test(clean))) continue;
    const target = clean.endsWith('/') ? join(dist, clean, 'index.html') : join(dist, clean);
    if (!existsSync(target)) problems.push(`${relative(ROOT, file)}: links to oniblue.onitsoga.com${clean}, which the site doesn't have`);
  }
}

// Editions: README.md → Editions table, against web/src/lib/editions.js
const readme = readFileSync(join(ROOT, 'README.md'), 'utf8');
const rows = [...readme.matchAll(/^\| \*\*(Oni Blue[^*]*)\*\* \|[^|]*\| `ghcr\.io\/onitsoga-labs\/([^`]+)` \| ([^|]+)\|/gm)];
if (!rows.length) problems.push('README.md: no Editions table rows found (check-sync.mjs reads them)');
for (const [, name, image, status] of rows) {
  const edition = EDITIONS.find((e) => e.image === image);
  if (!edition) { problems.push(`README.md lists ${name} (${image}); web/src/lib/editions.js doesn't`); continue; }
  if (edition.name !== name) problems.push(`${image} is "${name}" in README.md but "${edition.name}" in editions.js`);
  if (/planned/i.test(status) !== Boolean(edition.planned)) problems.push(`${name} is "${status.trim()}" in README.md; editions.js says ${edition.planned ? 'planned' : 'available'}`);
}
for (const e of EDITIONS) if (!rows.some((r) => r[2] === e.image)) problems.push(`editions.js has ${e.image}; README.md's Editions table doesn't`);

if (problems.length) {
  console.error(`check-sync: the site and the OS disagree in ${problems.length} place(s):\n  - ${problems.join('\n  - ')}`);
  process.exit(1);
}
console.log(`check-sync: ${pages.length} pages and ${textFiles.length} OS files agree`);
