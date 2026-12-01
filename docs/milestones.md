# ZineMaker: milestones

Status: **APPROVED by Milan** (2026-11-27). Current: **M5**, ready for review (decision D16). M0–M2 done 2026-11-27; M3 and M4 merged 2026-11-30. Built one at a time; at the end of each: run the tests, report what changed, how to try it, what's next, then wait for a go-ahead.

Order follows Milan's suggestion: core logic and print output first, test-first, because they must be exactly right. Then the two apps reach demo parity, then the new free features (they change the data model, so they land before sync and backups exist), then accounts, money, ads and launch.

"You" = steps only Milan can do (accounts, keys, devices). Nothing is signed up for without his go-ahead.

---

### M0. Repository and tooling ✅ done 2026-11-27 (CI green on GitHub)
- `git init` at `ZineMaker/`, `.gitignore` (secrets, keystores, build output, `node_modules`), skeletons for `web/` (Vite + TS), `app/` (Flutter, Riverpod, clean-architecture folders), `shared/fixtures/`, `firebase/`.
- GitHub Actions: web typecheck + Vitest + build; Flutter analyze + test.
- **You:** create the private GitHub repo (or approve me doing it), install the Flutter SDK + Android Studio if not present.
- **Done when:** CI is green on an empty test in each suite; no secret files tracked.

### M1. TypeScript core + shared fixtures (test-first) ✅ done 2026-11-27 (v0.1.0, decisions D11–D12)
- Port the demo's tests to Vitest first, then port `config`, `imposition`, `layout`, `textfit`, `model`, `foldmotion` to TypeScript until they pass.
- Tier map updates: `layout.swap` free; `zines.unlimited`, `exports.unlimited` added; `FREE_ZINE_LIMIT = 3`, `FREE_EXPORTS_PER_MONTH = 20`.
- Fixture generator writes `shared/fixtures/*.json`; CI fails if committed fixtures are stale.
- **Done when:** every demo test passes in Vitest (imposition 4–40 pages, photo maths, text fit, model, backgrounds, fold kinematics); fixtures regenerate byte-identically.

### M2. Dart core ✅ done 2026-11-27 (v0.2.0, decision D13)
- Port the same modules (except `foldmotion`, D4c) to pure Dart in `app/`'s domain layer, test-first against the fixtures.
- **Done when:** all fixture tests pass in `flutter test`; no Flutter imports in the domain layer.

### M3. Print output on the web ✅ done 2026-11-30 (v0.3.0, decision D14)
- Port `render.js`, `images.js`, `pdf.js` to TypeScript; fonts self-hosted; fold test sheet gains the 5 cm check line.
- Playwright: export sample zines (mini, booklets 8–20, A4 and Letter), rasterise the PDFs, compare against goldens made from the demo.
- **Done when:** web PDFs match the demo's per D3c for every sample; test sheet shows a 5.00 cm line.

### M4. Print output on Flutter ✅ done 2026-11-30 (decision D15)
- Renderer on `dart:ui` Canvas, PDF with `pdf`; JPEG encoder benchmark → **you pick** the encoder.
- Golden images compared with M3's goldens.
- **Done when:** Flutter PDFs match the web's per D3c for the same samples; export of a 20-page A3 booklet completes on a mid-range Android phone (you test on a real device).

### M5. Web app at demo parity · ready for review (v0.5.0, decision D16)
- Port the demo's screens to TypeScript: home carousel, new zine, editor, 3D preview, export, fold tutorial (three.js upgraded), booklet steps. URL routing, IndexedDB + persistent storage, autosave.
- Undo/redo (B5 answered by default in D16b).
- **Done when:** Playwright flows pass at phone and desktop sizes (create, add photo, edit text, preview, export); screens match `zinemaker-handoff/screens/`.

### M6. Android app at demo parity · ready for review (decision D17)
- Same screens in Flutter; Drift storage; `Transform` carousel and page turn; fold tutorial bundle in a WebView; booklet SVG steps; undo/redo.
- **Done when:** integration tests pass on an emulator; the same zine exported on web and Android gives matching PDFs; you try it on your phone.

### M7. New free features (both platforms)
- Photo layouts (single, full bleed, two stacked, side by side, big + small) with edge tagging from the imposition; caption on photo; black-and-white; text alignment and size nudge; manual double-sided printing + its test sheet; "Made with ZineMaker" credit line; `.zine` backup file export/import.
- **Needs answers first:** B1–B4, B12, B14.
- **Done when:** fixtures cover every new layout and edge case; PDFs for each layout match across platforms; a `.zine` file made on web imports on Android and vice versa.

### M8. Accounts, Drive backup and quotas
- Firebase Auth (Google) on both; `drive.file` access; Drive folder backup + auto-restore with keep-both conflicts; Firestore counters + security rules with emulator tests; 3-zine and 20-export limits with lock states; offline settling; account deletion.
- **You:** create the Firebase project and OAuth consent screen (or approve me guiding you), add test users.
- **Done when:** rules tests prove counters can't go down; a zine made on web appears on Android after sign-in; a conflict keeps both copies; quotas lock and unlock as specified.

### M9. Pro and payments
- RevenueCat on both; Play Billing product; web checkout via Paddle (or Stripe); Pro prompt and upgrade sheet; entitlement cached offline; Pro unlocks everything including locked zines.
- **You:** RevenueCat, Google Play developer ($25) and Paddle accounts; set the price (still open).
- **Done when:** test purchases (sandbox) on both platforms unlock Pro on the other platform after sign-in; restoring works on a fresh install.

### M10. Ads, consent, analytics, crash reports
- AdMob + UMP, AdSense + Privacy & messaging; bottom strip rules; interstitial (Android) and "PDF ready" page (web); Sentry; PostHog.
- **You:** AdMob, AdSense, Sentry, PostHog accounts.
- **Done when:** test ads show where specified and never for Pro; consent flow appears for an EU test user; a forced crash reaches Sentry with no zine content; PostHog shows anonymous events only.

### M11. Website pages and release
- Info pages (privacy, terms, how-to-print FAQ, demo video, licences); Cloudflare Pages deploy; Play internal testing release; launch checklist items in `free-vs-pro.md`.
- **You:** print tests on real printers, name check and domain, demo video recording.
- **Done when:** site live on `*.pages.dev`; app installable from Play internal testing; every launch-checklist item ticked or consciously deferred.
