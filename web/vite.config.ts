import fs from 'node:fs';
import { fileURLToPath } from 'node:url';
import { defineConfig } from 'vitest/config';
import { searchFiles, siteUrl } from './site.ts';

// Repo root, for the e2e harness pages that read the frozen demo and the
// shared test images through Vite's /@fs/ (dev server only).
const repoRoot = fileURLToPath(new URL('..', import.meta.url)).split('\\').join('/').replace(/\/$/, '');
const here = (p: string) => fileURLToPath(new URL(p, import.meta.url));

/** The `/*` block of public/_headers (Cloudflare Pages), so `vite preview` serves the same headers. */
function siteHeaders(): Record<string, string> {
  const out: Record<string, string> = {};
  let inAll = false;
  for (const line of fs.readFileSync(here('./public/_headers'), 'utf8').split(/\r?\n/)) {
    if (!line.trim() || line.startsWith('#')) continue;
    if (!/^\s/.test(line)) inAll = line.trim() === '/*';
    else if (inAll) {
      const i = line.indexOf(':');
      out[line.slice(0, i).trim()] = line.slice(i + 1).trim();
    }
  }
  return out;
}

/** The version the menu shows: the app's own, from app/pubspec.yaml, without the build number (D12). */
const appVersion = /^version:\s*([^\s+]+)/m.exec(fs.readFileSync(here('../app/pubspec.yaml'), 'utf8'))?.[1];
if (!appVersion) throw new Error('No version found in app/pubspec.yaml');

// Vite builds the web app (index.html), the page for unknown addresses
// (404.html, which Cloudflare Pages serves with status 404) and the standalone fold tutorial the
// Android app shows in a WebView (tutorial.html, D4c). Vitest reuses this config.
export default defineConfig({
  plugins: [siteUrl(), searchFiles()],
  define: { __ZM_REPO__: JSON.stringify(repoRoot), __APP_VERSION__: JSON.stringify(appVersion) },
  server: { fs: { allow: [repoRoot] } },
  preview: { headers: siteHeaders() },
  build: {
    // Fonts must stay files: the production CSP allows font-src 'self' only, so an inlined data: font is blocked.
    assetsInlineLimit: (file) => (/\.(woff2?|ttf|otf)$/i.test(file) ? false : undefined),
    chunkSizeWarningLimit: 800, // three.js (tutorial) and pdf-lib (export) load on demand
    rollupOptions: {
      input: { main: here('./index.html'), tutorial: here('./tutorial.html'), notFound: here('./404.html') },
    },
  },
  test: {
    include: ['test/**/*.test.ts'],
    environment: 'node',
  },
});
