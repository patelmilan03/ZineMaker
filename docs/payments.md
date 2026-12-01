# ZineMaker: payments and subscriptions

**Deferred until after a workable product (Milan, 2026-12-01).** Nothing here is built yet. Until then Pro status comes from the friend-key pass. Moved out of `pro-accounts-payments.md` and `accounts-setup.md` unchanged; section numbers refer to the original files.

## Summary (from §1)
- **Google Play Billing** sells Pro in the Android app, **Razorpay** sells it on the website (all countries). **RevenueCat** handles Play and is the one record of who has Pro; our backend records Razorpay payments into it.

## Decisions (from §2, decided 2026-11-30)
| # | Decision |
|---|---|
| Prices | ₹59 first month then ₹99/month; ₹199 for 3 months (no renewal); ₹799/year; ₹1,599 lifetime |
| O21 | After a free user's first export, one screen offers both ₹59/1 month and ₹199/3 months side by side ("best value" on 3 months); each once per account |
| O20 | Razorpay for all web buyers; Paddle dropped; Stripe not used |
| RC | Keep RevenueCat (Play + single entitlement record) |

### Fees per sale (approximate, at about ₹86 per US dollar)
| Price | Paddle (5% + $0.50, dropped) | Google Play (15%) | Razorpay (~2%) |
|---|---|---|---|
| ₹59 | ≈ ₹46 | ≈ ₹9 | ≈ ₹1 |
| ₹99 | ≈ ₹48 | ≈ ₹15 | ≈ ₹2 |
| ₹199 | ≈ ₹53 | ≈ ₹30 | ≈ ₹4 |
| ₹799 | ≈ ₹83 | ≈ ₹120 | ≈ ₹16 |
| ₹1,599 | ≈ ₹123 | ≈ ₹240 | ≈ ₹32 |

Razorpay international cards cost more (about 3%).

## Still open (from §3)
| # | Question | Recommendation |
|---|---|---|
| O8 | After a chargeback | Pro off, account flagged, web purchases blocked until support |
| O10 | Refund policy | 14 days for one-time purchases; subscriptions cancel at period end |

## Full system shape with payments (from §4)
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

## Products, flows, webhooks, reconciliation, refunds (from §6)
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

## Pro from purchases (from §6.2)
- A `purchases` table in Postgres records every purchase from both stores; Pro = any purchase currently active (subscription in period, 3-month pack within 90 days, lifetime not refunded) or a manual grant.

## Payment rate limits (from §8)
| What | Key | Limit |
|---|---|---|
| Create Razorpay order/subscription | user | 5 / 10 min, 20 / day |
| Create Razorpay order/subscription | IP | 20 / hour |
| Webhooks | — | Not limited; rejected first if the signature fails |

## Things to verify before M9
- Play: a Play-selling app may unlock Pro bought on the website (ask Play support in writing).
- Razorpay: international cards approval, subscription offers for the first cycle, UPI autopay limits.
- RevenueCat: recording Razorpay purchases through its API for a custom store, and Play prepaid plans.
- GST registration and invoices for Razorpay sales (accountant).

## Milestone (from §12)
- **M9 Pro and payments:** RevenueCat + Play products, Razorpay orders/subscriptions and webhooks, Pro pass, intro-offer screen, reconciliation, refunds and chargebacks, the 45-day clean-up.

## Secrets (from accounts-setup.md §0)
| Value | Secret? | Where it lives |
|---|---|---|
| RevenueCat public SDK key (Android) | No | App config, committed |
| RevenueCat secret API key | **Yes** | Edge Function secret `REVENUECAT_SECRET_KEY` |
| RevenueCat webhook auth value | **Yes** | Edge Function secret `REVENUECAT_WEBHOOK_AUTH` + RevenueCat dashboard |
| Razorpay key id | No | Web config |
| Razorpay key secret, webhook secret | **Yes** | Edge Function secrets `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET` |
| Play service account JSON | **Yes** | Uploaded only into RevenueCat; delete the local file afterwards |
| Razorpay test mode | Web purchase testing |
| RevenueCat | M9 purchases |
| Razorpay live + Play production | Launch |

## Setup (from accounts-setup.md §3–5)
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

## What unblocks what (from accounts-setup.md §9)
| Step | Unblocks |
|---|---|
| Play Console + first internal build | Play products, the 12-tester clock |
