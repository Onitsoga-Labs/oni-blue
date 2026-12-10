// Link previews, checked on the built site: every page has its own card, the card's
// headline is the page's h1, the picture is a 1200 x 630 JPEG, and the tags that the
// checkers (opengraph.xyz, Hey Meta, Iframely, Google) look at stay in their limits.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import sharp from 'sharp';
import { capitals } from '../src/lib/caps.js';
import { CARDS } from '../src/lib/og.js';

const dist = join(import.meta.dirname, '..', 'dist');
const pages = readdirSync(dist, { recursive: true }).filter((f) => f.endsWith('index.html') && !f.startsWith('guide-app'));
const unescape = (s) => s.replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(n)).replace(/&#x([\da-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16)))
  .replace(/&quot;/g, '"').replace(/&amp;/g, '&').replace(/&lt;/g, '<').replace(/&gt;/g, '>');
const meta = (html, key) => unescape(html.match(new RegExp(`<meta (?:property|name)="${key}" content="([^"]*)"`))?.[1] ?? '');
const text = (html) => unescape(html.replace(/<[^>]+>/g, '')).replace(/\s+/g, ' ').trim();

test('every page shares its own card', () => {
  assert.ok(pages.length >= 9, `only ${pages.length} pages built`);
  for (const file of pages) {
    const path = `/${file.replace(/index\.html$/, '')}`;
    const card = Object.entries(CARDS).find(([, c]) => c.path === path);
    assert.ok(card, `${path} has no card in lib/og.js CARDS`);
    const html = readFileSync(join(dist, file), 'utf8');
    assert.equal(meta(html, 'og:image'), `https://oniblue.onitsoga.com/og/${card[0]}.jpg`, path);
  }
});

test('each card says what its page says', () => {
  for (const [name, card] of Object.entries(CARDS)) {
    const html = readFileSync(join(dist, card.path, 'index.html'), 'utf8');
    assert.equal(text(html.match(/<h1[^>]*>([\s\S]*?)<\/h1>/)[1]), capitals(card.title.replaceAll('*', '')), `${name}: the card's title is not the page's h1`);
  }
});

test('the pictures are 1200 x 630 JPEGs, small enough for WhatsApp', async () => {
  for (const name of Object.keys(CARDS)) {
    const file = join(dist, 'og', `${name}.jpg`);
    assert.ok(existsSync(file), `og/${name}.jpg was not built`);
    const { format, width, height, size } = await sharp(file).metadata().then(async (m) => ({ ...m, size: readFileSync(file).length }));
    assert.deepEqual([format, width, height], ['jpeg', 1200, 630], name);
    assert.ok(size < 300_000, `og/${name}.jpg is ${size} bytes; WhatsApp skips previews over 300 KB`);
  }
});

test('titles and descriptions fit in search results and previews', () => {
  for (const file of pages) {
    const html = readFileSync(join(dist, file), 'utf8');
    const title = unescape(html.match(/<title>([^<]*)<\/title>/)[1]);
    const description = meta(html, 'description');
    assert.ok(title.length <= 60, `${file}: title is ${title.length} characters: ${title}`);
    assert.ok(description.length >= 50 && description.length <= 160, `${file}: description is ${description.length} characters`);
    assert.equal((title.match(/ONI BLUE/g) ?? []).length, 1, `${file}: the name should be in the title once: ${title}`);
    assert.ok(!meta(html, 'og:title').includes(' | '), `${file}: og:title keeps the site name out (og:site_name has it)`);
    for (const key of ['og:locale', 'og:image:alt', 'twitter:image:alt', 'og:url']) assert.ok(meta(html, key), `${file}: no ${key}`);
  }
});
