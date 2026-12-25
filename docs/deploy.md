# Deploying the website (Cloudflare Pages)

2026-11-30 · prepared in M5 (D16j). Nothing is deployed yet: these steps need Milan's Cloudflare account.

The web app is static files (`web/dist/`). No server, no secrets, no environment variables at runtime.

## What's already in the repo

| File | What |
|---|---|
| `web/wrangler.toml` | Pages project name `zinemaker`, output folder `./dist` |
| `web/public/_headers` | Security headers (CSP, no referrer, no camera/mic/location) and 1-year caching for `/assets/*` (file names are hashed) |
| `web/tutorial.html` | The standalone fold tutorial (built too; Android ships its own copy, D16h) |

| `web/public/_redirects` | The app's own addresses (`/library`, `/new`, `/zine/…`), all served by `index.html` |
| `web/404.html` | The page for every other address, with status 404. A new screen needs a line in `_redirects`, or it ends up here |


## Option A: connect the GitHub repo (recommended)

Every push then builds automatically, and each branch gets its own preview URL.

1. Sign in at dash.cloudflare.com (a free account is enough).
2. Workers & Pages → Create → Pages → Connect to Git → pick `patelmilan03/ZineMaker`.
3. Build settings:
   - Production branch: `main`
   - Framework preset: None
   - Root directory: `web`
   - Build command: `npm ci && npm run build`
   - Build output directory: `dist`
   - Environment variable: `NODE_VERSION` = `22`
4. Save and deploy. The site appears at `https://zinemaker.pages.dev` (or a similar name if that one is taken).

## Option B: upload from this PC

1. `cd web`
2. `npm run build`
3. `npx wrangler login` (opens the browser to sign in)
4. `npx wrangler pages deploy` (reads `wrangler.toml`; the first run creates the project)

## After the first deploy

- Open the site, make a zine, reload: it should still be there (IndexedDB).
- Check the headers: `curl -I https://<site>.pages.dev/` shows `content-security-policy`.
- A custom domain waits for the name check (milestones M11).

## Changing the site's address

For example to a custom domain: change `SITE_URL` in `web/site.ts`, which feeds the link preview tags, `robots.txt` and `sitemap.xml`. The Android app has its own copies in `app/lib/ui/core/app_sheets.dart` and `app/lib/domain/core/config.dart`. Zines are saved per web address, so visitors won't find their old zines at the new one.

## Usage statistics on the website (PostHog)

Off until a project key is set. The privacy page (`web/public/privacy.html`) says what is counted, so it must be live first.

- **PostHog project:** 844136, US hosting, shared with the Android app. It stores IP addresses (Milan, 2026-12-25) and the privacy page says so, so change both together.
- **Key:** Cloudflare Pages → Settings → Environment variables → Production: `VITE_POSTHOG_KEY`. Leave Preview empty, so previews aren't counted. It is read at build time, so redeploy after setting it.
- **Android:** GitHub secret `POSTHOG_PROJECT_TOKEN`, the same project key. The next release build picks it up, and the app then shows the "Allow usage statistics" switch (on by default).

What is sent is decided in `web/src/app/analytics.ts`: `visit`, `$screen` with a fixed screen name, `zine started`, and `zine exported` with the format and file type. Copies, test sheets, and the tour's own export are not counted. Each browser keeps one random id (`zm-stats-id` in localStorage), so PostHog can show funnels, paths and stickiness (#272). The "Allow usage statistics" switch in the menu and in the front page's Privacy sheet deletes the id and stops everything. It is on by default. The switch and the first-visit notice show only in builds with a key, so not in previews: run `npm run dev` with any made-up `VITE_POSTHOG_KEY` to see them.

## Crash reports (Sentry)

Off until a DSN is set. Put the privacy page live first, because it says what is sent.

- **Web:** Cloudflare Pages → Settings → Environment variables → Production: `VITE_SENTRY_DSN` and `VITE_APP_VERSION` (for example `0.10.1`). Leave Preview empty. They are read at build time, so redeploy after setting them.
- **Android:** GitHub secret `SENTRY_DSN_APP`. The next release build picks it up.
- **In both Sentry projects:** Settings → Security & Privacy → turn on "Prevent Storing of IP Addresses".

What a report may hold is decided in `web/src/core/monitoring.ts` and `app/lib/platform/monitoring/monitoring.dart`. Android reports cover Dart errors only: crashes in Android's own code skip our filter, so they are off.
