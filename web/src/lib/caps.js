// The name is written in capitals, in the boot screen's font, everywhere the site shows it
// (owner, 2026-12-05). scripts/caps.mjs runs this on the built pages; the Worker runs it on
// the download list it adds to /download/.

// Wraps the name in page text in <oni-name>. A text run holding it goes in one <oni-text>,
// so it stays a single item in flex rows (buttons with icons). Both are made-up elements,
// so no `> span` rule can catch them. Attributes, scripts and titles are left alone.
const NAME = /ONI(\s|&nbsp;|&#160;| )BLUE/g;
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

/** "Oni Blue" in capitals; in HTML, page text also gets the name's own font. */
export function capitals(text, html = false) {
  const next = text.replace(/Oni(\s|&nbsp;|&#160;| )Blue/g, 'ONI$1BLUE');
  return html ? styled(next) : next;
}
