# ZineMaker: account setup and integration guide (M8–M10)

2026-11-30 · for Milan · goes with `pro-accounts-payments.md`

This guide is in the order to do things. Each service has three parts:
- **You do:** the clicks only you can make (your identity, money, legal agreements).
- **Hand over:** what Claude needs from you, and where to put it.
- **Claude wires it in:** what happens in the code once you've done your part.

Console menus move around; if a name below doesn't match exactly, look for the nearest one, or ask.

## 0. Ground rules for secrets

- **Never paste a secret into chat, a commit, or a doc.** Public values (project ids, publishable keys) are fine to share.
- Secrets go to one of two places:
  - **Supabase:** `npx supabase secrets set NAME=…` from your laptop, or Dashboard → Edge Functions → Secrets.
  - **GitHub Actions:** repo → Settings → Secrets and variables → Actions → New repository secret.
- Every service gets a **test/sandbox** setup first. Live keys are added only at launch.
- Turn on two-factor sign-in for every account below. These accounts control money.

| Value | Secret? | Where it lives |
|---|---|---|
| Supabase project URL, anon/publishable key | No | App config, committed |
| Supabase service role key | **Yes** | Edge Function secrets only |
| Resend API key | **Yes** | Supabase SMTP settings only |
| Pro pass signing key (private) | **Yes** | Edge Function secret `PASS_SIGNING_KEY`; Claude generates it on your laptop |
| Payment keys (RevenueCat, Razorpay, Play) | — | see `payments.md` |
| Supabase anon key for keepalive, Discord webhook | **Yes** (Discord) | GitHub Actions secrets |

## 1. Supabase (sign-in, database, backend functions)

**You do**
1. supabase.com → sign up (GitHub sign-in is fine) → **New project** "zinemaker", region nearest your users (e.g. Mumbai), save the database password in a password manager. **Stay on the free plan.** A GitHub Actions keepalive stops it pausing: a scheduled workflow every 3 days runs one tiny real query through a `keepalive` function, with the anon key stored as a GitHub secret, and alerts on Discord if it fails. Real users' traffic keeps it awake too. Free plan: no automatic backups (added once real users are on board), 500 MB database (templates are KB-sized). Upgrading to Pro (about $25/month) stays optional.
2. **Authentication → Sign In / Providers:** enable **Email** (with "Confirm email" on) and **Google**. For Google, create OAuth clients in Google Cloud (step 2): one *Web* client (add `https://<project-ref>.supabase.co/auth/v1/callback` under **Authorised redirect URIs**, then paste its id and secret into Supabase) and one *Android* client (package `dev.milanpatel.zinemaker` + SHA-1 of the debug, upload and Play signing keys).
3. **Authentication → URL configuration:** Site URL `https://zinemaker-3q0.pages.dev`; add redirect URL `dev.milanpatel.zinemaker://login-callback`.
4. **Authentication → Emails → SMTP:** add Resend (step 6) before real users; Supabase's built-in sender only allows a few emails an hour.
5. **Authentication → Sessions/Settings:** keep **refresh token rotation** on with reuse detection.

**Hand over:** project URL and the **anon/publishable key** (public). The **service role key** never leaves Supabase except as an Edge Function secret.

**Claude wires it in:** `supabase_flutter` and `supabase-js`, tables with row-level security, Edge Functions for webhooks and the Pro pass, `pg_cron` for reconciliation and the 45-day template clean-up, migrations in the repo via the Supabase CLI.

## 2. Google Cloud: OAuth consent screen

**You do**
1. console.cloud.google.com → create project `zinemaker` (free) → **Google Auth Platform** (older name: APIs & Services → OAuth consent screen).
2. **Branding:** app name "ZineMaker", support email, home page `https://zinemaker-3q0.pages.dev`, privacy policy and terms links (pages Claude adds to the site). Authorized domain: `zinemaker-3q0.pages.dev`.
3. **Audience:** External. Leave it in **Testing** with yourself as a test user until launch, then **Publish app**.
4. **Data access (scopes):** only `openid`, `email`, `profile`. These don't need Google's review.
5. **Clients:** create the Web and Android OAuth clients for Supabase (step 1.2).

**Hand over:** nothing; tell Claude when it's done.

## 3–5. Google Play Console, Razorpay, RevenueCat
→ moved to [payments.md](payments.md) (deferred until after a workable product). Play Console sign-up, app creation and the 12-tester closed test are not payments and still apply when the Android app ships; they are kept in `payments.md` §Setup so the Play steps stay in one place.

## 6. Email sending (Resend)

**You do:** resend.com → sign up (free tier) → create an API key → in Supabase, Authentication → Emails → SMTP settings: host `smtp.resend.com`, port 465, user `resend`, password = the API key, sender name "ZineMaker". Without your own domain Resend only sends to your own address, so **real users need a domain verified in Resend**: the main reason to buy a domain before launch (§8).

## 7. Legal pages (needed by Google, Razorpay and Play)

Claude drafts these from what the app actually does; you read and approve them. They're not legal advice.
- Privacy policy (sign-in, purchases, templates, ads, analytics; what's stored and for how long; deletion).
- Terms of use.
- Refund policy (O10).
- Account deletion page (Play requires a web link).

## 8. A domain (later)

`zinemaker-3q0.pages.dev` is enough for building and testing. Buy a domain (about $10 a year, e.g. Cloudflare Registrar; no trustworthy free domain exists for a paid product) when Resend needs it for real users, when Razorpay or Google asks for one, or after the name check before launch.

## 9. Order and what unblocks what

| Step | Unblocks |
|---|---|
| Supabase + Google OAuth consent | M8 sign-in, templates |
| Payment accounts | see `payments.md` |
| Resend (+ domain before real users) | Email sign-in for everyone |
