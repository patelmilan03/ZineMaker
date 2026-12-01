# ZineMaker (working title)

Make a zine from your photos, preview it in 3D, export a print-ready PDF, print, fold, staple.

| Folder | What |
|---|---|
| `web/` | Website and web app: TypeScript + Vite |
| `app/` | Android app: Flutter + Riverpod (MVVM) |
| `shared/fixtures/` | Expected core results shared by both test suites |
| `firebase/` | Firestore rules and tests (from M8) |
| `docs/` | Decisions, architecture, product rules, milestones, open questions |
| `zinemaker-handoff/` | Frozen reference: the original demo, screenshots, reference PDFs |

## Run

Web: `cd web`, `npm install`, `npm run dev`, open http://localhost:5173 (tests: `npm test`; browser tests: `npm run e2e`). Deploying: `docs/deploy.md`. Android release APKs: `docs/release.md`.

App: `cd app`, `flutter pub get`, `dart run build_runner build`, `flutter run` (tests: `flutter test`).

Demo (reference): `cd zinemaker-handoff/app`, `python -m http.server 8000`.
