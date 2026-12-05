// The welcome guide, straight from docs/GUIDE.md, so the website never drifts from it.
import { Marked } from 'marked';
import guide from '../../../docs/GUIDE.md?raw';
import { GITHUB } from './site.js';

export const slug = (text) => text.toLowerCase().replace(/<[^>]*>|&[#\w]+;/g, '').replace(/[^\p{L}\p{N}\s-]/gu, '').trim().replace(/\s/g, '-');

// Links between docs: to our own page where there is one, to GitHub otherwise
const link = (href) => {
  if (/^(https?:|mailto:|#|\/)/.test(href)) return href;
  if (href.startsWith('GUIDE.md')) return href.replace('GUIDE.md', '/guide/');
  return new URL(href, `${GITHUB}/blob/main/docs/`).href;
};

const marked = new Marked({
  renderer: {
    heading({ tokens, depth }) {
      const html = this.parser.parseInline(tokens);
      return `<h${depth} id="${slug(html)}">${html}</h${depth}>\n`;
    },
    link({ href, tokens }) {
      return `<a href="${link(href)}">${this.parser.parseInline(tokens)}</a>`;
    },
    table(token) {
      const row = (cells, tag) => `<tr>${cells.map((c) => `<${tag}${tag === 'th' ? ' scope="col"' : ''}>${this.parser.parseInline(c.tokens)}</${tag}>`).join('')}</tr>`;
      return `<div class="table"><table><thead>${row(token.header, 'th')}</thead><tbody>${token.rows.map((r) => row(r, 'td')).join('')}</tbody></table></div>\n`;
    },
  },
});

const render = (markdown) => marked.parse(markdown.replace(/^---$/gm, ''));

/** The whole guide without its title, and its section headings. */
export function fullGuide() {
  const body = guide.replace(/^# .*\n/, '');
  const sections = [...body.matchAll(/^## (.+)$/gm)].map((m) => ({ title: m[1], id: slug(m[1]) }));
  return { html: render(body), sections };
}

/** One "## heading" section of the guide, without the heading. Fails the build if it moved. */
export function section(title) {
  const start = guide.indexOf(`\n## ${title}\n`);
  if (start < 0) throw new Error(`docs/GUIDE.md has no "## ${title}" section any more`);
  const rest = guide.slice(start + title.length + 5);
  const end = rest.search(/^## /m);
  return render(end < 0 ? rest : rest.slice(0, end));
}

/** The first table of a "## heading" section as [left, right] HTML pairs, for the
 *  "where did everything go" tool on the home page. Fails the build if it moved. */
export function pairs(title) {
  const start = guide.indexOf(`\n## ${title}\n`);
  if (start < 0) throw new Error(`docs/GUIDE.md has no "## ${title}" section any more`);
  const table = marked.lexer(guide.slice(start)).find((t) => t.type === 'table');
  if (!table) throw new Error(`docs/GUIDE.md "## ${title}" has no table any more`);
  const cell = (c) => marked.parseInline(c.text);
  return table.rows.map((r) => [cell(r[0]), cell(r[1])]);
}

/** One paragraph's worth of a "### heading" subsection, as plain inline HTML. */
export function lead(title) {
  const start = guide.indexOf(`\n### ${title}\n`);
  if (start < 0) throw new Error(`docs/GUIDE.md has no "### ${title}" section any more`);
  const para = marked.lexer(guide.slice(start + title.length + 6)).find((t) => t.type === 'paragraph');
  return marked.parseInline(para.text.replace(/\n/g, ' '));
}
