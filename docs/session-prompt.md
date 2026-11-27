# ZineMaker: prompt for the next Claude Code session

Paste everything below the line into a new Claude Code session opened at the repo root (the `ZineMaker/` folder).

---

You're continuing ZineMaker with me, Milan. ZineMaker (working title) lets people upload photos, lay them out with short text, preview the zine in 3D and export a print-ready PDF to print, fold and staple. An earlier session settled the whole architecture with me, wrote it down, and finished milestone M0 locally. Everything you need is in this repo.

## Read first, in this order

1. `docs/decisions.md`: every approved decision (D1–D10) with options, reasoning and consequences. It wins over everything else.
2. `docs/architecture.md`: the resulting system.
3. `docs/milestones.md`: the approved plan, M0–M11, with acceptance criteria.
4. `docs/free-vs-pro.md`: product rules. Its decisions log is newest first.
5. `docs/open-questions.md`: what's resolved, what's still open and which milestone needs it.
6. `zinemaker-handoff/`: the frozen reference. `PROMPT.md` has my original working rules, `HANDOFF.md` describes the demo, `app/` is the demo source, `tests/` holds the demo tests and `screens/` is the visual target. Don't edit anything in this folder.

## How I want to work (these rules always apply)

- **Ask before every architectural decision.** Core architectural decisions go through me even when no requirement forces them. Give me 2–3 options with trade-offs and a recommendation with the reason, then wait for my answer. Also ask whenever something is vague or the sources conflict; don't reinterpret product rules.
- **Record every approved decision** in `docs/decisions.md`: context, options, the decision and its consequences. Product rule changes also go in `free-vs-pro.md`'s decisions log, and replaced rows get marked as replaced.
- **Explain the architectural why.** I'm learning as I build.
- **No new accounts or paid dependencies without asking.** Don't create accounts, sign up for services, add paid dependencies, create the GitHub repo or push without asking me first.
- **Never commit secrets:** keystores, API keys, `google-services.json`, service accounts. `.gitignore` already covers them.
- **Work one milestone at a time.** At the end of each: run the tests, tell me what changed, how to try it and what comes next, then wait for my go-ahead.

## Must not break

- **Mini-zine imposition:** 2 × 4 cells. The top row is rotated 180° and reads 5, 4, 3, 2 from left to right; the bottom row reads 6, 7, 8, 1. A dashed cut line runs across the middle two columns.
- **Booklet imposition:** sheet i front is [N−2i | 1+2i]; back is [2+2i | N−1−2i]. Flip on the short edge.
- **One renderer per platform (D2c):** it draws the editor, thumbnails, 3D and print. Print is 300 DPI.
- **Cross-platform match (D3c):** web and Flutter output must match per the definition in D3c.
- **Safe margin:** 7% of page width, clamped to 4–10 mm.
- **One tier map:** `TIERS` decides free vs Pro on both platforms.
- **Privacy:** photos and zine content never reach our servers, the ad networks, Sentry or PostHog.

## Where things stand

**M0 (repo and tooling) is done locally:**
- `git init` on `main`, and a `.gitignore` that covers secrets and build output.
- `web/`: TypeScript 7.0, Vite 8.4 and Vitest 5.1. Typecheck, test and build pass.
- `app/`: Flutter 3.41.2 / Dart 3.11, Android only, placeholder app ID `dev.placeholder.zinemaker`. MVVM layout per Flutter's architecture guide; Riverpod with code generation (flutter_riverpod 3.3.1, riverpod_annotation 4.0.2, riverpod_generator 4.0.3, which are the newest versions Dart 3.11 allows). `flutter analyze` is clean and 2/2 tests pass.
- Debug APK build: `flutter build apk --debug` succeeded (`app/build/app/outputs/flutter-apk/app-debug.apk`, Gradle about 3.5 minutes on the first run), so the Android toolchain works.
- `shared/fixtures/` and `firebase/` exist with READMEs. CI is in `.github/workflows/ci.yml` (web + app jobs).

**Not done yet:**
- Nothing is committed.
- The GitHub repo doesn't exist, so CI has never run. M0's "done when" is CI green on GitHub.

**Leftovers:**
- An empty `zinemaker-handoff/docs/` folder; deleting it is safe.
- `zinemaker-handoff/tests/node_modules/` exists from running the demo tests; git ignores it.

## Next steps

1. **Ask me before the first commit** and before creating the private GitHub repo. `gh` is installed and signed in. Then push and confirm CI is green. That closes M0.
2. **Start M1** (TypeScript core + shared fixtures, test-first), but only after my go-ahead.

## Running several tasks at once

I'm running multiple Claude Code sessions on this repo. To keep them from colliding:

- **One branch per task** (a git worktree per session), merged one at a time.
- **Only one session writes `shared/fixtures/` and the TypeScript core at a time.** Fixtures are generated from `web/`'s core.
- **The dependency order is real.**
  - M1 comes before M2 and M3.
  - After M1, M2 (Dart core) and M3 (web print output) can run in parallel.
  - M4 needs M2 and M3.
  - M5 needs M3; M6 needs M4.
- **`docs/decisions.md` is append-only.** Add new decisions at the bottom and keep D-numbers unique. Check the last number on `main` before adding one.

## Open items that need my answers before certain milestones

- **Before M5 (undo/redo):** B5, the undo/redo granularity.
- **Before M7 (free features):** B1–B4, B12 and B14 in `open-questions.md` (photo-layout data model, margins, full-bleed margin, size nudge, manual duplex, credit line).
- **Before M8–M11:**
  - Confirm the export quota's month is UTC.
  - Verify that RevenueCat Web Billing and Paddle can sell a one-time product.
  - Set the price, the minimum Android version, the final app ID and name, and whether to upgrade Flutter.
