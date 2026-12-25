# Deploying the website (Cloudflare Pages)

2026-11-30 · prepared in M5 (D16j). Nothing is deployed yet: these steps need Milan's Cloudflare account.

The web app is static files (`web/dist/`). No server, no secrets, no environment variables at runtime.

## What's already in the repo

| File | What |
|---|---|
| `web/wrangler.toml` | Pages project name `zinemaker`, output folder `./dist` |
| `web/public/_headers` | Security headers (CSP, no referrer, no camera/mic/location) and 1-year caching for `/assets/*` (file names are hashed) |
| `web/tutorial.html` | The standalone fold tutorial (built too; Android ships its own copy, D16h) |

Page routes such as `/zine/…/export` need no redirect file: when a Pages site has no `404.html`, Cloudflare serves `index.html` for every path.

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

## Anonymous counts (PostHog)

Off until a project key is set. Change the privacy page first, because it says what is counted.

- **PostHog project:** 844136, US hosting. In Settings → Project → General, "IP data capture configuration" must be off. Don't run PostHog's setup wizard on this repo: it adds their script, which records clicks and keeps an id in a cookie.
- **Web:** Cloudflare Pages → Settings → Environment variables → Production: `VITE_POSTHOG_KEY`. Leave Preview empty, so previews aren't counted. It is read at build time, so redeploy after setting it.
- **Android:** GitHub secret `POSTHOG_KEY`. The next release build picks it up.

What is sent is decided in `web/src/app/analytics.ts` and `app/lib/platform/analytics/analytics.dart`: `visit`, `zine started`, and `zine exported` with the format and file type. Copies, test sheets, and the tour's own export are not counted. Every event gets a new random id, so PostHog shows totals and can't show unique or returning visitors.
