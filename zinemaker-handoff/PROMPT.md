# ZineMaker: prompt for Claude Code

Open Claude Code in this folder and paste everything below the line.

---

You're helping me, Milan, turn ZineMaker into a real product. ZineMaker (working title) lets people upload photos, lay them out with short text, preview the zine in 3D and export a print-ready PDF that they print, fold and (for booklets) staple. An earlier session built a working web demo. This folder holds the demo and every product decision made since.

## What's in this folder, and which source wins

Read all of it before proposing anything. When two sources disagree, the one higher in this list wins:

1. `docs/free-vs-pro.md`: the latest product decisions. It covers the free vs Pro split, Google sign-in, Drive backup, ads, payments, specs for the next features, the launch checklist and open questions. Its decisions log is newest first.
2. `HANDOFF.md`: the demo's spec, code map, data model and the demo-only parts to replace. It was written before the accounts, ads and payments decisions; the note at its top lists what's out of date.
3. `app/`: the demo source (vanilla ES modules, no build step). It is the reference implementation, so match its behaviour, above all imposition, page rendering and PDF output. Run it with `cd app` then `python -m http.server 8000`.
4. `tests/`: unit tests for imposition, layout, text fit, backgrounds and the fold animation (`cd tests`, `npm install`, `npm test`). Port them to the stack we choose; they're the acceptance tests for the core logic.
5. `screens/`: screenshots of the demo. This is the visual target.
6. `references/`:
   - `dlz-printed-zine-a4.pdf`: a zine I made with Dirty Little Zine and printed. The free layout measurements in the doc come from it.
   - `zinemaker-test-a4.pdf`: the demo's fold test sheet.
   - `visual-style-inspiration.png`: the mood I started from. It's inspiration only, so don't copy its branding or artwork.

The claude.ai links in these files need my login and you can't open them. Everything they point to is in this folder.

## What we're building

- **Website:** a full zine maker, like the demo. It also has the info pages (privacy, terms, how-to-print FAQ, demo video, licence notices) and Pro checkout.
- **Mobile:** an Android app first; iPhone later.
- **Accounts:** everyone signs in with Google. Zines back up to the user's own Google Drive, and the app only asks for access to files it creates. Photos never reach our servers.
- **Pro:** a one-time purchase tied to the Google account, tracked by RevenueCat. The Android app sells it through Google Play Billing; the website sells it through RevenueCat Web Billing (Stripe).
- **Ads for free users:** a strip at the bottom of every screen, plus one full-page ad after each export, skippable after 5 seconds. Ads are personalised only with consent.

The exact free and Pro rules are in the doc. Follow them as written; if one seems wrong or unclear, ask me rather than reinterpreting it.

## How I want to work

- Ask me at every meaningful decision; don't choose for me. For each decision, give me 2–3 options with their trade-offs, your recommendation and why, then wait for my answer.
- Don't assume anything about core functionality or architecture. If something is vague or the sources conflict, ask.
- Explain the architectural "why" and don't skip reasoning steps. I'm learning as I build.
- Write every decision I approve to `docs/decisions.md`: context, options, the decision and its consequences.
- Don't create accounts, sign up for services or add paid dependencies without asking me first.
- Never commit secrets (API keys, keystores, service-account files).

## Step 1: understand (no code yet)

1. Read everything listed above, run the demo and run the tests.
2. Give me a short summary of the product as you understand it.
3. List the contradictions, gaps and open questions you found. The doc's "Open" and "Revisit later" items count.

## Step 2: decide the architecture with me

Take these one at a time. Give options and trade-offs for each, and wait for my choice before moving to the next:

1. **Mobile stack.** I've planned on Flutter; I work in Flutter/Dart with Riverpod and clean architecture. Confirm or challenge that.
2. **Web stack, and how much web and Android share.** Flutter web is one option; a separate web app that shares the core logic another way is another. The demo's pure modules (`config`, `imposition`, `layout`, `textfit`, `model`, `foldmotion`) were written to port line for line to Dart.
3. **Rendering and PDF on each platform.** Pages are drawn at 300 DPI, and every platform's PDF must match the demo's layout exactly.
4. **3D preview and folding tutorial** on each platform.
5. **Local storage, Google sign-in and Drive backup.**
6. **Payments with RevenueCat, and whether we need our own backend.** I also know Python/FastAPI and PostgreSQL, if a backend turns out to be needed.
7. **Ad network and consent tool.** These are still open in the doc.
8. **Analytics and crash reports.**
9. **Hosting, domain, CI and how we test.**

When all of these are settled, write `docs/architecture.md` describing the result.

## Step 3: plan the milestones

Propose milestones, each with acceptance criteria, and wait for my approval. I suggest starting with the core logic and the print output, test first, because those must be exactly right. Tell me if you'd order things differently.

## Step 4: build

Build one milestone at a time. At the end of each, run the tests, tell me what changed, how to try it and what comes next, then wait for my go-ahead.

## Must not break

- **Mini-zine imposition:** one sheet, 2 rows × 4 columns. The top row is rotated 180° and holds pages 5, 4, 3, 2 from left to right; the bottom row holds 6, 7, 8, 1. A dashed cut line runs across the middle two columns.
- **Booklet imposition:** sheet i front is [N−2i | 1+2i] and the back is [2+2i | N−1−2i]. Print double-sided, flip on the short edge. See HANDOFF.md section 1, "Export".
- **One renderer:** the same renderer draws every page for the editor, thumbnails, 3D and print. Print is 300 DPI.
- **Margins:** the safe margin is 7% of page width, clamped to 4–10 mm. The full-bleed rules are in the doc.
- **One tier map:** a single config map decides free vs Pro (`TIERS` in `app/js/config.js` today).
- **Privacy:** photos and zine content never go to our servers or to the ad network.
