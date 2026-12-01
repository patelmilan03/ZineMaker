# ZineMaker: Pro accounts, templates, payments and ads (M8–M10 design)

2026-11-30 · decided with Milan · replaces parts of D5, D6, D7 and D10 (see §14)

## 1. Summary

- **Free users never sign in.** Free limits (3 zines for life, 20 PDF exports a month) are counted on the device. Free users see ads.
- **Pro needs an account** (email or Google), works on web and Android, removes ads, and adds **saved custom templates** synced across devices.
- **Supabase** runs sign-in, the database and the backend functions (free plan, kept awake by a GitHub Actions job).
- Payments (Play Billing, Razorpay, RevenueCat) → moved to [payments.md](payments.md) (deferred until after a workable product).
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
| O22 | Ads: permanent small bottom banner for free users; a large inline ad on the export screen replaces the full-page ad |
| Email | Resend as the custom email sender |
| Backups | Database backups start once real users are on board |
| Payments | Prices, first-export offer (O21), Razorpay (O20), RevenueCat (RC) → moved to [payments.md](payments.md) (deferred until after a workable product). |

## 3. Still open (not blocking the start of M8)
| # | Question | Recommendation |
|---|---|---|
| O6 | Offline Pro pass lifetime | 14 days, refreshed every 24 h online |
| O9 | Play Integrity / reCAPTCHA checks on API calls | Monitor first, enforce before launch |
| O11 | Device cap for Pro accounts | None at launch (friend keys have their own 2-device rule) |
| O12 | What survives account deletion | Hashed-id purchase records for tax and fraud only |
| Pay | Chargeback (O8) and refund policy (O10) → moved to [payments.md](payments.md) (deferred until after a workable product). |
| O23 | Show the email one-time code, the magic link, or both | One-time code (works across devices, no link setup) |

## 4. System shape

```
 Web app (Cloudflare Pages)            Android app (Flutter)
 supabase-js                           supabase_flutter
            │  Supabase session (rotating refresh tokens)
            ▼
 Supabase: Auth · Postgres (row-level security) · Edge Functions · pg_cron
   ├─ /entitlement      signs the Pro pass
   ├─ templates sync (via Postgres + RLS)
   └─ pg_cron: 45-day template clean-up

 GitHub Actions: keepalive query every 3 days (Discord alert on failure)
 Zines and photos: device only
```

Payment parts of this diagram (Razorpay, RevenueCat, Play, webhooks, reconciliation) → moved to [payments.md](payments.md) (deferred until after a workable product).

## 5. Sign-in and sessions
- Supabase Auth with **Google** and **email** (one-time code and/or magic link, O23), email confirmed before buying.
- One account per email; Google and email accounts with the same verified address are linked.
- Sessions: short-lived access token plus **single-use rotating refresh token with reuse detection** (Supabase built-in). "Sign out everywhere" and server-side revoke after chargebacks or bans.
- Storage: Android encrypted storage (Keystore); web session handled by `supabase-js` (PKCE flow).
- Abuse: Supabase Auth rate limits and CAPTCHA option (hCaptcha or Turnstile) on email sign-in; App/Play Integrity checks on Edge Functions per O9.
- Sign-in appears only for Buy, Restore, or templates.

## 6. Pro entitlement
Until payments land, Pro status comes from the existing **friend-key pass** only, not from purchases (Milan, 2026-12-01). Products, prices, purchase flows, webhooks, reconciliation, refunds and chargebacks (old §6.1, §6.3–6.6) → moved to [payments.md](payments.md) (deferred until after a workable product).

### 6.2 The Pro pass
- For now Pro = a valid friend-key pass or a manual grant. The `purchases` table that later decides Pro → moved to [payments.md](payments.md).
- The app calls the entitlement function after sign-in, purchase, restore, and every 24 h online. It returns a pass signed with our Ed25519 key: `{ sub, pro, until, iat, exp, kid }`. Same `zmp1` shape as the friend-key pass.
- Apps verify with the embedded public key; offline the pass is trusted until `exp` (O6). Zines are never deleted, only Pro features pause.

### 6.7 Account deletion
Deletes the Supabase user, templates, sessions automatically (and the RevenueCat customer, once payments exist); keeps only what O12 allows. Web deletion page satisfies Play.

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
| Template writes | user | 60 / hour |
| Account deletion | user | 3 / day |

Payment rate limits (Razorpay orders, webhooks) → moved to [payments.md](payments.md) (deferred until after a workable product).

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

## 11. Things to verify before payments
→ moved to [payments.md](payments.md) (deferred until after a workable product).

## 12. Milestones
- **M8 Accounts and templates:** Supabase project wiring, sign-in (Google + email), sessions, schema and RLS, template format and sync, the 3 built-in templates, rate limits, account deletion, keepalive.
- **M9 Pro and payments** → moved to [payments.md](payments.md) (deferred until after a workable product).
- **M10 Ads and consent.**

## 13. Accounts
See `accounts-setup.md` for step-by-step setup and what Claude wires in. Payment accounts (Play Console billing, Razorpay, RevenueCat) are in `payments.md`.

## 14. Earlier decisions this replaces
- D5-P1, D5-P2, D5-T3 Drive backup → dropped (S1).
- D5-P3 sign in to create → free users never sign in (O1).
- D5-T2 Firebase Auth → Supabase Auth (O17).
- D6a no server, Firestore counters → Supabase backend; free counters on the device.
- D6b Paddle on the web → Razorpay (O20).
- D6c manual RevenueCat deletion → automatic.
- D7b full-page export ad → inline export-screen ad (O22).
- D10 placeholder app ID → `dev.milanpatel.zinemaker`.
