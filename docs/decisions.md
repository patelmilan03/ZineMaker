# ZineMaker: architecture decisions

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
**Consequences.** `dart:ui` can encode PNG but not JPEG. In the print milestone Claude Code benchmarks a native Android JPEG encoder against a pure-Dart one and brings the numbers to Milan before choosing. Dashed cut lines through `pdf`'s graphics API are to be confirmed in that milestone. The same author's `printing` package can later open Android's print dialog (not decided).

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

---

## D8. Analytics and crash reports

2026-11-27 · approved by Milan

**Context.** Logged earlier: cookieless website visit counts, anonymous in-app events, crash reports. Tools were open. Nothing sent may contain zine text, photos or file names.

### D8a. Crash and error reports: Sentry on web and Android
**Options.** Sentry on both · Crashlytics (Android) + Sentry (web) · Crashlytics only.
**Decision.** Sentry's official Flutter and browser SDKs, one project per platform, free plan to start. A `beforeSend` filter strips personal data, zine text and file paths.

### D8b. Visits and in-app events: PostHog in anonymous, cookieless mode
**Options.** PostHog anonymous · Firebase / Google Analytics · Plausible (visits only).
**Decision.** PostHog (EU hosting) on the website (cookieless, in-memory persistence) and in the app, configured never to identify a person: no user id, no person profiles. A short, fixed list of events (e.g. zine created, PDF exported, Pro prompt shown, Pro bought) defined in one place in each codebase.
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
