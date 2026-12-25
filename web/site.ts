// The website's address, in one place. Change it here if the site moves to its
// own domain (docs/deploy.md lists the Android app's copies).
import type { Plugin } from 'vite';

export const SITE_URL = 'https://zinemaker-3q0.pages.dev';

/** Fills in the address in index.html: link previews need full addresses. */
export function siteUrl(): Plugin {
  return {
    name: 'site-url',
    transformIndexHtml: (html) => html.replaceAll('%SITE_URL%', SITE_URL),
  };
}

/** Pages for search engines. The app's other screens only show this device's own zines. */
const PAGES = ['/', '/privacy', '/terms'];

/** Writes robots.txt and sitemap.xml. */
export function searchFiles(): Plugin {
  const urls = PAGES.map((p) => `  <url><loc>${SITE_URL}${p}</loc></url>`).join('\n');
  return {
    name: 'search-files',
    generateBundle() {
      this.emitFile({ type: 'asset', fileName: 'robots.txt', source: `User-agent: *\nAllow: /\n\nSitemap: ${SITE_URL}/sitemap.xml\n` });
      this.emitFile({
        type: 'asset',
        fileName: 'sitemap.xml',
        source: `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls}\n</urlset>\n`,
      });
    },
  };
}
