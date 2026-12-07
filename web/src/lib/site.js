import readme from '../../../README.md?raw';

export const GITHUB = 'https://github.com/Onitsoga-Labs/oni-blue';
// The public board's link lives in the README; the site reads it from there
export const BOARD = readme.match(/\[public board\]\((https:\/\/kanbanmcp\.com\/p\/[^)]+)\)/)?.[1] ?? GITHUB;
// The same board in its frameable form, for /board/
export const BOARD_EMBED = BOARD.startsWith('https://kanbanmcp.com/p/') ? BOARD.replace('/p/', '/embed/') : null;
export const REBASE = 'sudo rpm-ostree rebase ostree-image-signed:docker://ghcr.io/onitsoga-labs/oni-blue-dx:stable';
/** The same command for another image (editions.js → imageFor): oni-blue-dx-nvidia… */
export const rebaseTo = (image) => REBASE.replace('/oni-blue-dx:', `/${image}:`);

export const organization = {
  '@type': 'Organization',
  name: 'Onitsoga Labs',
  url: 'https://onitsoga.com',
};

export const breadcrumbs = (site, trail) => ({
  '@context': 'https://schema.org',
  '@type': 'BreadcrumbList',
  itemListElement: [['Oni Blue', '/'], ...trail].map(([name, path], i) => ({
    '@type': 'ListItem',
    position: i + 1,
    name,
    item: new URL(path, site).href,
  })),
});
