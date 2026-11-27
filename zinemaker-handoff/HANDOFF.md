# ZineMaker: handoff from the design demo

> **Out of date in places (updated 2026-11-27).** Product decisions moved on after this file was written, and `docs/free-vs-pro.md` wins wherever the two differ. Changed since:
> - Google sign-in is required for everyone, and zines back up to the user's own Google Drive. "No backend, no login, photos never uploaded" no longer holds; photos still never reach ZineMaker's servers.
> - Pro is a one-time purchase tied to the Google account through RevenueCat: Google Play Billing in the Android app, RevenueCat Web Billing (Stripe) on the website. There's no licence key.
> - Free users see ads; Pro removes them.
> - Swap photo and text sides is now free, and undo/redo is in the first build.
> - Section 5 ("Open decisions") is mostly settled in the doc.
>
> Everything else here (export and imposition, rendering, the code map, the data model and the demo-only parts) still describes the demo accurately.

ZineMaker (working title) is a mobile-first zine maker. You upload photos, place them in a fixed layout, add short text, preview the zine in 3D, and export a print-ready PDF to print, fold and (for booklets) staple. Everything runs on the user's device: no backend, no login, photos never uploaded.

This folder is the working web demo built in Claude, plus the decisions behind it. It is a reference implementation and a spec, not a stack choice: the real app's infrastructure is still to be decided.

- Live demo: https://claude.ai/artifact/XtjQQmCga1v7kyukKQd15a (needs Milan's claude.ai login; `app/` is the same code)
- `app/`: the demo source (vanilla ES modules, no build step)
- `tests/`: unit tests for imposition, layout, text fit, backgrounds and the fold animation
- `screens/`: screenshots of the main screens and an exported PDF
- `docs/free-vs-pro.md`: the latest product decisions (wins over this file)
- `references/`: a printed Dirty Little Zine PDF, the demo's test sheet and the original style inspiration
- `PROMPT.md`: the prompt to start Claude Code with

Run it: `cd app && python3 -m http.server 8000`, open http://localhost:8000.
Tests: `cd tests && npm install && npm test` (core tests need nothing; the fold test needs `three`).

---

## 1. Product decisions so far

### Formats and paper
| | Free | Pro |
|---|---|---|
| Mini-zine (1 sheet, 8 pages, one cut, no staples) | yes | |
| Stapled booklet, 8 pages | yes | |
| Booklet 12 / 16 / 20 pages | | yes |
| A4, US Letter | yes | |
| A3, A5 | | yes |
| Fixed layout: photo left, text right | yes | |
| Change layout, swap sides, custom layout | | yes (only swap is built) |
| Fill / Fit photos, PDF export | yes | |
| Square-grid background (5 mm, light grey) | yes | |
| Dot-grid background | | yes |
| Grid spacing, ink colour, strength | | yes |
| Grid or plain border around Fit photos | yes | |

All tier rules live in one map, `TIERS` in `app/js/config.js` (feature key to 'free' | 'pro'). The demo has an "Unlock Pro (demo)" switch in the menu for testing. Upgrade only shows "Coming soon".

### Page structure
- Page 1 = cover: one photo + a title. Last page = back cover: blank or one short line.
- Inner spreads: left page photo, right page text. Text page modes: Caption (≤140 chars, bottom of page), Full page (≤600 chars, auto-shrinks to a readable minimum, typing blocked when full), Blank.
- Limits are constants in `TEXT_LIMITS`: caption 140, full 600, title 48, back cover 80, library name 60.
- Print font: Courier Prime (regular + bold). UI font: Nunito. Both OFL.

### Photos
- Fill (cover the slot, pan inside it) or Fit (whole photo with a paper border). Zoom 1–5×, 90° turns and a ±45° straighten slider, in both modes.
- Low-resolution badge from the effective print DPI at the slot size: amber under 300, red under 150 (`PRINT.goodDpi`, `PRINT.lowDpi`).
- Originals stay untouched; editing uses a 1600 px preview; export decodes the original at the size the slot needs.

### Backgrounds
- Each zine has a default pattern (Plain / Squares / Dots); each page can override the pattern. Spacing, ink and strength are zine-wide.
- The grid is centred on each page, edge to edge. Line 0.12 mm, dot 0.5 mm. Free prints 5 mm grey at 55% strength.

### Export (the part that must be exactly right)
- Every page is rendered once at 300 DPI by the same renderer the editor uses, then placed on landscape sheets. Photo pages are embedded as JPEG (0.92), text-only pages as PNG.
- Mini-zine: one sheet, 2 rows × 4 columns. Top row, rotated 180°, left to right: 5, 4, 3, 2. Bottom row: 6, 7, 8, 1. Dashed cut line across the middle two columns on the horizontal centre.
- Booklet, N pages (multiple of 4), N/4 sheets. Sheet i: front = [N−2i | 1+2i], back = [2+2i | N−1−2i]. Output order: s0 front, s0 back, s1 front, … Print double-sided, flip on short edge.
- "Print test sheet": the same imposition with big page numbers, "top" arrows and labels, to check folding on scrap paper.
- Safe margin on every page: 7% of page width, clamped to 4–10 mm (home printers can't print to the edge).

### Screens
1. Home: 3D carousel of saved zines (native horizontal scroller driving 3D transforms), title + format + page count above, More / Export / Delete / New below. Three generated sample zines on first run. Empty state.
2. New zine: format cards with fold diagrams, page count, paper, background, title. "More formats coming soon" cards (accordion, poster zine, single folio).
3. Editor: spread on a stage, contextual panel, page strip (bottom on phone, left on desktop). Autosave.
4. 3D preview: the folded zine with a page-turn animation, How to fold, Export.
5. Export: paper choice, "What prints" sheet previews, printer settings, Export PDF, Print test sheet, progress overlay.
6. Pro upgrade sheet.
- How to fold: mini-zines get a low-poly 3D walkthrough (seven captioned steps, timeline scrubbing, drag to orbit, your pages or page numbers); booklets get illustrated steps.

### Visual style
Soft lavender-to-slate background, zines as physical objects (spine, page edges, shadow), floating round white icon buttons, rounded type. The user's photos carry the colour; the UI stays quiet.

### Privacy
Photos and zines stay in the browser (IndexedDB, in-memory fallback). PDFs are made on the device. The UI says so on the home and export screens.

---

## 2. Code map

Pure, portable modules (no DOM; written to port line-for-line to Dart):
- `js/config.js`: app name, tiers, formats, papers, text limits, type sizes, print and photo settings, background settings.
- `js/imposition.js`: sheet and page sizes, `impose(format, pageCount, paper)` returns sheet positions in mm, reading spreads, leaves, printer instructions.
- `js/layout.js`: page boxes per role, font sizes from page width, photo maths (cover/contain scale with rotation, pan clamping, effective DPI).
- `js/textfit.js`: word wrap and largest-size-that-fits search; takes a `measureEm` function.
- `js/model.js`: the zine data model, page roles, swap layout, duplicate, background resolution.
- `js/foldmotion.js`: mini-zine folding choreography; a 4×4 matrix per page for any time (takes THREE for its Matrix4; port with vector_math).

Platform code:
- `js/render.js`: draws a page to a 2D canvas (screen, thumbnail, print and test-sheet modes).
- `js/pdf.js`: PDF build with pdf-lib, plus saving (see the note in section 3).
- `js/storage.js`: IndexedDB with in-memory fallback. `js/images.js`: import, previews, print-resolution decode.
- `js/samples.js`: procedural sample art and the three sample zines.
- `js/ui/*`: screens and sheets. `js/app.js`: state, navigation, shared sheets.

Data model (stored as plain JSON):
```
Zine  { id, name, nameLinked, format: 'mini'|'booklet', pageCount, paper: 'a4'|'letter'|'a3'|'a5',
        layout: 'photo-left'|'text-left', background: { pattern, spacingMm, color, opacity, photoMat },
        pages: Page[], createdAt, updatedAt, sample? }
Page  { photo: Photo|null, title, textMode: 'caption'|'full'|'blank', caption, body,
        backMode: 'blank'|'text', backText, background: 'inherit'|'none'|'squares'|'dots' }
Photo { imageId, mode: 'fill'|'fit', zoom, quarter, fine, panX, panY }   // pan as a fraction of the visible box
Image { id, zineId, blob (original), preview (JPEG), w, h, pw, ph }      // separate store
```

---

## 3. Demo-only parts to replace

- Saving the PDF goes through Claude's `downloads` capability (`window.claude.use('downloads')`) because the artifact frame blocks normal downloads. A normal site just uses a download link (the fallback is already in `saveFile`).
- Fonts are inlined as base64 in `css/fonts.css` to satisfy the artifact's content policy. Self-host the woff2 files instead (`@fontsource/courier-prime`, `@fontsource-variable/nunito`).
- pdf-lib 1.17.1 and three.js r160 are vendored in `vendor/`, with CDN fallbacks.
- No hash routing (the artifact frame restricts it); a real site will want URLs per screen.

## 4. Verified vs not yet verified

Verified: imposition for mini-zines and booklets of 4–40 pages, photo maths, text fit, background inheritance and fold kinematics (unit tests); main flows in a headless browser at phone and desktop sizes; exported PDFs rendered and checked page by page.

Not yet verified: a real print on a real printer, the save prompt inside Claude, touch gestures and 3D speed on real phones, HEIC photos from iPhones on non-Safari browsers.

## 5. Open decisions

- How Pro is bought and remembered with no accounts (licence key, store purchase, or accounts after all), and pricing.
- Keeping zines safe: IndexedDB can be cleared by the browser (Safari can clear a site's script-written storage after 7 days of browsing without a visit, unless it's installed to the home screen). Options: project export/import file, `navigator.storage.persist()`, PWA install.
- Analytics and crash reporting, and how they fit the "nothing leaves your device" promise.
- Final name, domain and trademark check before branding.
- Design for the Pro layouts ("Change layout", "Custom layout" are placeholders).
- Page creep for 16–20 page booklets (inner pages stick out after folding on thicker paper).
- Undo/redo in the editor.
