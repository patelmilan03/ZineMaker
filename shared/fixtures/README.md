# Shared fixtures

JSON files of expected core results (imposition, page boxes, photo maths, text fit, backgrounds, tier rules, fold matrices).

- **Written by** the TypeScript core in `web/` (generator arrives in M1). Don't edit by hand.
- **Read by** the Vitest suite in `web/` and the `flutter test` suite in `app/`. Both must match (decision D2b).
- CI fails if the committed files differ from a fresh generation.
