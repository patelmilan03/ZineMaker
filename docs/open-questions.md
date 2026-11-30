# ZineMaker: Step 1 findings — contradictions, gaps, open questions

2026-11-27 · written by Claude Code after reading every source, running the demo and running the tests.

Status key: **ASK** = needs Milan's answer · **ARCH** = settled during the Step 2 architecture decisions · **FYI** = noted, no answer needed now.

Answers go into `docs/decisions.md` once approved; this file only tracks what's still open.

**Resolved so far:** A4 → D2/D2c · B6 → D5-T4 · B7 → D5-P2 · B8 → D5-P1 · B9 → D5-T3 (replaced by the lifetime 5-zine rule) · B10 → D5-P3 · B11 → D5-P4 · B13 → D3c · C10 → D5-T2 · C11 → D5-T2/D6a (browser tokens; no own backend) · C12 → D3d · C1 → D7b · C2 → D7a (risk accepted) · C3 → D7c · C4 → D7d · C5 → D7c · C6 → D6a (risk accepted) · C7 → D6b (India → Paddle) · D4 → D7a · B15 → D6c · F1 → D13f.

**New open items from Step 2:** confirm the export quota's month boundary is UTC (D6e) · verify RevenueCat Web Billing / Paddle sells one-time products (D6a) · pick the JPEG encoder for Flutter after the benchmark (D3a) · minimum Android version (D3d) · replace the placeholder app ID `dev.placeholder.zinemaker` before the first Play upload (D10) · whether to upgrade Flutter from 3.41.2 (D10).

---

## A. Contradictions between sources

| # | Where | Conflict | Resolution |
|---|---|---|---|
| A1 | `config.js` vs doc | `layout.swap` is `'pro'` in `TIERS`; doc log says free | Doc wins → free. FYI |
| A2 | HANDOFF §1 Privacy, home + export screens | "Nothing is uploaded" / "no backend, no login" | Doc wins → new line ("We never see your photos…"). FYI |
| A3 | Doc "Unlimited saved zines" rationale | Reason given ("no account") is outdated; decision (unlimited, free) stands | FYI |
| A4 | PROMPT "One renderer… for the editor, thumbnails, 3D and print" vs a Flutter app + a separate web app | Two codebases means two renderers unless web is also Flutter | ARCH (decision 2) |
| A5 | PROMPT "match the demo's behaviour" vs doc's new layout specs | Demo model has one `photo` per page and a zine-wide `layout`; the free layouts need several slots per page, per-page layout, per-slot caption | Model must change. ASK (B1) |

## B. Gaps in the specs (core functionality)

| # | Gap | Why it matters | Status |
|---|---|---|---|
| B1 | **Data model for the new photo layouts.** Is layout chosen per page or per zine? Does swap stay zine-wide? What happens to a photo when you switch from "Two, stacked" back to "Single" (second photo dropped, kept hidden)? | Changes the stored format and the backup file format | ASK |
| B2 | **"Two, side by side" margins.** Doc gives only the ~4 mm gap; top/bottom/side margins missing. "Big + small" gives no gap/margins at all | Needed to write exact `pageBoxes` | ASK |
| B3 | **Full bleed vs the safe-margin rule.** Doc: bleed into folds and the cut, ~4 mm on sheet edges. Demo margin is 7% clamped 4–10 mm. Is the sheet-edge margin on full-bleed pages exactly 4 mm, or the normal safe margin? | Imposition must tag each page edge as fold / cut / sheet edge | ASK |
| B4 | **Size nudge on full-page text.** Full text auto-fits between min and max. Does "step up/down" shift the max, shift both, or only apply to captions? | Affects `textfit` behaviour and its tests | ASK |
| B5 | **Undo/redo granularity.** Per keystroke, per word, per slider drag-end? Survives leaving the editor? | Affects state architecture | ASK |
| B6 | **Backup file format.** "One file holding pages and original photos." Zip of JSON + originals? Versioned? | Same format is used for Drive backup | ARCH (decision 5) |
| B7 | **Drive backup size.** "Automatic shortly after each edit", one file per zine with original photos. A zine with 7 phone photos is ~30–60 MB; re-uploading the whole file after each edit is heavy on mobile data. Is one file per zine a hard rule, or can a backup be a folder (JSON + photo files uploaded once)? | Data use, battery, Drive API quota | ASK |
| B8 | **Backup vs sync.** When I sign in on a second device, do my zines appear automatically (restore = sync), or do I restore by hand? If the same zine is edited on web and phone, which wins? | Biggest architectural question in accounts/storage | ASK |
| B9 | **Free 5-zine Drive limit.** Doc suggests "5 most recently edited". When a 6th becomes most recent, is the oldest backup deleted from Drive, or left stale? | Users may lose a backup they think they have | ASK |
| B10 | **Sign-in before anything?** Doc: sign in "before making a zine". Do the three sample zines and the 3D preview show before sign-in (try first, sign in to create)? | First-run funnel; competitors need no sign-up | ASK |
| B11 | **Offline.** Can a signed-in user edit and export with no connection (backup queued)? | Storage + auth design | ASK |
| B12 | **Manual double-sided printing.** Printers differ (face-up/face-down output, which way the stack goes back in). Do we reverse the back-side order, and is the instruction one fixed picture or chosen by the user after the test sheet? | Booklets fail silently if wrong | ASK |
| B13 | **"Exactly match the demo's layout".** Pixel-identical across browser canvas and another renderer is impossible (anti-aliasing, JPEG encoders). Proposed definition: identical geometry in mm (±0.05 mm), identical line breaks and font sizes, same page order/rotation on sheets, verified by golden tests | Defines the acceptance test for print | ASK |
| B14 | **Credit line placement.** 6 pt bottom centre of back cover; the back-cover text box sits at 62–100% height. Must they not overlap, and does the credit sit inside the safe margin? | Small layout rule | ASK (low priority) |
| B15 | **Account deletion.** Google Play requires an in-app and web way to delete an account. What does deleting delete: local zines, Drive folder, RevenueCat record (Pro lost)? | Play policy, privacy page | ASK |

## C. Ads, payments and platform-policy risks

| # | Risk | Status |
|---|---|---|
| C1 | **"Skippable after 5 seconds" isn't ours to control** with standard networks. AdMob interstitials decide their own close button (static ones close at once, video ones usually after ~5 s). On the web, AdSense has no on-demand full-page ad (its "vignette" ads only show between page navigations). Options: accept the network's behaviour, or show our own 5 s frame around a normal ad unit | ARCH (decision 7), then ASK |
| C2 | **AdSense approval for an app-like site.** AdSense often rejects sites with little text content; the info pages help. Fallback networks exist | ARCH (decision 7) |
| C3 | **Banner directly below the editor's page strip.** AdMob policy forbids ads placed where accidental taps are likely (next to interactive controls) | ARCH (decision 7) |
| C4 | **Does the fold test sheet trigger the full-page ad?** "After each export" — test sheet included? | ASK |
| C5 | **"Ads on every screen"** — including sign-in, 3D preview, fold tutorial, the info pages on the website? | ASK |
| C6 | **Pro identity trust.** RevenueCat's user id is set by the client. Without a server that verifies the Google sign-in, someone could claim another user's id and inherit their Pro. Low stakes, but it's the main argument for a small backend | ARCH (decision 6) |
| C7 | **Stripe in India is invite-only.** If you're registering as an Indian business, web checkout may not be available at launch; RevenueCat also supports Paddle | ASK (where is the business registered?) |
| C8 | **Pro bought on web unlocking in the Play app** — doc already flags; Play Payments policy check needed before launch | FYI (launch checklist) |
| C9 | **iPhone later:** Apple guideline 4.8 requires an equivalent privacy-focused login (e.g. Sign in with Apple) when an app uses third-party login — and Drive backup is Google-only | FYI (iPhone phase) |
| C10 | **Drive scope `drive.file`** (only files the app creates) should avoid Google's restricted-scope security audit. Web and Android clients must sit in the same Google Cloud project to see each other's files | ARCH (decision 5) |
| C11 | **Web Drive backup needs tokens.** A browser-only app gets short-lived Google access tokens (≈1 h) and no refresh token; silent re-auth usually works but can fail. A backend could hold refresh tokens without ever touching photos | ARCH (decisions 5–6) |
| C12 | **HEIC on Android/web.** Android 9+ decodes HEIC natively; browsers other than Safari don't, so web needs a WASM decoder (libheif is LGPL; size ~1–2 MB) | ARCH (decision 3) |

## D. Still open in `free-vs-pro.md` (carried over)

| # | Item | Status |
|---|---|---|
| D1 | Price; India vs other countries; web vs app same price | ASK (not blocking until the payments milestone) |
| D2 | Sticker and stamp packs: keep, change or drop | ASK (not blocking) |
| D3 | Pages as images: tier or drop | ASK (not blocking) |
| D4 | Ad network and consent tool | ARCH (decision 7) |
| D5 | Which 5 zines a free user gets backed up | ASK (= B9) |
| D6 | Pro design-first items: first layout pack size, text-page layouts, per-photo vs per-zine looks, 16-page mini sheet layout | Not blocking; Pro design phase |
| D7 | Final name, domain, trademark | Launch checklist |

## E. Project setup facts

- The folder is **not a git repository**. Version control choice is part of decision 9.
- Tests pass today (Node 22.19): imposition, photo maths, text fit (600 chars fit a mini page: A4 at 9.5 pt, Letter at 9 pt), model, backgrounds, fold kinematics (27.6 s timeline).
- Demo runs with `python -m http.server` (Python 3.13.1): sample zines, carousel and 3D preview load with no console errors.

## F. Open items from M1

| # | Item | Needed before | Status |
|---|---|---|---|
| F1 | **Characters Courier Prime doesn't have.** Line breaks use a fixed Courier Prime width per code point (D11e). Emoji, CJK and other glyphs missing from the font are drawn with a fallback font of a different width, so a line can draw wider than the space reserved for it, and web and Android may pick different fallbacks. Options to weigh in M3: block or replace such characters in the editor, measure them with a second fixed width (e.g. 1 em for wide glyphs), or ship a fallback font with known widths. Also: whether a combining accent or a flag (two code points, one glyph) should count as one character | M3 (print output on the web) | **Resolved → D13f** (2026-11-27): only Courier Prime's own characters; the editor refuses or replaces others |
| F2 | **Reference images for M4.** M3 builds the demo's PDFs fresh in Chromium on every run (D14f), so no golden images are stored. M4 compares Flutter output with web output: either take the web rasters from a CI artifact in the same workflow, or commit a small set of PNGs (e.g. one sheet per format at 150 DPI, a few MB). Also: Flutter's pixel tolerance will need to be looser than 0.1% (different rasteriser) | M4 (print output on Flutter) | ASK |
