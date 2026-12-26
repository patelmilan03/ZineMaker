# ZineMaker: architecture decisions

> 2026-11-30: D5 (Drive backup, Google-only sign-in, sign in to create), D6 (no backend, Firestore, Paddle) and D7b (full-page export ad) are superseded by [pro-accounts-payments.md](pro-accounts-payments.md).

Every decision Milan approves lands here: context, options, the decision and its consequences. Newest at the bottom. Product (free vs Pro) decisions stay in `free-vs-pro.md`; open items are tracked in `open-questions.md`.

---

## D1. Mobile stack: Flutter

2026-11-27 · approved by Milan

**Context.** ZineMaker ships on Android first and iPhone later. The demo is vanilla JS; its pure modules (`config`, `imposition`, `layout`, `textfit`, `model`, `foldmotion`) were written to port line for line to Dart. Milan works in Flutter/Dart with Riverpod and clean architecture.

**Options considered.**
| Option | For | Against |
|---|---|---|
| **Flutter** | Milan's skills; one codebase for Android and iPhone; first-party plugins for ads (`google_mobile_ads`), payments (`purchases_flutter`), sign-in (`google_sign_in`) and Drive (`googleapis`); `dart:ui` Canvas has the same primitives as the browser 2D canvas | No three.js: 3D preview and fold tutorial must be rebuilt; a JS website would mean two implementations of the core |
| Capacitor (wrap the web app) | One codebase for web and Android; demo code runs unchanged; fastest to Android | JS/TS instead of Flutter; community plugins for sign-in and AdMob; WebView memory limits at 300 DPI (A3 booklet page ≈ 35 MB canvas); less native feel |
| React Native (Expo) | Shares the JS core with a JS website | New framework; community AdMob; three.js awkward; language cost without full sharing |
| Native Kotlin | Best Android integration | iPhone later means a second app |

**Decision.** Flutter, with Riverpod and clean architecture.

**Consequences.**
- The pure modules are ported to Dart and the demo's tests are ported with them; they are the parity check against the demo.
- The 3D preview and fold tutorial need a Flutter-side renderer (decision 4).
- Whether the website shares this codebase is decision 2.
- iPhone later reuses the same codebase; Apple's login rule (guideline 4.8) is a known iPhone-phase item.

---

## D2. Web stack: a separate TypeScript web app

2026-11-27 · approved by Milan (Claude Code had recommended Flutter web + a static site)

**Context.** The website is a full zine maker plus info pages (privacy, terms, how-to-print FAQ, demo video, licence notices) and Pro checkout. Mobile is Flutter (D1). Plugin checks on 2026-11-27: RevenueCat's Flutter SDK supports web via Web Billing; Google's official `google_adsense` Flutter package is limited to web games (general ad widget invite-only); `google_sign_in` on web uses Google Identity Services with short-lived access tokens.

**Options considered.**
| Option | For | Against |
|---|---|---|
| Flutter web app + static info site | One codebase for core, renderer, PDF, state and UI; same text engine (Skia) as Android | 2–3 MB first load; AdSense needs HTML embedding outside the Flutter view; heavier in phone browsers |
| **Separate TypeScript web app, grown from the demo** | Light and fast; demo's canvas renderer, pdf-lib and three.js already work; AdSense works natively; the demo is already the reference behaviour | Every feature is built twice (web + Flutter); two renderers that must be kept in step |
| Separate web UI + Dart core compiled to JS | Core logic has one source | Renderer and UI still twice; JS-interop build pipeline |

**Decision.** A separate TypeScript web app, evolved from the demo. It also serves the info pages and Pro checkout.

**Consequences.**
- Two implementations of the core logic, renderer and PDF output: TypeScript (web) and Dart (Android/iPhone). Keeping them identical needs a parity strategy (D2b).
- The PROMPT's "one renderer" rule now holds per platform, not across platforms (confirmation in D2c).
- Feature work is roughly doubled for UI; the milestone plan must account for it.
- Web-side plugin choices (AdSense, Google Identity Services, RevenueCat Web SDK) are made separately from the Flutter ones in decisions 5–7.
- **Fallback (Milan, 2026-11-27):** if the TypeScript web app still can't produce results matching the Flutter app after several rounds of fixes, switch the web app to Flutter web built from the Flutter codebase. The static info pages stay either way. Keeping the Flutter app's platform code behind interfaces (storage, sign-in, ads, file saving) keeps that switch cheap.

### D2a. Web UI approach: vanilla TypeScript + Vite

2026-11-27 · approved by Milan

**Options.** Vanilla TS + Vite (demo modules and DOM helper move over almost unchanged; smallest bundle; complex screens stay hand-written) · React + Vite (biggest ecosystem; UI rewritten) · Svelte + Vite (light; smaller ecosystem; UI rewritten).

**Decision.** Vanilla TypeScript, built with Vite. The demo is ported to TypeScript module by module, so it stays the reference behaviour while it changes. Info pages are plain HTML pages in the same Vite project (multi-page build).

**Consequences.** No framework runtime; state, undo/redo and routing are written by hand on top of the demo's immutable zine updates. Vite gives dev server, TypeScript checks and production builds; it is a free, open-source dev dependency.

### D2b. Parity between web and Flutter: shared fixtures + visual goldens

2026-11-27 · approved by Milan

**Options.** Shared JSON fixtures + visual comparison · shared fixtures only · tests ported by hand on each side.

**Decision.** The TypeScript core is the source of truth. A script generates JSON fixtures of expected results (imposition, page boxes, photo maths, text-fit line breaks and sizes, background resolution, fold matrices at sample times); the Dart tests load the same files and must match. From the print-output milestone, both platforms also render the sample zines to images that are compared within a tolerance.

**Consequences.** A change to core behaviour lands in TypeScript first, regenerates the fixtures, and the Dart side follows until its tests pass. The fixtures live in one shared folder both test suites read.

### D2c. "One renderer" means one renderer per platform

2026-11-27 · confirmed by Milan

**Decision.** On each platform a single page renderer draws every page for the editor, thumbnails, 3D and print. The web and Flutter renderers are kept identical by the D2b parity tests.

---

## D3. Rendering and PDF on each platform

2026-11-27 · approved by Milan

**Context.** Pages are drawn at 300 DPI by the same renderer the editor uses, encoded as JPEG 0.92 (photo pages) or PNG (text-only pages), and placed on landscape sheets per the imposition. Line breaks are decided by our own `textfit` with Courier Prime (monospaced) on both platforms, so text layout does not depend on either platform's text engine.

### D3a. Flutter: `dart:ui` Canvas + the `pdf` package
**Options.** `pdf` (DavBfr, Apache-2.0) · Syncfusion PDF (commercial licence) · Android's native `PdfDocument` via a platform channel (Android only).
**Decision.** Pages drawn with `dart:ui` Canvas through `PictureRecorder`, turned into images at 300 DPI, and placed on sheets with the `pdf` package.
**Consequences.** `dart:ui` can encode PNG but not JPEG. In the print milestone Claude Code benchmarks a native Android JPEG encoder against a pure-Dart one and brings the numbers to Milan before choosing.
**Encoder (2026-11-30, picked by Milan).** Android's `Bitmap.compress` through the `zinemaker/jpeg` method channel. On a OnePlus CPH2707 it encoded 20 A3-booklet pages (2480 × 3508 px, quality 92) in 4.3 s against 16.4 s for pure-Dart `package:image`, with identical PSNR and peak memory within 21 MB (`docs/m4-jpeg-benchmark.md`). Android only: there is no iPhone build planned or testable (no Apple developer account, iPhone or Mac), so no iOS encoder is written. Dashed cut lines through `pdf`'s graphics API are to be confirmed in that milestone. The same author's `printing` package can later open Android's print dialog (not decided).

### D3b. Web: keep pdf-lib 1.17.1
**Options.** Keep pdf-lib 1.17.1 · `@cantoo/pdf-lib` (maintained fork, same API) · jsPDF (different API).
**Decision.** Keep pdf-lib 1.17.1, installed from npm and bundled by Vite (no CDN fallback needed in a real site). Move to the fork only if a bug appears.
**Consequences.** Zero change to the reference output. Upstream has had no release since 2021; we only embed images and draw lines, so the exposure is small.

### D3c. What "match the demo's layout exactly" means
**Decision.** Two PDFs match when: sheet sizes, page order and rotations are identical; every page box and photo placement is equal within ±0.05 mm; line breaks and font sizes are identical; rendered pages are visually equal within a small tolerance (visual goldens from D2b). Pixel-identical output is not required (anti-aliasing and JPEG encoders differ).
**Consequences.** This is the acceptance test for the print milestone on both platforms.

### D3d. HEIC photos: native on Android, lazy-loaded libheif on the web
**Options.** Lazy-load a WebAssembly libheif decoder on the web · refuse HEIC on the web.
**Decision.** Android uses its native HEIF decoder (Android 9+). The web app downloads a libheif WebAssembly decoder (~1–2 MB) only when someone picks a HEIC photo and converts it in the browser.
**Consequences.** libheif is LGPL: shipped as a separate, dynamically loaded file and listed in the licence notices. Android 8 and older can't decode HEIC: those users get a clear message (exact minimum Android version is a later decision). EXIF orientation must be tested on both platforms with real phone photos, since not every decode path applies it automatically.

---

## D4. 3D preview and folding tutorial

2026-11-27 · approved by Milan

**Context.** In the demo, the home carousel and the page-turn preview use CSS 3D transforms; the mini-zine fold tutorial is a three.js r160 scene (lit desk, soft shadows, scissors and props, orbit drag, timeline scrubbing, user's pages or page numbers); booklet fold help is illustrated SVG steps.

### D4a. Web: same approach, three.js upgraded
**Decision.** Keep CSS 3D for the carousel and page-turn preview and three.js for the fold tutorial, moving three.js from r160 to the current release (installed from npm).
**Consequences.** The upgrade is re-tested against the demo's look (lighting and colour handling changed across three.js releases); the fold-motion tests run against the new version.

### D4b. Flutter: carousel and page-turn preview with Transform widgets
**Options.** Built-in `Transform` with a perspective `Matrix4` · draw them in the tutorial's 3D engine.
**Decision.** Built-in `Transform` widgets showing page images drawn by our renderer. No dependency.

### D4c. Flutter: fold tutorial is the web tutorial inside a WebView
**Options.** WebView of the web tutorial · `flutter_scene` (Flutter GPU, still documented as preview) · `three_js` Dart port (community, native ANGLE layer) · custom simple Canvas renderer (no shadows or props).
**Decision.** The web app's three.js tutorial is built as a standalone bundle, shipped inside the Android app's assets, and shown in Flutter's official WebView (`webview_flutter`). The app sends it the 8 page images (rendered by the Flutter renderer at tutorial resolution).
**Consequences.**
- One tutorial codebase (TypeScript); identical look on web and Android; works offline.
- `foldmotion` does not need a Dart port; its tests stay on the TypeScript side.
- The tutorial bundle needs a small, documented message interface (page images in; step/close events out).
- Opening the tutorial costs about a second; it needs WebGL in Android's System WebView (near-universal). A fallback to the illustrated steps covers devices without WebGL.
- Booklet fold help (SVG steps) is ported natively to Flutter.

---

## D5. Local storage, Google sign-in and Drive backup

2026-11-27 · approved by Milan (free zine limit still being clarified, see D5-T3)

### D5-P1. Drive restores automatically; conflicts keep both copies
**Options.** Auto-restore, keep both · manual restore only · auto-restore, newest wins.
**Decision.** On sign-in (and periodically while signed in) the app lists the user's Drive backups and downloads any zine newer than the local copy. If the same zine changed on two devices since the last backup, both are kept: the other copy appears as "… (from other device)".
**Consequences.** Each zine carries sync metadata (last backed-up revision, device id) locally. No live merging. Zines follow people between web and Android.

### D5-P2. Drive backup is a folder per zine
**Options.** Folder per zine · one file per zine (as first written in the doc).
**Decision.** `ZineMaker/<zine>/` in the user's Drive holds `zine.json` plus one file per original photo. Photos upload once; text edits re-upload only `zine.json`. This amends the doc's "same format as the free backup file": same *content*, folder instead of single file.
**Consequences.** Far less mobile data per edit. The manual backup file (D5-T4) packs the same content into one file.

### D5-P3. Browse first, sign in to create
**Options.** Browse first, sign in to create · sign in at first launch · create without sign-in.
**Decision.** Sample zines, the 3D preview and the fold tutorial work signed out. Tapping New or Edit asks for Google sign-in.

### D5-P4. Offline-first
**Options.** Offline-first · require a connection.
**Decision.** Once signed in, zines live on the device; editing and PDF export work offline; Drive backup waits until online; Pro status is cached. Ads don't show offline.

### D5-T1. Flutter storage: Drift (SQLite), photos as files
**Options.** Drift (SQLite) · sembast (JSON documents) · plain JSON files.
**Decision.** Drift: a zine is a JSON column plus typed columns for listing and sync state; versioned migrations. Original photos and previews are files in the app's private folder. The web keeps the demo's IndexedDB and calls `navigator.storage.persist()`.

### D5-T2. Sign-in: Firebase Authentication with the Google provider
**Options.** Google directly (google_sign_in + Google Identity Services) · Firebase Auth (Google provider).
**Decision.** Firebase Authentication with Google as the only provider, on web (Firebase JS SDK) and Android (`firebase_auth` with `google_sign_in`). The Firebase user id is the user's id everywhere, including RevenueCat.
**Consequences.**
- A Firebase project is needed (free for Google sign-in). Creating it waits for Milan's go-ahead.
- Drive access (`drive.file` scope, only files ZineMaker creates) is still requested from Google separately: on Android through `google_sign_in`'s authorization call, on the web through Google Identity Services' token client (≈1 h tokens, renewed silently while the Google session lives). Web and Android OAuth clients must live in the same Google Cloud project (the Firebase project) so both see the same Drive files.
- Firebase issues verifiable ID tokens, useful if decision 6 adds a backend.

### D5-T3. Free tier: 3 zine creations per account, for life
**Context.** Asked how the free 5-zine Drive backup should behave when a 6th zine appears. Milan replaced the question with a product rule: free accounts get a fixed number of zines; more needs Pro. First set at 5, then reduced to 3 by Milan the same day. This reverses "Unlimited saved zines: Free" (logged in `free-vs-pro.md`).
**Options considered for the 6th zine.** Soft wall, one extra · soft wall, any number · hard wall.
**Decision.**
- A free Google account can create **3 zines in its lifetime**. Deleting a zine removes it but never gives the creation back (closes the delete-and-recreate loophole).
- Creations that count: New, Duplicate, importing a `.zine` file. Not counted: the three sample zines; restoring an existing zine from Drive on another device (same zine, not a new creation).
- **Soft wall, any number:** when the quota is used, tapping New shows the Pro prompt; the user can dismiss it and keep creating. Every zine created after the 3rd can be edited, but its **3D preview, PDF export, fold test sheet and Drive backup are locked** until Pro, each showing the Pro prompt.
- Buying Pro unlocks every zine.
**Consequences.**
- The lifetime count must live with the account, not the device, so reinstalling or switching devices can't reset it. Where it's stored (and how it's protected from tampering) is part of decision 6.
- Drive backup for free users now covers 3 zines (was 5): a free user's unlocked zines are at most 3, and locked ones are not backed up.
- Offline creation must still count: the device records the creation and reconciles with the account count when online. Exact behaviour when offline and over quota is decided in decision 6.
- `TIERS` gains a key for unlimited zines (`'zines.unlimited': 'pro'`) and config gains `FREE_ZINE_LIMIT = 3`.

**Follow-up: reusing an unlocked zine is allowed** (no longer the only safeguard: a monthly export quota was added in D6e). Milan asked what stops a free user from re-filling one unlocked zine and exporting it forever. Options: accept reuse · cap free exports per month · lock a zine's photos after export · count large rewrites as new creations. **Decision: accept reuse.** The limit caps the library, not printing; reuse is real friction, every free export shows a full-page ad, and Pro sells on formats, paper, layouts and no ads. Any technical stop would also hit honest users fixing typos or reprinting.

### D5-T4. Manual backup file: a ZIP `.zine` file
**Options.** ZIP `.zine` · other format.
**Decision.** One `.zine` file: a standard ZIP holding `zine.json` (with a format version number) and the original photos, the same content as a Drive backup folder. Importing always adds a copy, never overwrites.

---

## D6. Payments, the zine count, and no backend of our own

2026-11-27 · approved by Milan

**Context.** Pro is a one-time purchase tied to the Google account, tracked by RevenueCat: Google Play Billing in the Android app, RevenueCat Web Billing on the website. The free tier allows 3 zine creations per account for life (D5-T3), so that count must live with the account. Export happens on the device, so a modified client can always skip a check; the aim is to stop casual bypassing and reinstall resets.

### D6a. The count lives in Firestore; no server of our own
**Options.** Firestore with security rules · own FastAPI + PostgreSQL server · Firebase Cloud Functions (Blaze plan).
**Decision.** One Firestore document per user (`users/{uid}`) in the existing Firebase project. Security rules allow a user to read only their own document and to change the creation count only by +1, never down. Pro status is read by the apps straight from RevenueCat (`purchases_flutter` on Android, `@revenuecat/purchases-js` on the web) with the Firebase user id as RevenueCat's app user id.
**Consequences.**
- Nothing to host. Services in use: Firebase (Auth + Firestore, free tier), RevenueCat, Google Drive (the user's own), Google Play, the web processor (D6b).
- Firestore rules get their own tests (Firebase emulator) in the accounts milestone.
- RevenueCat app user ids are set by the client; Firebase ids are long and random, so impersonation is impractical. Accepted.
- To verify before the payments milestone: that RevenueCat Web Billing (and Paddle through RevenueCat) sells a one-time, non-subscription product; older RevenueCat docs said subscriptions only.

### D6b. Business in India: plan for Paddle on the website
**Context.** Stripe accepts new Indian businesses by invite only.
**Decision.** The website sells Pro through RevenueCat with **Paddle** as the processor (Paddle is the merchant of record and handles sales tax/VAT), unless Stripe accepts the business first. The app uses Google Play Billing, unaffected.
**Consequences.** The web code talks only to RevenueCat's web SDK, so switching between Paddle and Stripe is configuration, not code. Paddle's fees are higher than Stripe's; pricing (still open) should account for it.

### D6c. Account deletion removes everything; Drive folder optional
**Decision.** "Delete my account" (in the app and on the website) deletes the Firebase account, the Firestore document, local zines and the RevenueCat customer record, after a clear warning that Pro is lost. It asks separately whether to delete the ZineMaker folder in the user's Drive. RevenueCat deletion needs a secret API key we won't ship in clients, so it is a request we process by hand within a stated number of days (documented in the privacy policy).
**Consequences.** A simple deletion-request inbox or form is needed for the RevenueCat step; the web deletion page satisfies Google Play's web requirement.

### D6d. Offline creations are allowed and settled online
**Decision.** A zine made offline is created and marked pending. When online, it is counted against the account; if that puts it over the free limit it becomes locked (still editable, no export/preview/backup).

---

## D7. Ads and consent

2026-11-27 · approved by Milan

**Context.** Free users see a bottom ad strip and one full-page ad after each export; Pro removes ads. Personalised ads only with consent; EU/UK need a Google-certified consent tool. Ads never receive zine content.

### D7a. AdMob (Android) + AdSense (web), Google's consent tools
**Options.** AdMob + AdSense with Google's consent tools · the same plus mediation (e.g. AppLovin MAX) from the start.
**Decision.** Android: AdMob through Google's official `google_mobile_ads` plugin, consent through its built-in User Messaging Platform (UMP). Web: AdSense with Google's free "Privacy & messaging" consent message. Mediation can be added later once traffic is known.
**Consequences.** AdMob and AdSense accounts are needed (created only with Milan's go-ahead). AdSense approval for an app-like site is a risk; the info pages carry the content AdSense reviews. Users who decline consent get non-personalised ads.

### D7b. Full-page ad: AdMob's own interstitial; a "PDF ready" tips page on the web
**Options.** AdMob interstitial + web tips page · our own 5-second screen on both · Android only.
**Decision.** Android: a standard AdMob interstitial after each real export, then the save prompt; Google decides when it can be closed. Web: a "Your PDF is ready" screen with printing and folding tips, one ad unit, and a Save button that unlocks after 5 seconds.
**Consequences.** On Android the doc's "skippable after 5 seconds" becomes "closes when the ad network allows". The web tips page gives the ad real content beside it, which AdSense requires.

### D7c. Where the bottom strip shows
**Decision.** Every screen except the sign-in screen, including the 3D preview, the fold tutorial and the website's info pages. On phones it sits below the editor's page strip (logged earlier), with a visible gap so taps on the page strip don't land on the ad (AdMob's accidental-click rule).

### D7d. Only real PDF exports trigger the full-page ad
**Decision.** The fold test sheet doesn't show the full-page ad.

---

## D6e. Free export quota: 20 PDFs a month; Pro unlimited

2026-11-27 · approved by Milan (added after D7, numbered with D6 because it uses the same account counter)

**Context.** After accepting zine reuse (D5-T3 follow-up), Milan added an export quota for free accounts as another Pro selling point.
**Options.** 20 per month · 10 per month · 50 lifetime. What counts: new PDF builds only · every save. Offline: count locally and settle · require a connection. At the limit: Pro prompt with reset date · Pro prompt only.
**Decision.**
- A free account gets **20 print-ready PDF exports per calendar month**; Pro is unlimited.
- Only building a new print-ready PDF counts. "Save again" of the same file and the fold test sheet don't.
- Offline, the device keeps its own count for the month and blocks at 20; when online it adds its exports to the account count. Two devices used offline at once could slightly exceed the quota; accepted.
- At the limit, Export shows "Monthly exports used — resets on <date>" with Buy Pro. Editing, 3D preview and the test sheet keep working.
**Consequences.**
- The Firestore user document gains an export counter per month; rules allow it only to go up within a month.
- `TIERS` gains `'exports.unlimited': 'pro'`; config gains `FREE_EXPORTS_PER_MONTH = 20`.
- Assumption to confirm later: the month boundary is UTC, so the reset date shown may differ by a day from local time.

**Amended 2026-12-02 (Milan).** The free quota drops from 20 to **5 print-ready PDFs a month** (`FREE_EXPORTS_PER_MONTH = 5` in both codebases). Export shows free users a small "N exports left this month" box; Pro users don't see it. Free layouts are capped at 4: the 3 built-in ones plus 1 custom layout saved on the device only.

---

## D8. Analytics and crash reports

2026-11-27 · approved by Milan

**Context.** Logged earlier: cookieless website visit counts, anonymous in-app events, crash reports. Tools were open. Nothing sent may contain zine text, photos or file names.

### D8a. Crash and error reports: Sentry on web and Android
**Options.** Sentry on both · Crashlytics (Android) + Sentry (web) · Crashlytics only.
**Decision.** Sentry's official Flutter and browser SDKs, one project per platform, free plan to start. A `beforeSend` filter strips personal data, zine text and file paths.

### D8b. Visits and in-app events: PostHog in anonymous, cookieless mode
**Options.** PostHog anonymous · Firebase / Google Analytics · Plausible (visits only).
**Decision.** PostHog (EU hosting; changed to US by Milan on 2026-12-25, #258) on the website (cookieless, in-memory persistence) and in the app, configured never to identify a person: no user id, no person profiles. A short, fixed list of events (e.g. zine created, PDF exported, Pro prompt shown, Pro bought) defined in one place in each codebase.
**Changed for Android** (Milan, 2026-12-25, #261). The app uses PostHog's SDK, which also sends screens, unfiltered error reports and, for someone signed in, their account id and email. It is on by default (Milan, 2026-12-25, after first choosing off); "Allow usage statistics" under Privacy turns all of it off.
**Changed for the website** (Milan, 2026-12-25, #272). Each browser keeps a random id in localStorage and sends which screens are opened, so PostHog can show funnels, paths and stickiness. Still no cookies, account id, email or person profiles. On by default; "Allow usage statistics" turns it off and deletes the id. Visitors are told rather than asked first (Milan, 2026-12-25): a small notice on the front page and in the library, until it is answered.
**Consequences.** Sentry and PostHog accounts are needed (created only with Milan's go-ahead). Both go on the privacy page.

---

## D9. Repository, hosting, CI and testing

2026-11-27 · approved by Milan

### D9a. One private GitHub repository, GitHub Actions for CI
**Options.** One private GitHub monorepo · two repos · GitLab.
**Decision.** A single private GitHub repository holding the web app, the Flutter app, shared fixtures, Firebase rules and docs. GitHub Actions runs every test suite on each push.
**Consequences.** Creating the GitHub repository waits for Milan's go-ahead. Secrets (keystores, API keys, service accounts) never enter the repo: `.gitignore` from the first commit, CI secrets in GitHub's encrypted settings.

### D9b. Folder layout
**Decision.** The `ZineMaker/` folder is the repo root:
```
ZineMaker/
  web/               TypeScript + Vite web app and info pages
  app/               Flutter app (Android first)
  shared/fixtures/   JSON fixtures generated by web/ core, read by both test suites
  firebase/          Firestore rules, rules tests, emulator config
  docs/              decisions, architecture, free-vs-pro, open questions
  zinemaker-handoff/ frozen reference: demo, screens, references, original tests
```
`docs/` moves up from `zinemaker-handoff/docs/`; the handoff folder is no longer edited. Its HANDOFF.md and PROMPT.md still say `docs/…`, which now means the root `docs/`.

### D9c. Website hosting: Cloudflare Pages
**Options.** Cloudflare Pages · Firebase Hosting (free plan transfer cap ~360 MB/day) · Netlify.
**Decision.** Cloudflare Pages, with a preview link per branch. The free `*.pages.dev` address is used until the name check; the domain is bought after it (launch checklist).
**Consequences.** A Cloudflare account is needed (created only with Milan's go-ahead). The Firebase project's authorised domains must include the Pages address.

### D9d. Test tools: Vitest, Playwright, flutter_test, Firebase emulator
**Options.** Vitest + Playwright + flutter_test · keep plain Node test scripts.
**Decision.** Web core and units: Vitest. Browser flows and visual goldens (rendered pages, PDFs rasterised to images): Playwright. Flutter: `flutter_test` with the shared fixtures and golden images, `integration_test` on an emulator. Firestore rules: Firebase emulator tests. The demo's tests are ported first and are the acceptance tests for the core logic.

---

## D10. Flutter project setup (M0)

2026-11-27 · approved by Milan

- **Application ID: placeholder `dev.placeholder.zinemaker`.** Options were `com.milanpatel.zinemaker`, a placeholder, or a custom ID. The ID is permanent once published on Google Play, so it **must be replaced before the first Play upload** (tracked in `open-questions.md`).
- **Folder structure: MVVM, following Flutter's official architecture guide.** Milan asked for whatever is closest to a typical MVVM setup. `lib/ui/<feature>/{view_models,widgets}` (views + view models), `lib/ui/core/` (shared widgets, theme), `lib/data/{repositories,services}`, `lib/domain/` (the pure zine core ported in M2, no Flutter imports), `lib/render/` (the one page renderer, used by UI and PDF), `lib/routing/`.
- **Riverpod with code generation** (`riverpod_annotation` + `riverpod_generator` + `build_runner`). Riverpod notifiers act as the view models.
- **Versions pinned by the installed Flutter 3.41.2 (Dart 3.11):** `flutter_riverpod` 3.3.1, `riverpod_annotation` 4.0.2, `riverpod_generator` 4.0.3. Newer generator releases need Dart 3.12+; upgrading Flutter is Milan's call. CI uses the same Flutter version.
- **Generated `*.g.dart` files are committed**; CI regenerates them and fails if they differ.
- **Web toolchain (installed in M0):** TypeScript 7.0, Vite 8.4, Vitest 5.1.

---

## D11. TypeScript core and shared fixtures (M1)

2026-11-27 · approved by Milan (Claude Code's recommendations C1–C12 from the M1 plan, accepted as a set)

**Context.** M1 ports the demo's pure modules (`config`, `imposition`, `layout`, `textfit`, `model`, `foldmotion`) to TypeScript, test-first, and adds the fixture generator from D2b. The approved docs left a dozen details open: where the fold matrices go when Dart never ports `foldmotion`, which three.js the port uses, how text is measured, how fixtures are written and checked, and how the core stays pure.

### D11a. Fold-motion fixtures are web-only
**Options.** Generate them alongside the others (Dart ignores the file) · don't generate them · generate them in a separate `web-only/` folder.
**Decision.** `shared/fixtures/web-only/foldmotion.json`: fold poses at five points of every step. Dart's fixture loop skips `web-only/`.
**Consequences.** D2b's "fold matrices" fixtures exist without implying a Dart port (D4c). They are the oracle for the three.js upgrade (D11b).

### D11b. three.js stays at r160 (0.160.0) until M5
**Options.** Upgrade to the current release now (D4a) · pin r160 in M1 and upgrade with the tutorial UI in M5.
**Decision.** `three` 0.160.0 and `@types/three` 0.160.0, pinned exactly. `three` is a runtime dependency of `web/` (the tutorial ships it); only tests and the fixture generator use it in M1.
**Consequences.** M1 proves the port alone. In M5 the upgrade must leave `web-only/foldmotion.json` unchanged within the fixture tolerance, or the change is explained and the fixture regenerated.

### D11c. `foldmotion` receives three.js as a parameter
**Options.** Keep the demo's injection (`createFoldMotion(THREE, dims)`), typed by the `Matrix4` and `Vector3` it uses · import three.js inside the core.
**Decision.** Injection. The core imports three.js types only.
**Consequences.** The core has no runtime dependency and matches the demo line for line.

### D11d. The fixture generator runs on Node's built-in TypeScript support
**Options.** Node type stripping (`node scripts/fixtures.ts`) · a `tsx` dev dependency · run it through Vitest.
**Decision.** Node type stripping (Node 22.18+; CI uses the latest Node 22). `tsconfig` gains `allowImportingTsExtensions` and `erasableSyntaxOnly`.
**Consequences.** Imports inside `web/` use `.ts` extensions; no enums or namespaces in TypeScript. `@types/node` (22.x, dev only) was added so the generator and tests typecheck.

### D11e. Text width: a fixed Courier Prime advance per code point
**Options.** A constant advance per code point · a per-glyph advance table extracted from the font · each platform measures with its own text engine.
**Decision.** `courierMeasureEm(text)` = number of Unicode code points × `TYPE.advanceEm`. Read from the demo's Courier Prime files: every glyph, regular and bold, advances 1228 of 2048 units (0.599609375 em; `isFixedPitch` set). Both platforms use it for line breaks.
**Consequences.** Line breaks no longer depend on a text engine, which D3c needs. In M3 the renderer measures with this instead of canvas `measureText`, a small change from the demo (which measured 0.6 em through the browser, with Courier New as fallback). Glyphs Courier Prime lacks (emoji, CJK) are open question F1, needed before M3.

### D11f. Fixture numbers: full precision, compared with a tolerance
**Options.** Full double precision, Dart compares with a tolerance · round to 6 decimals in the generator · exact equality.
**Decision.** Numbers are written exactly as JavaScript prints them. Dart compares integers, strings, booleans and line breaks exactly, and other numbers within `1e-9 × max(1, |expected|)`. `Infinity` (fitText's default `maxLines`) is written as `null`.
**Consequences.** Last-bit differences between Dart and V8 maths don't fail tests; real porting errors do. The rule is written in `shared/fixtures/README.md`.

### D11g. The model's clock and ids are injectable
**Options.** An optional `{ now, newId }` parameter on `createZine` and `duplicateZine` · strip ids and times from fixtures · fake the globals in the generator.
**Decision.** Optional `deps: { now?: () => number; newId?: () => string }`; without it the demo's behaviour is unchanged.
**Consequences.** Fixtures are byte-identical across runs. The Dart port gets the same seam.

### D11h. Format, paper and similar fields are string literal unions
**Options.** Literal unions plus the demo's runtime checks · plain strings · enums.
**Decision.** Literal unions (`'mini' | 'booklet'`, `'a4' | 'letter' | 'a3' | 'a5'`, …); runtime validation stays. Tests of invalid input cast (`'tabloid' as never`).
**Consequences.** Stored JSON is unchanged. Invalid inputs are covered by fixtures as `{ "error": … }` cases.

### D11i. `.gitattributes` pins the fixtures to LF
**Options.** `shared/fixtures/** text eol=lf` only · LF for the whole repo · none (normalise before comparing).
**Decision.** The fixtures folder only.
**Consequences.** The byte-for-byte check also passes on Windows checkouts with `core.autocrlf=true`. Whole-repo line endings stay a separate cleanup decision.

### D11j. A core-only typecheck keeps the core free of DOM and Node APIs
**Options.** A second `tsconfig` for `src/core` with only the ES2022 library · convention only.
**Decision.** `web/tsconfig.core.json`; `npm run typecheck` runs both configs.
**Consequences.** Using `document`, `window` or `node:*` in the core fails the typecheck, which protects the line-for-line Dart port.

### D11k. `APP` lives in `config.ts`
**Options.** Merge `APP` into `config.ts` (as in the demo) and delete `app-info.ts` · keep `app-info.ts`.
**Decision.** Merged; `app-info.ts` and its test were removed (the test moved to `config.test.ts`).

### D11l. Tier map shape unchanged
**Decision.** `TIERS` stays a flat feature → `'free' | 'pro'` map. M1 adds `zines.unlimited` and `exports.unlimited` (Pro), makes `layout.swap` free and adds `FREE_ZINE_LIMIT = 3` and `FREE_EXPORTS_PER_MONTH = 20` (D5-T3, D6e). The per-zine locks for zines beyond the free limit are lock state handled in M8, not tier keys. Unknown keys stay locked, even for Pro.

**Also approved in M1:** the two fold-test checks the demo only printed (the cross at the end of the push, the eight-panel stack heights) are now real assertions.

---

## D12. Version numbering: SemVer, pre-1.0 while building

2026-11-27 · approved by Milan ("choose a relevant numbering system")

**Context.** The web app said `0.0.0`, the Flutter app's screen said `0.0.0` while its APK's versionName was `1.0.0`, and the demo said `0.1 demo`.
**Options.** SemVer pre-1.0 with one minor version per milestone · CalVer (year.month.n) · a bare build counter.
**Decision.**
- `MAJOR.MINOR.PATCH`, below 1.0 until launch. MINOR goes up once per finished milestone, PATCH for fixes. M1 is `0.1.0`.
- Web and app stay in sync (since 2026-12-26 the web menu reads `app/pubspec.yaml` when the site is built, so only that file and `app/lib/version.dart` are bumped): `web/package.json` `version` and `APP.version` in `web/src/core/config.ts`; `app/pubspec.yaml` `version: 0.1.0+1` and `appInfo.version` in `app/lib/domain/app_info.dart`.
- The Flutter build number (after `+`) is Android's versionCode. It goes up by one for every Play upload, independent of the version name.

**Consequences.** Each milestone's PR bumps both apps. 1.0.0 is the launch release.

---

## D13. Dart core (M2) and characters the print font lacks

2026-11-27 · approved by Milan (Claude Code's M2 recommendations and the F1 answer, accepted as a set)

**Context.** M2 ports the TypeScript core (except `foldmotion`, D4c) to pure Dart in `app/`, test-first against the shared fixtures. D10 only says "`lib/domain/` (the pure zine core ported in M2, no Flutter imports)". Open question F1 (characters Courier Prime doesn't have) had to be answered before M2 because one of its options would have changed text measurement in the core.

### D13a. Zines are hand-written immutable Dart classes
**Options.** Hand-written classes with `fromJson` / `toJson` / `copyWith` · `freezed` + `json_serializable` · raw `Map<String, dynamic>`.
**Decision.** Hand-written classes (`Zine`, `Page`, `Photo`, `BackgroundSettings`, `BackgroundOverrides`, plus the result types of each function), reading and writing exactly the web's JSON.
**Consequences.** No extra code generators; each class reads field for field like its TypeScript interface. Equality and `copyWith` are written by hand where needed.

### D13b. String values are Dart enums carrying their JSON names
**Options.** Enums with a wire name and a `parse` that throws on unknown values · plain strings.
**Decision.** Enums (`ZineFormat.mini` ↔ `'mini'`, `Paper.letter` ↔ `'letter'`, `ZineLayout.photoLeft` ↔ `'photo-left'`, …). `parse` throws `ArgumentError` with the web's message.
**Consequences.** Invalid input fails at the edge (parsing), which covers the fixtures' `{ "error": … }` cases. The Dart equivalent of D11h.

### D13c. The ported core lives in `lib/domain/core/`
**Options.** `lib/domain/core/` · directly in `lib/domain/`.
**Decision.** `lib/domain/core/{config,imposition,layout,textfit,model}.dart`, one file per web module. `lib/domain/` stays free for the entities and use cases of later milestones. `APP` moved into `config.dart` (as on the web, D11k); `lib/domain/app_info.dart` was removed.

### D13d. A test keeps the domain layer pure
**Options.** A test that scans `lib/domain` imports · a separate pure-Dart package (would amend D10).
**Decision.** `test/domain/purity_test.dart` fails if any file under `lib/domain` imports `package:flutter`, `flutter_riverpod`, `dart:ui` or `dart:io`.

### D13e. The app version stays in the shared fixtures
**Options.** Keep `APP` (with its version) in `config.json` · leave it out.
**Decision.** Keep it. The Dart fixture test then enforces D12's rule that web and app versions are equal.
**Consequences.** A version bump also means `npm run fixtures` in `web/`.

### D13f. Zines use only Courier Prime's own characters (answers F1)
**Options.** Allow only the font's characters · a second fixed width for other characters, drawn one by one with the system fallback font · bundle fallback fonts with known widths (e.g. Noto).
**Decision.** Only characters Courier Prime has can be printed. Measurement is unchanged (D11e). The editor (M5 web, M6 Android) refuses or replaces other characters with a clear message. The shipped font subsets are latin plus latin-ext, if latin-ext keeps the 1228/2048 advance (verified in M3); otherwise latin only. The demo's subset has 217 characters: ASCII, Latin-1, common punctuation such as ’ … – and €.
**Consequences.** Print output matches exactly on both platforms. Emoji, ₹, Devanagari and CJK can't be used until a font pack adds them (Pro font pack, design-first). The allowed set becomes a core rule in M3/M5 so both editors use the same list.

### D13g. How Dart tests read the fixtures
**Decision.** Tests read `../shared/fixtures/*.json` with `dart:io` (`flutter test` runs in `app/`); fixtures are not app assets. One loader and comparator (`test/domain/support/fixtures.dart`) applies the D11f rule: integers, strings, booleans, nulls, keys and list lengths exactly; other numbers within `1e-9 × max(1, |expected|)`. Every case runs; an unknown `fn` fails the test; `web-only/` is skipped. The M1 behaviour tests are ported to Dart alongside (`core_behaviour_test.dart`).

---

## D14. Print output on the web (M3)

2026-11-27 · approved by Milan (Claude Code's M3 recommendations M3-1 to M3-8 and the listed dependencies, accepted as a set)

**Context.** M3 ports the demo's `render.js`, `images.js` and `pdf.js` to TypeScript, self-hosts the print font, adds the 5 cm check line to the fold test sheet, and proves with Playwright that the web PDFs match the demo's per D3c. M3 has no UI yet (that's M5).

### D14a. Module layout: one folder per layer
**Options.** Folders per layer (`render/`, `images/`, `pdf/`, matching architecture §4) · flat files like the demo.
**Decision.** `web/src/render/{render,fonts}.ts`, `web/src/images/{images,store,sizing}.ts`, `web/src/pdf/{pdf,testsheet,filename}.ts`. Pure helpers (sizing, check-line geometry, file names) are separate files with Vitest unit tests.
**Consequences.** `render.ts` measures text with `courierMeasureEm` (D11e) instead of canvas `measureText`; with Courier Prime loaded both give 1228/2048 em per character, so line breaks equal the demo's. Saving is a plain download link; the demo's Claude-only download path is gone (HANDOFF §3). The demo's sample-art helpers (`importCanvas`, `copyImage`, `averageColor`) move with the UI in M5.

### D14b. Images sit behind an `ImageStore` interface
**Options.** An interface with an in-memory store now and IndexedDB in M5 · port `storage.js` now.
**Decision.** `ImageStore` (`getImage`, `putImage`, `deleteImage`) with `MemoryImageStore`; `useImageStore()` swaps it. IndexedDB arrives with the web app in M5 (D5-T1).

### D14c. Print font: Courier Prime latin + latin-ext from @fontsource
**Decision.** `@fontsource/courier-prime` 5.3.0 (OFL-1.1), regular and bold, subsets latin and latin-ext, bundled by Vite. Checked from the font files: every character either subset maps advances exactly 1228/2048 em (latin 217 characters, latin-ext 144 more), so D13f's condition holds and both subsets ship. Nunito (UI font) is deferred to M5.
**Consequences.** The allowed character set for the editor (D13f) is latin + latin-ext; it becomes a shared core list when the editors arrive (M5/M6).

### D14d. Synthetic test photos in `shared/test-images/`
**Options.** Small synthetic photos · the demo's art baked to JPEG · art generated at run time.
**Decision.** Four PNGs (portrait 1200×1600, landscape 1600×1200, square 1000×1000, low-res 400×300; 76 KB total) with coloured quadrants, a 100 px grid, a corner block, an up arrow, a centre cross and a grey ramp, so orientation, rotation, crop and scale errors are visible. Written by `npm run test-images` (`web/scripts/test-images.ts`, no dependencies) and committed. `shared/test-images/` is a new shared folder (not in D9b's list) so M4 can reuse the same inputs.

### D14e. Golden zine set: 15 PDFs
**Decision.** Mini-zine on A4 and Letter; booklets of 8, 12, 16 and 20 pages on A4 and Letter; squares background with Fit photos; dots background with plain mats and a turned, zoomed Fill photo plus page overrides; a text-left booklet with full pages that shrink to fit and a long title; fold test sheets for a mini (A4) and a 16-page booklet (Letter). Text comes from the demo's samples; photo transforms cycle through Fill/Fit, quarter turns, fine angles, zoom and pan. (The plan said 14; the fifteenth is the second test sheet.)

### D14f. Goldens are built fresh from the frozen demo on every run
**Options.** Build reference PDFs from the demo in the same Chromium on each run · commit PNG goldens (≈30–60 MB) · Git LFS.
**Decision.** Playwright opens two dev-server-only pages: one runs the frozen demo's `buildPdf` (its own fonts and vendored pdf-lib, read straight from `zinemaker-handoff/`), the other runs ours, on the same zines and photos. Both PDFs are compared in the browser: same sheet count and sizes; every placed page image within ±0.05 mm (from pdfjs's operator list); each sheet rasterised with `pdfjs-dist` at 150 DPI and compared with `pixelmatch` (threshold 0.1), failing above 0.1% differing pixels. The test sheet's new check-line strip (centre ±40 mm, 10–20 mm above the bottom edge) is masked. On failure both PDFs and a diff PNG per sheet are kept and uploaded by CI.
**Consequences.** Nothing binary enters git and the references can't go stale. First result: all 15 PDFs (75 sheet sides) match the demo with 0.0000% differing pixels. A deliberate mutation (page images shifted 0.1 mm plus a small text-baseline change) failed both the placement and the pixel checks on every sheet tested. M4 will need its reference images from a CI artifact or a small committed set (open question F2).

### D14g. The 5 cm check line on the fold test sheet
**Decision.** On every test-sheet side: a horizontal 50.00 mm line with 3 mm end ticks, centred, 12 mm above the bottom edge, with the caption "5 cm: if this measures 5 cm, you printed at 100%" (Helvetica 7 pt) above it and the existing fold-test label below. 5 cm on every paper, Letter included.

### D14h. Playwright runs in its own CI job
**Decision.** A separate `e2e` job: Node 22, `npm ci`, Playwright's Chromium cached by lockfile hash, `npx playwright install --with-deps chromium`, `npm run e2e`; `test-results/` and the HTML report uploaded only on failure. Locally the 15 goldens take about 65 s.

### D14i. Dependencies added in M3 (all free)
Runtime: `pdf-lib` 1.17.1 (MIT, D3b), `@fontsource/courier-prime` 5.3.0 (OFL-1.1). Dev only: `@playwright/test` 1.65.1 (Apache-2.0) plus its Chromium download, `pdfjs-dist` 6.5.438 (Apache-2.0), `pixelmatch` 8.0.0 (ISC). All pinned exactly.

---

## D15. Print output on Flutter (M4)

2026-11-30 · encoder picked by Milan (D3a); F2 answered by Milan ("use defaults": committed reference images); the rest are Claude Code's defaults, accepted with that answer

**Context.** M4 ports the web's print pipeline (`render.ts`, `images.ts`, `pdf.ts`) to Flutter and proves the Flutter PDFs match the web's per D3c.

### D15a. Module layout
**Decision.** `lib/platform/render/render.dart` (one renderer for editor, thumbnails, 3D and print, D2c), `lib/platform/images/images.dart` (`ImageStore`, `MemoryImageStore`, decode originals at print size), `lib/platform/pdf/pdf_builder.dart`, `lib/platform/jpeg/jpeg_encoder.dart`. Pure helpers (image sizing, the 5 cm check line, PDF file names) in `lib/domain/print/print_units.dart`, with the web's unit tests ported. Photo import and editing previews arrive with the editor in M6.

### D15b. Text drawing
**Decision.** Line breaks and sizes come from `textfit` (D11e); Flutter only draws each line with `ParagraphBuilder` at the computed baseline. Canvas 2D's `textBaseline` values map to the paragraph box (alphabetic: the paragraph's alphabetic baseline on y; top/middle/bottom: the box's top, centre, bottom).

### D15c. Print font
**Decision.** Courier Prime regular and bold TTFs in `app/assets/fonts/`, built by `app/tool/make_fonts.py` from the exact @fontsource 5.3.0 files the web bundles (D14c): latin and latin-ext merged per weight with fontTools. The script asserts every mapped character (358) is 1228/2048 em, and a test checks Flutter measures the same.

### D15d. PDF writing
**Decision.** `pdf` 3.12.0 (Apache-2.0), pinned exactly. Only low-level calls, in the web's order and units. Photo pages are JPEG at quality 92 from the Android encoder (D3a); pages without a photo are lossless RGB with Flate (the web embeds PNG, which pdf-lib also stores as Flate). Each page image is compressed as soon as it's drawn, using two of `pdf`'s internal classes (an image stream that is already compressed and a raw content stream) so no uncompressed page waits in memory until save. Placement operators match pdf-lib's (`q w 0 0 h x y cm /Im Do Q`).
**Consequences.** Upgrading `pdf` needs a check of those internals. `image` is pinned to 4.10.0 (4.11.0 doesn't compile against the archive 4.0.x that `pdf` 3.12 allows); it's used only by the benchmark and host tests.

### D15e. Reference images (answers F2)
**Options.** Commit a PNG set · take the web rasters from a CI artifact.
**Decision.** Committed. `npm run goldens` in `web/` builds all 15 golden zines (D14e) with the web pipeline, rasterises every sheet side with pdfjs at 150 DPI (the M3 comparison's settings) and writes `shared/goldens/<case>/sheet-<n>.png` as RGB PNGs (75 files, 13 MB). Rerun it after a deliberate change to web print output.

### D15f. How Flutter is compared with the web
**Decision.** Two tests over the same 15 zines.
- Structure (`pdf_builder_test.dart`): the Flutter PDF is parsed (a small reader independent of `pdf`): sheet count and sizes, page images in cell order within ±0.05 mm, image pixel sizes, JPEG for photo pages and Flate for the rest, one dashed cut line per mark, and the test sheet's 50.00 mm check line.
- Pixels (`golden_pixels_test.dart`): Flutter has no PDF rasteriser, so each sheet is composed as the PDF places it: pages rendered at print DPI by the Flutter renderer, photo pages through a JPEG round trip, scaled to 150 DPI, plus the dashed cut lines. The test sheet's Helvetica label and 5 cm line are masked (their geometry is checked in the structure test). Compared with a Dart port of pixelmatch 8 (threshold 0.1, anti-aliased pixels ignored), the web's rule.
**Tolerance.** Correct sheets differ from the web's by 0.05% to 1.6% of pixels, mostly the test photos' 1 px grid lines, which Flutter and Chrome resample differently. A single cap loose enough for that would miss a 0.1 mm page shift (about +0.45 percentage points on a text-only sheet). So each sheet side has a recorded baseline (`test/print/golden_pixel_baselines.json`); a sheet fails above its baseline + 0.25 percentage points, or above 2% in any case. Shifting every page 0.1 mm fails all 15 zines. Rerun with `UPDATE_PIXEL_BASELINES=1` after a deliberate change to either renderer and review the baselines diff.

### D15g. On-device checks
**Decision.** Two profile-mode screens outside the app: `lib/bench/jpeg_bench_main.dart` (the D3a benchmark) and `lib/bench/export_check_main.dart` (exports the golden booklet pattern as a 20-page A3 booklet with 12 MP photos, reports time and peak memory, and saves the PDF where `adb` can pull it). The golden zines are shared with the tests from `lib/bench/golden_cases.dart`, a port of `web/e2e/golden/cases.ts`.
**Result (2026-11-30, OnePlus CPH2707, Android 16, profile build).** The 20-page A3 booklet (10 photo pages from 12 MP originals, 5 sheets, 10 sides) exported in 7.5 s: 7.3 s drawing and encoding pages, 6 ms placing them, 0.16 s saving. Peak RSS 441 MB (118 MB at start). The PDF is 12.8 MB, A3 sheets, and was pulled and checked by eye.


---

## D16. Web app at demo parity (M5)

2026-11-30 · Claude Code's defaults, made while Milan was away ("go ahead" on M5 with no MVP scope picked). Every item below is reversible and waits for Milan's review; B5 is answered by default here.

**Context.** M5 ports the demo's screens to TypeScript on top of M1–M3 (core, renderer, PDF): library carousel, new zine, editor, 3D preview, export, fold tutorial, booklet fold steps. Scope read as option (a): demo parity as the web MVP, no accounts, payments or ads; zines live only in the browser.

### D16a. URL routing
**Options.** Path URLs with the History API · hash URLs (`#/zine/…`) · no URLs (the demo).
**Decision.** Path URLs: `/`, `/new`, `/zine/:id[?page=n]`, `/zine/:id/preview[?page=n&from=editor]`, `/zine/:id/export[?from=editor|preview]`. `web/src/app/router.ts` (pure, Vitest). Browser Back and Forward move between screens; a reload stays on the screen; a link to a zine that isn't in this browser goes to the library. Cloudflare Pages serves `index.html` for every path, so no redirect rules are needed.

### D16b. Undo and redo (answers B5 by default; agreed with the M6 thread)
**Decision.**
- One step per committed edit. Buttons, toggles, photo add/replace/remove, swap and background changes are one step each. Slider drags and photo pan, pinch and wheel zoom are one step when released.
- Typing in one text field merges into one step until a 1 s pause, a different field, or a page change.
- History lasts for one editor visit, up to 100 steps. Undo and redo autosave.
- Photos an edit replaced or removed stay stored until the editor closes, so undo can bring them back; then that zine's unused photos are deleted. The app also deletes orphaned photos at start-up.
- Header buttons, plus Ctrl/Cmd+Z, Ctrl/Cmd+Shift+Z and Ctrl+Y (also inside text fields, where they replace the browser's own undo).
- Snapshots of the whole zine (`web/src/app/history.ts`, Vitest). A zine is a few kB of JSON, so 100 snapshots are cheap.
**Consequences.** Android (M6) follows the same rules. Leaving the editor (to the 3D preview, for example) ends its history.

### D16c. Browser storage
**Decision.** The demo's IndexedDB layout, unchanged (`zines`, `images` with a `zineId` index, `meta`), with the demo's in-memory fallback when a browser refuses storage (the menu says so). `navigator.storage.persist()` is asked when the first zine is created, not at start-up, because Firefox shows a prompt. The image pipeline uses this store through D14b's `ImageStore`.

### D16d. Stored zines carry a format version
**Decision.** Every saved zine gets `formatVersion: 1` (architecture §5). Readers treat a missing version as 1. The first model change (M7 photo layouts) adds a migration.

### D16e. Characters the print font lacks (implements D13f)
**Decision.** `web/src/core/charset.ts` lists the 358 characters both shipped Courier Prime weights map (read with fontTools from M4's merged TTFs). Text fields, the new zine's title and renames drop any other character as it's typed and show "Some characters can't be printed with the zine's typewriter font, so they were left out." Tabs become spaces; line breaks stay. Pure, so M6 ports it as is.
**Consequences.** Emoji, ₹ and non-Latin scripts can't be typed until a font pack adds them (D13f).

### D16f. "Screens match the handoff screenshots": compared with the live demo
**Options.** Compare with the 7 handoff PNGs · drive the frozen demo and our app through the same steps and compare each screen.
**Decision.** The second. The handoff PNGs were taken from that demo with other zines, window sizes and moments, so they can't be matched pixel for pixel; the demo itself can. `web/e2e/app/screens.spec.ts` opens both in the same Chromium (reduced motion), goes home → new → editor → 3D preview → export → fold tutorial step 6, and compares each screen with pixelmatch (threshold 0.1), failing above 1% of pixels. The editor's header is masked, because ours adds undo and redo buttons. Result at 1280×800 and Pixel 7 sizes: 0.000% on every screen except New zine (0.002%).

### D16g. three.js upgraded to 0.187.0 (D4a, D11b)
**Decision.** `three` and `@types/three` 0.187.0, pinned exactly. `shared/fixtures/web-only/foldmotion.json` regenerates byte-identically, and the tutorial's step-6 screen matches the r160 demo's (D16f). `PCFSoftShadowMap` (deprecated) became `PCFShadowMap`.

### D16h. Fold tutorial as a standalone bundle for Android (D4c)
**Decision.** The three.js tutorial takes page images instead of drawing them (`web/src/tutorial/scene.ts`). The web app feeds it pages from our renderer (`foldsheet.ts`); `web/tutorial.html` (`standalone.ts`) is the bundle M6 ships in a WebView. Interface agreed with the M6 thread, documented by M6 in `docs/fold-tutorial-bundle.md`: `window.zmTutorial.start({ pageWidthMm, pageHeightMm, filledPages, pages: { yours, numbers } })` with 8 PNG data URLs per mode in page order; events `ready`, `step`, `fallback`, `close`, `pictures` as JSON strings to `window.ZmTutorial.postMessage`. The bundle draws the cut line itself.

### D16i. UI font
**Decision.** Nunito from `@fontsource-variable/nunito` 5.3.0 (OFL-1.1), pinned, replacing the demo's inlined base64 font.

### D16j. Hosting prepared, not set up
**Decision.** Cloudflare Pages (D9). `web/wrangler.toml`, `web/public/_headers` (a CSP that allows only our own files, no referrer, long caching for hashed assets) and `docs/deploy.md`. A Playwright project (`app-prod`) runs the app flows on the production build with those headers, so the CSP is tested. Creating the Pages project needs Milan's Cloudflare account.

### D16k. Kept from the demo for now
- **"Unlock Pro (demo)" switch in the menu.** Anyone can turn on Pro features for free; there's nothing to buy until M9. Remove it before payments exist.
- **"Nothing is uploaded" wording.** Still true in M5; it changes to the A2 line when Drive backup arrives (M8).
- **HEIC photos.** The libheif decoder (D3d) isn't in M5: browsers that can't read HEIC show the demo's "Try a JPEG or PNG" message.

### D16l. Version 0.5.0
**Decision.** Web and app both move to 0.5.0 (`app/pubspec.yaml` `0.5.0+5`), skipping 0.4.0, which M4 didn't use. Fixtures regenerated (D13e).

### D16m. Dependencies added in M5 (all free)
Runtime: `three` 0.187.0 (MIT, upgraded from 0.160.0), `@fontsource-variable/nunito` 5.3.0 (OFL-1.1). Dev: `@types/three` 0.187.0 (MIT). All pinned exactly.

---

## D17. Android app at demo parity (M6)

2026-11-30 · Claude Code's defaults while Milan was away (he said to leave product choices for later); each is reversible and listed for his review in the M6 PR. Undo/redo follows D16b, agreed with the M5 thread. (Numbered D17 because M5 records D16.)

**Context.** M6 ports the demo's screens to Flutter: home carousel, new zine, editor, 3D preview, export, fold help. Storage is Drift (D5-T1), the carousel and page turn use `Transform` (D4b), the mini-zine fold tutorial runs in a WebView (D4c).

### D17a. Storage layout
**Decision.** `AppDatabase` (`lib/data/db/`) with three tables: `zines` (id, the model's JSON, `formatVersion` = 1, name, created/updated, sample, `revision` counting local saves for M8's backup), `photos` (id, zine id, original and preview sizes) and `meta` (key → JSON: `seeded`, `proDemo`). Photo files live in the app's support folder as `photos/<id>.orig` (untouched original) and `photos/<id>.preview.jpg` (1600 px, quality 85). Drift is pinned to 2.31 with `sqlite3` 2.x and `sqlite3_flutter_libs` 0.5 (newer Drift needs analyzer and Dart versions Flutter 3.41.2 doesn't allow, D10). Host tests use Windows' `winsqlite3.dll` or Linux's `libsqlite3`.

### D17b. Undo/redo (B5 = D16b)
**Decision.** One step per committed edit; slider, drag and pinch are one step on release; typing in one field merges until a 1 s pause, another field or another page; history lives for one editor visit, at most 100 steps. Photos removed by an edit are deleted only when the editor closes. Undo jumps to the page it changed. Buttons in the editor's top bar; Ctrl+Z, Ctrl+Shift+Z and Ctrl+Y with a keyboard. Pure logic in `lib/domain/editing/history.dart`.

### D17c. Characters the print font lacks (D13f in the editor)
**Decision.** The allowed list is generated from the shipped Courier Prime TTFs by `tool/make_charset.py` into `lib/domain/core/charset.dart` (357 code points plus line breaks). The editor drops other characters as they're typed or pasted and says why; tabs become spaces.

### D17d. Saving PDFs
**Decision.** Android's system "Save to…" picker (Storage Access Framework, `ACTION_CREATE_DOCUMENT`) over the `zinemaker/files` channel in MainActivity.kt, so people choose Downloads, Drive or any folder and no storage permission is needed. "Save again" reopens it. Sharing (to a print app) is not in the demo and was left out.

### D17e. Photos
**Decision.** `image_picker` (Android's photo picker, no permission). The original file is stored untouched; Flutter's decoder applies EXIF orientation for the preview and sizes. HEIC goes through Android's decoder (D3d).

### D17f. Fold tutorial in the WebView (D4c)
**Decision.** The app ships the web app's tutorial (`web/tutorial.html`, M5) built into one self-contained `assets/tutorial/index.html` (957 KB) by `tool/tutorial_bundle/build.mjs`, loaded with `loadFlutterAsset`. The app calls `zmTutorial.start` when the page has loaded. Interface: `docs/fold-tutorial-bundle.md`. The tutorial is full-screen; Android's back button closes it. Only mini-zines have the 3D tutorial (as in the demo); booklets get the native picture steps. (The first M6 build used an interim bundle from the frozen demo, replaced on 2026-12-01.)

### D17g. UI font and look
**Decision.** Nunito, cut from the demo's variable font into static 400/600/700/800 TTFs by `tool/make_ui_fonts.py` (OFL-1.1), so the app matches the demo's type. Colours, radii and shadows follow the demo's `app.css`. Navigation is a stack (home at the root) so Android's back gesture works everywhere; the demo's URL routing is web-only.

### D17h. Free and Pro in M6
**Decision.** As in the demo: the menu's "Unlock Pro (demo)" switch, Pro chips with locks and the upgrade sheet ("Coming soon"). Sign-in, the 3-zine limit and export counting arrive with accounts (M8), payments in M9. *Superseded by D18 (friend Pro keys, 2026-11-30): the switch is gone and free exports are counted per device.*

---

## D18. Leaving demo mode: Free/Pro gate and friend Pro keys

2026-11-30 · Milan's answers in the thread "Separate Free and Pro with friend keys". Setup steps: `docs/friend-keys.md`.

### D18a. Pro comes only from a signed Pro pass
**Decision.** The demo's "Unlock Pro" switch is gone on both platforms. Pro is true only when the app holds a pass `zmp1.<payload>.<signature>` signed with Ed25519 by a key the app knows (`PRO_PASS_KEYS` / `proPassKeys`), whose `sub` is this device's id. Same shape as the account Pro pass planned in `pro-accounts-payments.md` §8.3, so accounts reuse it.

### D18b. One-time friend keys checked by Cloudflare
**Decision.** Keys are redeemed at `/api/v1/redeem`, a Cloudflare Pages Function with a D1 database, on the same origin as the website (no CORS, no CSP change). Only key hashes are stored. Each key unlocks **2 devices**; keys can be revoked; 10 attempts per hour per caller. Offline signed keys were rejected because they can't be one-time. Passes carry the key's public id so key-Pro can be **claimed by an account later**.

### D18c. What Free means until accounts
**Decision.** The Pro features in the tier map stay locked. Free users don't sign in. The free export allowance applies now: **20 print-ready PDFs per calendar month, counted per device** (the test sheet and Save again don't count), until accounts move it server-side (M8). The 3-zine limit waits for accounts.

### D18d. Where to enter a key
**Decision.** Neither app has a Settings screen, so "Enter a Pro key" is in the menu and on the Pro sheet ("I have a Pro key").

### D18e. Dependencies
Android: `cryptography` (Apache-2.0) for Ed25519 checks, and the INTERNET permission. Web: none (WebCrypto).

---

## D19. Changing a zine's format or page count

2026-12-01 · Milan said "go" on the plan; A (in place) and B (web too) were Claude Code's recommended defaults, open for his review in the PR.

**Context.** A zine's format and page count were fixed at creation (as in the demo), so a booklet could never become a mini-zine.

**Decision.**
- Core rule `changeFormat(zine, format, pageCount)` in the TypeScript core, ported to Dart, checked by shared fixtures (`model.json`). The cover stays the cover, the back cover stays the back cover, inner pages keep their order. Growing adds blank pages before the back cover; shrinking drops inner pages from the end. A mini-zine is always 8 pages. It returns `lostPages`: old page numbers with content that no longer fit (`pageHasContent`).
- In place, not as a copy (a copy would use up a free zine). From the library's More sheet (not undoable) and from the editor's format line (one undo step). Both name the pages that would be lost and ask before going ahead.
- Same rule and UI on web and Android. Page counts above 8 stay Pro (D18).

## D19. First-run tour and the free zine limit (Milan, 2026-12-05)
**Tour.** A 17-step spotlight (12 before 2026-12-13: page type, margins, added boxes, file type and tap to edit were added) over the real screens on Android (until D23) and web (`web/src/ui/tour.ts`); keep the two step lists the same. Tapping the spot and "Next" do the same. It starts by itself on a first install or first visit, and from "Replay the tour" in the menu. The library hides Field Notes until the Create step, which opens the ready-made sample instead of making a zine. The tour's export uses no free export, once; on a replay the last step ends without a PDF.
**Zine limit (replaces the 3 lifetime creations of D5-T3).** The 3 samples don't count; free users get 1 zine of their own, ever. New and Duplicate count; deleting never gives it back. Zines made before the limit stay usable. Counted per device (`zinesCreated` in meta), so clearing data resets it (accepted, as for exports).
**Samples.** Free users can edit them but not change their layout (format, page count, swap sides). Only missing samples can be added back, so there are never more than 3. Field Notes is now a mini-zine, so the tour can show the 3D fold tutorial.
**Not built here.** Intro slides (instructions to come), custom layouts.

## D20. Tap-to-edit editor panel (Milan, 2026-12-13, #122)
**Context.** The editor's settings had grown into one long scroll (46 controls on a plain page, 71 with a text box selected) that mixed zine, page and box settings.
**Decision.** Milan picked "tap to edit" over fixed tabs and collapsible sections. The panel shows one view: the page, its photo, its words, one added box, the page's background, or the whole zine. A tap on the page opens the view of what is there; Done, the back arrow, Esc and Android back return to the page view. Each view has one bottom row: tool groups inside a view, and the other views on the page view. Web and Android keep the same views and names.

## D21. The cutting mat redesign, web first (Milan, 2026-12-23, #227)
**Context.** Milan chose the cutting mat prototype as the final design, with "new look, keep strengths": the same tools, formats, carousel and engine. The eight colour themes stay, as mats. Android waits for his go.
**Decision.**
- Look: see "The cutting mat" in `DESIGN.md`. The web has its own colour group (`color.desk`), so Android's colours don't move.
- One source each: Motion for web animation (plus a small spring in `ui/spring.ts` where many values share one frame), Google Fonts through Fontsource, pub.dev for Flutter.
- The front page's 3D desk (`src/desk/`) loads on demand with three.js and draws its zine with the app's own page engine. Without a graphics chip it shows a still picture. Light mats show their night colour there, because the words on the scene are white.
- The front page opens on pictures of that desk (`public/lay`), so there is something to see at once (#233). `src/desk/opening.ts` places them with the scene's own camera (`camera.ts`), flies eight loose photos onto the sheet (`flight.ts`), then lets the 3D desk take over from the same view. For the other eight mats `pictures.ts` swaps the green in the browser. After a change to the desk's objects, light or first camera stops, run `node scripts/desk-pictures.mjs`.
- The desk's scans are CC0 (Poly Haven, ambientCG). The eight loose photos are CC0 or public domain: [cat](https://stocksnap.io/photo/sleeping-cat-CYUELCXZ74), [kite](https://www.rawpixel.com/image/5901198/photo-image-background-public-domain-kids), [slippers](https://commons.wikimedia.org/wiki/File:White_flip_flops_with_Brazilian_flag.jpg), [umbrella](https://stocksnap.io/photo/red-umbrella-45JIYYO371), [auto](https://www.rawpixel.com/image/3283878/free-photo-image-india-rickshaw-alloy-wheel), [tea](https://commons.wikimedia.org/wiki/File:Green_tea_on_glass.jpg), [crow](https://commons.wikimedia.org/wiki/File:Crow_bird_and_beach_11.jpg), [sunset](https://www.flickr.com/photos/89918055@N05/51345497776).
- Starters (`src/art/zines.ts`) are ordinary zines: their drawn pictures are stored like the visitor's photos and can be replaced.
- The hero button plays the scene by scrolling the page (`ui/autoscroll.ts`, #248). Any input stops it, and it waits if the 3D desk is still loading. Without the scene, or with reduced motion, it goes to "How it works".
- An accordion previews as a strip (`ui/strip3d.ts`), not as a book.
- One Add photo button, in the panel. The phone scrubber went because the page strip does the same.
- Delete is in the More menu.
**Not changed.** The page engine, imposition, PDFs, storage and the Android app. `app/assets/tutorial/index.html` is not rebuilt; its next rebuild picks up the new shared styles.

## D22. Editor tools in side panel tabs, floating toolbar as an option (Milan, 2026-12-23, #236)
**Context.** Milan compared our editor toolbar with the desk site's and chose the desk site's, with ours kept as a Menu option.
**Decision.**
- Web only. Default: no bar above the page; the panel has Page, Background and Whole zine tabs with every tool (replaces D20's one view at a time on the web). Android keeps D20.
- Menu > Editor tools > Floating toolbar brings back the bar and the D20 panel. The choice is stored per browser (`zm-toolbar`, `src/app/toolbar.ts`) and read when the editor opens.
- Both layouts share the same control builders in `ui/editor.ts` (`tabbed` picks the layout), so a control changes in both.

## D23. The cutting mat on Android (Milan, 2026-12-23, #229)
**Context.** Penpot page 16 (45 screens) and its clickable prototype are the approved Android design. Milan asked that controls which led nowhere in the prototype, such as Share, get real behaviour as they come up.
**Decision.**
- Looks: the website's nine mats with day and night, because Milan asked to keep the eight themes (D21). Page 16 draws three; dropping six later is a change to one list.
- First launch: Staple's chat makes a real zine, and four one-time tips replace the 17-step tour (D19) on Android. The web keeps its tour.
- Print or share: Print opens Android's print screen (PrintManager), Share its share sheet (a FileProvider over a cache folder), Save its "Save to" picker, and Pictures go to the gallery (MediaStore, Android 10 and newer; a zip through "Save to" before that). No new permissions.
- "From my photos" uses Android's photo picker directly. The prototype drew its own gallery, which would need access to all photos.
- Printed marks and photos of folded zines are kept beside the zines (`meta` keys `printed` and `shelfPhotos`), because they belong to the phone's shelf. The zine format does not change.
- Reordering pages keeps each page a photo or a text page wherever it lands (`domain/editing/page_order.dart`, Android only for now).
- The page strip went: the page buttons and the Pages grid do its work. "Change layout" and "Custom layout", which only said "Coming soon", went too; layouts come with #230.
**Left for later parts.** Layouts, photo looks, stickers and drawing (#230); flip video and hands-free folding (#231). Their controls are not shown until they work.

## D24. Preview pages bend and follow the finger on Android (Milan, 2026-12-23, #234)
**Context.** Milan's handoff (`page-flip/PAGE-FLIP.md` beside the Android prototype) asks for a page that turns under the finger and stays put when held.
**Decision.**
- One number says how many leaves are turned; drags, taps, keys and single slider steps all move it (`app/lib/ui/preview/widgets/page_flip.dart`). A finger resting on a turning page stops it.
- Page pictures are drawn with `toImageSync`, not `renderPageToImage` as the handoff suggested: the picture is there in the same frame, so no blank paper shows while turning or jumping. At most six are kept.
- The editor keeps its own page turn, because dragging there also moves photos.
- The website's Flip through does the same since 2026-12-26 (Milan, #290): `web/src/ui/pageflip.ts` draws it with WebGL 2, and `pagebend.ts` holds the curve and drag rules, a copy of the app's, so change both together. Without WebGL 2 the old book stays: it turns, but can't be dragged. An accordion keeps its strip.
- In the editor a swipe turns the page. One finger moves a photo or a box only after a tap on it, or while Crop is open (#237). Undo of the last five zines is kept until the app closes.

## D25. Dark panels at night in every look (#238)

- At night every look uses the Dark look's panel colours. A chosen fill is up to one fifth of the look's main colour mixed into the panel, less where grey text on it would drop below 4.5:1. Links are a light tint of the look.
- Zine pages, covers, print sheets and starter previews stay white. Day is unchanged.
- The website's front page darkens a light mat by day. That is its own mode now (`data-mode=deep`), so its sheets of paper stay light.

## D26. The fold guide on the mat, web and Android (#239)

- The same scene on both, as before. The lilac desk, mug and pencil are gone: the sheet lies on the look's own mat, and the steps are on paper below it.
- One button goes from step to step, and each step plays once. The timeline slider and the play-all button are gone; "Play again" repeats the current step, and the step bar jumps to any step.
- After the last step the button leaves the guide. The messages to the app are unchanged.

## D27. Cover titles on a label, and new samples (#240)

- A fourth title style, `label`: dark words on a white box near the bottom of a full-page cover, about one and a half times the size of the other styles. New zines, drafts, starters and samples start with it. A zine without a stored style keeps the outline, so nobody's cover changes.
- Older versions don't know the value: the website draws the title in solid white, the app in outline. The words stay on the page either way.
- The label cases have print goldens but are not compared with the frozen demo, which has no label.
- The samples are the same three names with new pages, one list per platform. A line of words under a photo is an added text box, because photo pages have no caption of their own.

## D28. What's new, for people who already use the app (Milan, 2026-12-25, #262)

- A sheet that opens by itself once after an update, on the website's front page or library and on Android's home, and any time from the Menu. A first visit or install counts as up to date and never sees it by itself.
- The lists are written by hand, one per platform, because the two get different things: `web/src/app/whatsnew.ts` and `app/lib/data/services/whats_new.dart`. Only changes people would notice go in. A new release with a new id at the top makes it open again.
- The newest id someone was shown is kept on the device (`meta` key `whatsNewSeen`). Someone who missed several releases sees all of them; someone from before this existed sees only the latest.
- One thing at a time: the statistics notice (web) and the first tip (Android) wait until it is closed. It does not open over the editor, preview or export.

## D29. Single covers, page styles and the title's colour (#212, #249 to #253, #282)

- The editor shows each cover on its own, at the same size as an inside page. The back-and-front sheet at both ends is gone. The print sheets are unchanged.
- An inner page has one style out of eight. Two stacked, side by side, big and small, and four always keep the margins; full page is the full-bleed style. Web first; Android gets them separately.
- A style with fewer places than the page has photos keeps the extra ones as `parked` items: not drawn, not printed, and back in place when a bigger style is picked. A version that doesn't know `parked` draws them where they were.
- A title written on a full-page cover photo (outline or solid) is black or white. The brightness of the photo behind the title decides, by whichever has the higher WCAG contrast. It is checked after each change to the cover photo, not while typing, so an older cover keeps its colour. The result is stored (`titleInk`) so print and both platforms agree; `titleInkFixed` marks a colour picked by hand. The label is always dark on white and needs no check.
- The new print goldens have no counterpart in the frozen demo. The page styles are `webOnly` until Android has them; the black titles are compared on both.
- A zine keeps the format it was made with (Milan, #282). This replaces the format part of "Changing a zine's format or page count" (D19) on the web: the editor shows the format, and the library menu no longer offers to change it. A stapled booklet can still get more or fewer pages from both places. Android still has "Change format".
