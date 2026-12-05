import { defineConfig } from 'astro/config';
import sitemap from '@astrojs/sitemap';

// The site's one address. Changing it also means wrangler.jsonc (routes, FILES_URL).
export default defineConfig({
  site: 'https://oniblue.onitsoga.com',
  trailingSlash: 'always',
  integrations: [sitemap()],
  // Pages load ahead when a link is pointed at or touched, so moving between them is instant
  prefetch: { prefetchAll: true, defaultStrategy: 'hover' },
  // No inline scripts, so the Content-Security-Policy (public/_headers) can stay strict
  build: { inlineStylesheets: 'never' },
  vite: { build: { assetsInlineLimit: 0 }, server: { fs: { allow: ['..'] } } },
  devToolbar: { enabled: false },
});
