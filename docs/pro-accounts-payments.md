# ZineMaker: Pro accounts, templates, payments and ads (M8–M10 design)

2026-11-30 · decided with Milan · replaces parts of D5, D6, D7 and D10 (see §14)

## 1. Summary

- **Free users never sign in.** Free limits (3 zines for life, 20 PDF exports a month) are counted on the device. Free users see ads.
- **Pro needs an account** (email or Google), works on web and Android, removes ads, and adds **saved custom templates** synced across devices.
- **Supabase** runs sign-in, the database and the backend functions (free plan, kept awake by a GitHub Actions job).
- **Google Play Billing** sells Pro in the Android app, **Razorpay** sells it on the website (all countries). **RevenueCat** handles Play and is the one record of who has Pro; our backend records Razorpay payments into it.
- The backend never receives photos. Zines and photos stay on the device (plus the manual `.zine` backup file).
- The app trusts only a **signed, expiring Pro pass** from our backend.

## 2. Decisions log (2026-11-30)

| # | Decision |
|---|---|
| O1 | Free users don't sign in; limits counted per device (resettable by clearing data, accepted) |
| O3 | Email sign-in: Supabase's built-in options (one-time email code and/or magic link); Google sign-in too |
| O13 | Android app ID `dev.milanpatel.zinemaker` |
| O15 | Single-use rotating refresh tokens with reuse detection (Supabase built-in) |
| O16 | Stay on `zinemaker-3q0.pages.dev`; buy a domain later (before launch or if a provider requires one) |
| O17 | Supabase (free plan + keepalive), not Firebase |
| S1 | Pro cloud = saved templates only; Google Drive sync dropped |
| T1 | Templates have a "keep my text" switch (off by default) |
| T2 | Free users can't save templates; they get 3 built-in ones (the 3 samples reworked into 3 slightly different looks) |
| T3 | Templates apply to new zines only |
| T4 | After Pro ends, templates kept 45 days then deleted; big notice at purchase and refund |
| Prices | ₹59 first month then ₹99/month; ₹199 for 3 months (no renewal); ₹799/year; ₹1,599 lifetime |
| O21 | After a free user's first export, one screen offers both ₹59/1 month and ₹199/3 months side by side ("best value" on 3 months); each once per account |
| O20 | Razorpay for all web buyers; Paddle dropped; Stripe not used |
| RC | Keep RevenueCat (Play + single entitlement record) |
| O22 | Ads: permanent small bottom banner for free users; a large inline ad on the export screen replaces the full-page ad |
| Email | Resend as the custom email sender |
| Backups | Database backups start once real users are on board |

## 3. Still open (not blocking the start of M8)
| # | Question | Recommendation |
|---|---|---|
| O6 | Offline Pro pass lifetime | 14 days, refreshed every 24 h online |
| O8 | After a chargeback | Pro off, account flagged, web purchases blocked until support |
| O9 | Play Integrity / reCAPTCHA checks on API calls | Monitor first, enforce before launch |
| O10 | Refund policy | 14 days for one-time purchases; subscriptions cancel at period end |
| O11 | Device cap for Pro accounts | None at launch (friend keys have their own 2-device rule) |
| O12 | What survives account deletion | Hashed-id purchase records for tax and fraud only |
| O23 | Show the email one-time code, the magic link, or both | One-time code (works across devices, no link setup) |

## 4. System shape

```
 Web app (Cloudflare Pages)            Android app (Flutter)
 supabase-js · Razorpay Checkout       supabase_flutter · purchases_flutter (Play)
            │  Supabase session (rotating refresh tokens)
            ▼
 Supabase: Auth · Postgres (row-level security) · Edge Functions · pg_cron
   ├─ /entitlement      signs the Pro pass
   ├─ /razorpay/order   creates orders/subscriptions server-side
   ├─ /webhooks/razorpay   (X-Razorpay-Signature, HMAC-SHA256 of raw body)
   ├─ /webhooks/revenuecat (Authorization header)
   ├─ templates sync (via Postgres + RLS)
   └─ pg_cron: reconciliation, 45-day template clean-up
            │
            └─► RevenueCat REST API (Play state; records Razorpay purchases; deletion)

 GitHub Actions: keepalive query every 3 days (Discord alert on failure)
 Zines and photos: device only
```

## 5. Sign-in and sessions
- Supabase Auth with **Google** and **email** (one-time code and/or magic link, O23), email confirmed before buying.
- One account per email; Google and email accounts with the same verified address are linked.
- Sessions: short-lived access token plus **single-use rotating refresh token with reuse detection** (Supabase built-in). "Sign out everywhere" and server-side revoke after chargebacks or bans.
- Storage: Android encrypted storage (Keystore); web session handled by `supabase-js` (PKCE flow).
- Abuse: Supabase Auth rate limits and CAPTCHA option (hCaptcha or Turnstile) on email sign-in; App/Play Integrity checks on Edge Functions per O9.
- Sign-in appears only for Buy, Restore, or templates.

## 6. Pro entitlement
### 6.1 Products
| Product id | Price | Play | Razorpay |
|---|---|---|---|
| `pro_monthly` | ₹59 first month, then ₹99 | Auto-renewing base plan + intro offer | Subscription plan + first-cycle offer |
| `pro_3month` | ₹199, no renewal | Prepaid plan | One-time order granting 90 days |
| `pro_yearly` | ₹799 | Auto-renewing | Subscription plan |
| `pro_lifetime` | ₹1,599 | One-time product | One-time order |
All map to one RevenueCat entitlement `pro`. The ₹59 and ₹199 offers are once per account, checked server-side.

### 6.2 Source of truth and the Pro pass
- A `purchases` table in Postgres records every purchase from both stores; Pro = any purchase currently active (subscription in period, 3-month pack within 90 days, lifetime not refunded) or a manual grant.
- The app calls the entitlement function after sign-in, purchase, restore, and every 24 h online. It returns a pass signed with our Ed25519 key: `{ sub, pro, until, iat, exp, kid }`. Same `zmp1` shape as the friend-key pass.
- Apps verify with the embedded public key; offline the pass is trusted until `exp` (O6). Zines are never deleted, only Pro features pause.

### 6.3 Purchase flows
- **Android:** `purchases_flutter` → Play → RevenueCat validates/acknowledges → app calls entitlement refresh → backend asks RevenueCat → pass. SDK "success" alone never unlocks Pro. Pending payments (UPI) show "Payment pending".
- **Web:** app asks the backend to create the Razorpay order/subscription (amount and plan set server-side, user id in notes) → Razorpay Checkout → backend verifies the payment signature and the webhook → records purchase → records it in RevenueCat → pass.
- **Restore:** Play's restore on Android; signing in on web.

### 6.4 Webhooks (both providers)
- Verify first (Razorpay HMAC of the raw body; RevenueCat auth header, constant-time compare), cap size, then store the event with `UNIQUE(provider, event_id)`; duplicates return 200 and do nothing.
- After storing, re-fetch the truth (Razorpay payment/subscription API, RevenueCat customer API) and apply it in one transaction. Answer 200 only after the event is stored.
- Each purchase moves one way: `pending → active → (expired | refunded | charged_back | revoked)`; out-of-order events can't resurrect a refunded purchase.

### 6.5 Reconciliation
Daily `pg_cron` job re-checks purchases changed in the last 30 days plus a random sample, fixes differences, and alerts (Discord) on any fix or repeated webhook failures.

### 6.6 Refunds, chargebacks, fraud
- Refund or chargeback → Pro off at next pass refresh; templates locked and deleted after 45 days (T4); chargeback flags the account (O8).
- Subscriptions cancelled → Pro until the period ends.
- Razorpay disputes arrive as `payment.dispute.*` events.
- Card testing and repeated checkouts are slowed by the rate limits in §8.

### 6.7 Account deletion
Deletes the Supabase user, templates, sessions and the RevenueCat customer automatically; keeps only what O12 allows. Web deletion page satisfies Play.

## 7. Templates (Pro)
### 7.1 What a template is
A zine with the personal parts removed: format, page count, paper, layout, backgrounds, text modes and styles, photo slots keeping only Fill/Fit. Photos are never included; words only with "keep my text".

Example (format version 1; full shape in `shared/schema/template.v1.json`, matching the real zine model):
```json
{ "kind": "zinemaker.template", "formatVersion": 1, "id": "t_m3k9q2ab7f", "name": "Summer look",
  "keepText": false,
  "zine": { "format": "booklet", "pageCount": 12, "paper": "a4", "layout": "photo-left",
    "background": { "pattern": "dots", "spacingMm": 5, "color": "grey", "opacity": 0.55, "photoMat": "grid" },
    "pages": [ { "photo": { "mode": "fill" }, "title": "", "textMode": "caption", "caption": "", "body": "",
                 "backMode": "blank", "backText": "", "background": "inherit" } ] } }
```
Pages have no `role` (it follows from page number and layout); `photo` holds only the slot's Fill/Fit choice. `pages` is abbreviated here; it always has `pageCount` entries.
- `templateFromZine(zine, {keepText})` and `zineFromTemplate(t)` are pure core functions on both platforms, covered by shared fixtures.
- **Spec:** `shared/schema/template.v1.json` (JSON Schema). Web and the backend validate with it; Dart is tested against the same valid/invalid fixture files.
- **Versioning:** integer `formatVersion`, migrations on the device; an app never edits a template newer than it understands.
- Checked against the demo model; the M5/M6 autosave code is re-read before building.

### 7.2 Seamless saving
- "Save as template" in the editor menu, and a card on the export screen. One tap, no dialog; auto name and on-device thumbnail (grey placeholders, never uploaded); toast with Rename and Undo; "Update or save as new" when saving the same look again.
- New zine screen: "Start from" Blank, Built-in (3), My templates.
- Templates tab in the library: rename, duplicate, delete with undo.
- Free users see the button with the Pro prompt.

### 7.3 Sync and limits
- Saved on the device first, synced through Postgres with row-level security (only the owner, only while Pro). Each row: `id, user_id, name, body (jsonb), format_version, rev, updated_at, deleted_at`.
- Conflicts: both copies kept ("… (from other device)").
- Limits: 200 templates per account, 64 KB each, schema-valid, no image data; enforced in the database (check constraints plus a validation function).
- After Pro ends: locked, deleted after 45 days by `pg_cron`; re-buying within 45 days restores them.

## 8. Rate limits
| What | Key | Limit |
|---|---|---|
| Sign-in, sign-up, email codes | Supabase Auth | Supabase's built-in limits (tightened in dashboard) + CAPTCHA |
| Entitlement refresh | user | 30 / hour |
| Create Razorpay order/subscription | user | 5 / 10 min, 20 / day |
| Create Razorpay order/subscription | IP | 20 / hour |
| Template writes | user | 60 / hour |
| Account deletion | user | 3 / day |
| Webhooks | — | Not limited; rejected first if the signature fails |

Counted in a Postgres `rate_buckets` table inside the Edge Functions; constants in one file.

## 9. Ads (free users, M10)
- **Android:** AdMob with Google's consent tool (UMP). **Web:** AdSense with Google's "Privacy & messaging" consent.
- Personalised only with consent; otherwise non-personalised. Consent text and privacy page also cover India's DPDP Act.
- **Bottom banner:** small, permanent, every screen for free users, with a gap from the editor's page strip.
- **Export screen:** one large inline ad (e.g. medium rectangle) beside the export result; replaces the full-page ad (O22). The first-export offer screen shows no ad.
- Ads never receive zine content. Pro removes all ads.

## 10. Supabase free plan
- Keepalive: GitHub Actions every 3 days runs one real query; Discord alert on failure.
- Custom SMTP via Resend for auth emails.
- Backups: added once real users are on board (weekly `pg_dump` from GitHub Actions or the $25 Pro plan).

## 11. Things to verify before M9
- Play: a Play-selling app may unlock Pro bought on the website (ask Play support in writing).
- Razorpay: international cards approval, subscription offers for the first cycle, UPI autopay limits.
- RevenueCat: recording Razorpay purchases through its API for a custom store, and Play prepaid plans.
- GST registration and invoices for Razorpay sales (accountant).

## 12. Milestones
- **M8 Accounts and templates:** Supabase project wiring, sign-in (Google + email), sessions, schema and RLS, template format and sync, the 3 built-in templates, rate limits, account deletion, keepalive.
- **M9 Pro and payments:** RevenueCat + Play products, Razorpay orders/subscriptions and webhooks, Pro pass, intro-offer screen, reconciliation, refunds and chargebacks, the 45-day clean-up.
- **M10 Ads and consent.**

## 13. Accounts
See `accounts-setup.md` for step-by-step setup and what Claude wires in.

## 14. Earlier decisions this replaces
- D5-P1, D5-P2, D5-T3 Drive backup → dropped (S1).
- D5-P3 sign in to create → free users never sign in (O1).
- D5-T2 Firebase Auth → Supabase Auth (O17).
- D6a no server, Firestore counters → Supabase backend; free counters on the device.
- D6b Paddle on the web → Razorpay (O20).
- D6c manual RevenueCat deletion → automatic.
- D7b full-page export ad → inline export-screen ad (O22).
- D10 placeholder app ID → `dev.milanpatel.zinemaker`.
