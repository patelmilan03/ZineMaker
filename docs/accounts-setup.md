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
| RevenueCat public SDK key (Android) | No | App config, committed |
| RevenueCat secret API key | **Yes** | Edge Function secret `REVENUECAT_SECRET_KEY` |
| RevenueCat webhook auth value | **Yes** | Edge Function secret `REVENUECAT_WEBHOOK_AUTH` + RevenueCat dashboard |
| Razorpay key id | No | Web config |
| Razorpay key secret, webhook secret | **Yes** | Edge Function secrets `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET` |
| Resend API key | **Yes** | Supabase SMTP settings only |
| Pro pass signing key (private) | **Yes** | Edge Function secret `PASS_SIGNING_KEY`; Claude generates it on your laptop |
| Supabase anon key for keepalive, Discord webhook | **Yes** (Discord) | GitHub Actions secrets |
| Play service account JSON | **Yes** | Uploaded only into RevenueCat; delete the local file afterwards |

## 1. Supabase (sign-in, database, backend functions)

**You do**
1. supabase.com → sign up (GitHub sign-in is fine) → **New project** "zinemaker", region nearest your users (e.g. Mumbai), save the database password in a password manager. **Stay on the free plan.** A GitHub Actions keepalive stops it pausing: a scheduled workflow every 3 days runs one tiny real query through a `keepalive` function, with the anon key stored as a GitHub secret, and alerts on Discord if it fails. Real users' traffic keeps it awake too. Free plan: no automatic backups (added once real users are on board), 500 MB database (templates are KB-sized). Upgrading to Pro (about $25/month) stays optional.
2. **Authentication → Sign In / Providers:** enable **Email** (with "Confirm email" on) and **Google**. For Google, create OAuth clients in Google Cloud (step 2): one *Web* client (paste its id and secret into Supabase) and one *Android* client (package `dev.milanpatel.zinemaker` + SHA-1 of the debug, upload and Play signing keys).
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

## 3. Google Play Console (Android, Play Billing)

**You do**
1. play.google.com/console → sign up as a **personal** developer (or organisation if you register a business), pay the **$25** fee, complete identity verification. This can take a few days.
2. **Create app:** name "ZineMaker", app, free (Pro is an in-app purchase), accept the declarations.
3. **Payments profile:** Settings → Payments profile → add your bank account (India) and tax details.
4. **Upload a build:** Test and release → Testing → **Internal testing** → release the signed `.aab`. Play only lets you create products after a build that includes Play Billing has been uploaded, so Claude adds the billing library first.
5. **Create the products** (ids are permanent):
   - Monetize → Products → **Subscriptions** → `pro_monthly` (₹99/month, auto-renewing, plus an introductory offer of ₹59 for the first month, new customers only), `pro_yearly` (₹799/year), and `pro_3month` as a **prepaid** (non-renewing) plan at ₹199 for 3 months.
   - Monetize → Products → **One-time products** → `pro_lifetime` at ₹1,599.
   - Activate them.
6. **License testers:** Settings → License testing → add your Gmail and any testers. Their purchases are free test purchases.
7. **Closed test before going public:** new personal accounts must run a **closed test with at least 12 testers for 14 days in a row** before Production is unlocked. Start this as soon as the app is usable; it's the longest wait on the list.
8. **Service account for RevenueCat:** follow RevenueCat's guide "Google Play service account credentials" exactly and download its JSON key. It can take up to 36 hours before Google accepts it.
9. **Real-time notifications:** Monetize → Monetization setup → **Real-time developer notifications** → paste the Pub/Sub topic that RevenueCat shows you (step 5.3).

**Hand over:** confirmation of each step. The service account JSON goes **only** into RevenueCat, never to Claude or the repo.

**Claude wires it in:** `purchases_flutter`, Buy and Restore in the app, the first-export offer screen.

## 4. Razorpay (payments on the website, all countries)

**You do**
1. razorpay.com → sign up, complete KYC (PAN, bank account, business type; individual/sole proprietor is fine). Test mode works straight away; live mode after activation.
2. Website review: the site needs pricing, terms, privacy, refund and contact pages (Claude adds them). Add `zinemaker-3q0.pages.dev` as the website.
3. Request **international payments** so buyers outside India can pay by card.
4. **Plans:** Subscriptions → Plans: Monthly ₹99 (first cycle ₹59 via an offer), Yearly ₹799. The ₹199 3-month pack and ₹1,599 lifetime are one-time orders created by our backend.
5. **API keys:** Account & Settings → API keys → generate (test first). Key id is public, key secret is a secret.
6. **Webhooks:** Account & Settings → Webhooks → URL from Claude (a Supabase Edge Function), events `payment.captured`, `order.paid`, `subscription.*`, `refund.*`, `payment.dispute.*`, with a secret.

**Hand over:** key id. Key secret and webhook secret go into Supabase secrets (`RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`).

**Note:** Razorpay is not merchant of record; GST and invoices are yours. Ask an accountant.

## 5. RevenueCat (one record of who has Pro)

**You do**
1. app.revenuecat.com → sign up (free until $2,500 a month tracked revenue) → **Create project** "ZineMaker".
2. **Apps & providers → Add → Google Play Store:** package `dev.milanpatel.zinemaker`, upload the **service account JSON** from Play step 8. Then delete that file from your computer.
3. Same page: turn on **Google real-time developer notifications**, copy the **Pub/Sub topic**, and paste it into Play (Play step 9).
4. No web store in RevenueCat: our backend records Razorpay purchases through RevenueCat's API.
5. **Product catalog:**
   - **Entitlements → New:** `pro`.
   - **Products:** `pro_monthly`, `pro_3month`, `pro_yearly`, `pro_lifetime` from Play, plus matching products for Razorpay purchases; attach all to `pro`.
   - **Offerings:** `default` with monthly, 3-month, yearly and lifetime, and `first_export` with the ₹59 and ₹199 offers.
6. **Integrations → Webhooks → Add:** URL of the Supabase Edge Function Claude gives you, both sandbox and production, and an **Authorization header value**: a long random string Claude generates on your laptop (also stored as `REVENUECAT_WEBHOOK_AUTH`).
7. **API keys:** note the **public** SDK key for Android; create a **secret key (v2)** with read and write access to customers, for the backend.

**Hand over:** the Android public SDK key. The secret key goes into Supabase secrets (`REVENUECAT_SECRET_KEY`).

**Claude wires it in:** RevenueCat SDK in the Android app, logged in with the Supabase user id; webhook handler, reconciliation and account deletion in the backend.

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
| Resend (+ domain before real users) | Email sign-in for everyone |
| Play Console + first internal build | Play products, the 12-tester clock |
| Razorpay test mode | Web purchase testing |
| RevenueCat | M9 purchases |
| Razorpay live + Play production | Launch |
