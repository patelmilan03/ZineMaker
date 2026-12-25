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
