# ZineMaker: architecture

2026-11-27 · the result of decisions D1–D9 in `decisions.md` (which holds the options and reasoning behind each choice). Product rules live in `free-vs-pro.md`.

## 1. The shape of the system

```
                ┌──────────────────────────── user's device ────────────────────────────┐
                │                                                                       │
  Website       │  web/  TypeScript + Vite (static files on Cloudflare Pages)            │
  (browser)     │    core (pure TS) ─► renderer (Canvas 2D) ─► PDF (pdf-lib)             │
                │    UI (vanilla TS) · IndexedDB · three.js tutorial · CSS 3D            │
                │                                                                       │
  Android app   │  app/  Flutter + Riverpod, clean architecture                          │
                │    core (pure Dart) ─► renderer (dart:ui Canvas) ─► PDF (`pdf`)        │
                │    UI (Flutter) · Drift/SQLite + files · Transform 3D                  │
                │    fold tutorial = web/ tutorial bundle in a WebView                   │
                └───────┬──────────────┬──────────────┬──────────────┬──────────────┬───┘
                        │              │              │              │              │
             Firebase Auth +    user's own       RevenueCat     AdMob / AdSense   Sentry,
             Firestore (count   Google Drive     (Pro status;   (ads; never see   PostHog
             of zines/exports)  (zine backups,   Play Billing,  zine content)     (crashes,
                                drive.file)      Paddle on web)                   anon events)
```

There is **no server of ours**. Every page, every PDF and every photo is processed on the device. Photos and zine content go only to the device and the user's own Google Drive.

## 2. Two codebases, one behaviour

The website is TypeScript and the app is Flutter (D2), so the core logic, the page renderer and the PDF builder exist twice. One rule keeps them identical:

- **The TypeScript core is the source of truth.** It's ported from the demo's pure modules (`config`, `imposition`, `layout`, `textfit`, `model`, `foldmotion`).
- **Shared fixtures.** A script in `web/` writes JSON files of expected results to `shared/fixtures/`: imposition, page boxes, photo maths, text-fit line breaks and sizes, backgrounds, tier rules and fold matrices. The Dart tests read the same files and must match.
- **Visual goldens.** From the print milestone, both platforms render the sample zines to images, and the images are compared within a tolerance.
- **What "match" means (D3c).** Two outputs match when sheet sizes, page order and rotation are identical, every box and photo placement agrees within ±0.05 mm, line breaks and font sizes are identical, and the rendered pages look the same within the visual tolerance.
- **One renderer per platform (D2c).** On each platform a single renderer draws the editor, the thumbnails, the 3D views and print.
- **Fallback (D2).** If the TypeScript app can't be made to match after several rounds of fixes, the website moves to Flutter web built from `app/`. Platform services sit behind interfaces so that move stays cheap.

The fold tutorial is the exception: it exists only in TypeScript. The Android app shows the web tutorial bundle in a WebView (D4c), so `foldmotion` is never ported to Dart.

## 3. Repository layout (D9b)

```
ZineMaker/
  web/               TypeScript + Vite: app, info pages, fixture generator, tutorial bundle
  app/               Flutter app
  shared/fixtures/   generated JSON, read by both test suites
  firebase/          Firestore rules, rules tests, emulator config
  docs/              decisions, architecture, free-vs-pro, open questions
  zinemaker-handoff/ frozen reference (demo, screens, reference PDFs, original tests)
```

All of it lives in one private GitHub repo, with GitHub Actions running every suite on each push (D9a). No secrets are ever committed.

## 4. Inside each app

### Web (`web/`)
| Layer | What | Notes |
|---|---|---|
| core | config + tier map, imposition, layout, textfit, model, foldmotion | Pure TS, no DOM; ported from the demo |
| render | `drawPage` on Canvas 2D | Editor, thumbnails, 3D, print at 300 DPI |
| pdf | pdf-lib 1.17.1 | JPEG 0.92 for photo pages, PNG for text pages (D3b) |
| images | import, 1600 px previews, print-size decode | libheif WebAssembly loaded only when a HEIC photo is picked (D3d) |
| storage | IndexedDB + `navigator.storage.persist()` | Zines as JSON, photos as blobs (D5-T1) |
| ui | vanilla TS screens, URL routing, undo/redo | Grown from the demo's `ui/*` (D2a) |
| 3D | CSS 3D (carousel, page turn), three.js current release (tutorial) | D4a |
| services | Firebase JS SDK, Google Identity Services (Drive token), RevenueCat web SDK, AdSense, PostHog, Sentry | Each behind a small module interface |

### Android (`app/`), clean architecture with Riverpod
| Layer | What |
|---|---|
| domain | Pure Dart port of the core (no Flutter imports), entities, use cases (create zine, export, back up…) |
| data | Drift database (zine JSON + sync columns), photo files, Drive client, Firestore client, RevenueCat |
| presentation | Screens, Riverpod providers, `Transform`-based carousel and page turn, WebView tutorial, booklet SVG steps |
| platform | Renderer (`dart:ui` Canvas → `PictureRecorder` → image), PDF (`pdf` package), JPEG encoder: Android `Bitmap.compress` over a method channel (D3a), HEIC via Android's decoder (Android 9+) |

## 5. Data

The demo's model is the starting point (HANDOFF.md §2):
`Zine { id, name, format, pageCount, paper, layout, background, pages[], … }`, `Page { photo, title, textMode, … }`, `Photo { imageId, mode, zoom, quarter, fine, panX, panY }`.

Planned changes:
- **Format version** on every stored zine, so old zines and backups migrate.
- **Sync metadata** (local): revision, last backed-up revision, device id, pending-count flags.
- **Lock state** for zines beyond the free limit.
- **Photo layouts** (free): pages get several slots. The exact model waits on open questions B1–B3.

**Backup format (D5-P2, D5-T4)**
- Drive: `ZineMaker/<zine>/zine.json` plus one file per original photo.
- Manual backup file: a `.zine` ZIP with the same content and a format version. Importing always adds a copy.

## 6. Accounts, sync and quotas

**Sign-in (D5-P3, D5-T2)**
- Signed out, people can browse the samples, the 3D preview and the fold tutorial.
- New or Edit asks for Google sign-in through Firebase Auth. The Firebase user id is the user's id everywhere, including RevenueCat.

**Drive access**
- The app asks only for the `drive.file` scope: it can see only files ZineMaker created.
- Android requests it through `google_sign_in`. The web uses Google Identity Services tokens, which last about an hour and renew silently.

**Sync (D5-P1)**
- On sign-in, and periodically after that, the app downloads any zine that's newer in Drive.
- If both copies changed, both are kept. The other one appears as "… (from other device)".

**Offline-first (D5-P4)**
- Editing and export work offline; backups wait until the device is online.

**Quotas (D5-T3, D6e), stored in Firestore `users/{uid}` (D6a)**
| Counter | Free | Pro | Rules |
|---|---|---|---|
| Zines created, lifetime | 3 | unlimited | Only goes up. New, Duplicate and import count; samples and Drive restores don't. Zines past the limit can be edited, but 3D preview, export, test sheet and backup are locked |
| PDF exports per calendar month (UTC, to confirm) | 5 (was 20; D6e amended 2026-12-02) | unlimited | Only goes up within a month. New PDF builds count; Save again and the test sheet don't |

- Free users also get 4 layouts: 3 built-in plus 1 custom layout, saved on the device only (not backed up or synced).
- Offline creations and exports are counted on the device and settled when the device is online (D6d, D6e).
- Because export runs on the device, a modified client could skip these checks. That's accepted.

**Account deletion (D6c)**
- Deletes the Firebase account, the Firestore document, local zines and the RevenueCat record (that last step is handled by hand).
- The ZineMaker folder in Drive is deleted only if the user chooses to.

## 7. Pro and payments (D6)
- Pro is one non-consumable product and one `pro` entitlement in RevenueCat.
- **Android:** Google Play Billing through `purchases_flutter`.
- **Web:** RevenueCat's web SDK with Paddle as the processor (the business is in India), or Stripe if it accepts the business.
- Both apps read the entitlement directly from RevenueCat and cache it for offline use.
- **One tier map:** `TIERS` (feature → free | pro) stays the single source, ported to both codebases and covered by the fixtures. New keys: `zines.unlimited`, `exports.unlimited`. `layout.swap` becomes free.
- **To verify before building:** one-time products through RevenueCat Web Billing and Paddle, and Play's policy on web-bought Pro unlocking in the app.

## 8. Ads and consent (D7)
- **Networks:** AdMob on Android with Google's consent tool (UMP). AdSense on the web with Google's "Privacy & messaging".
- **Consent:** personalised ads only with consent. Anyone who says no gets non-personalised ads.
- **Bottom strip:** on every screen except sign-in. In the phone editor it sits below the page strip, with a gap.
- **After each real PDF export:**
  - Android: an AdMob interstitial, which closes when the network allows.
  - Web: a "Your PDF is ready" screen with print tips, one ad unit, and a Save button that unlocks after 5 seconds.
  - The fold test sheet never triggers an ad.
- **Privacy:** ad slots are separate from the editor and never receive zine content.

## 9. Analytics and crashes (D8)
- **Sentry** (Flutter and browser SDKs) for crashes and errors. Personal data, zine text and file paths are stripped before sending.
- **PostHog** for usage statistics, on by default with a switch to turn them off. The website sends a short fixed list of events with a random id per browser, and never who is signed in. The Android app sends more (D8b).

## 10. Hosting, CI and tests (D9)
- **Website:** Cloudflare Pages, with a preview per branch. It uses `*.pages.dev` until the name check, then the bought domain.
- **Android:** release builds go to Play's internal testing track first.
- **CI on every push:**
  - web: typecheck, Vitest, build, fixtures up to date
  - app: `flutter analyze`, `flutter test` with fixtures and goldens
  - firebase: rules tests on the emulator
  - Playwright browser flows and visual goldens, from the print milestone

## 11. Privacy guarantees and who receives what

| Service | Receives | Never receives |
|---|---|---|
| Google (Firebase Auth) | Google account identity | Zine content |
| Firestore | Per-user counters (zines created, exports this month) | Zine content |
| User's Google Drive | Zine JSON and original photos (`drive.file` only) | — (it's the user's) |
| RevenueCat, Google Play, Paddle/Stripe | Purchase and Firebase user id | Zine content |
| AdMob / AdSense | Standard ad requests; personalised only with consent | Zine content, photos |
| Sentry | Stack traces, device info, scrubbed messages | Zine text, photos, file names |
| PostHog | Events and screen names with a random id per browser or phone. Android also sends error reports, and the account id and email of someone signed in | Photos, zine names. From the website also any identity or zine text |

## 12. Still open (see `open-questions.md`)

Needed before print output on Flutter (M4):
- F2: where M4's reference images come from, and Flutter's pixel tolerance

Needed before the free-feature milestone:
- B1–B3: photo layout data model, margins, full-bleed sheet margin
- B4: size nudge on full-page text
- B5: undo/redo granularity
- B12: manual duplex flip
- B14: credit line placement

Needed before payments or launch:
- price (D1)
- UTC month boundary
- RevenueCat one-time product checks
- name and domain

Not blocking:
- stickers (D2)
- pages as images (D3)
- Pro design-first items (D6)
- iPhone login rule (C9)
