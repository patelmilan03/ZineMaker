# Fold tutorial bundle: the app ↔ WebView interface

2026-11-30 · agreed between the M5 (web) and M6 (Android) threads. Decisions D4c and D17f.

The mini-zine "How to fold" tutorial exists only in TypeScript (three.js). The Android app shows it in a WebView (`webview_flutter`) from one self-contained HTML file in its assets. This page is the contract between that file and the app, so the bundle can be rebuilt or replaced without touching the app.

## Where the bundle comes from

| When | File | Built by |
|---|---|---|
| Now (interim) | `app/assets/tutorial/index.html` | `node tool/tutorial_bundle/build.mjs` in `app/` (needs `npm ci` in `web/`). Bundles the frozen demo's `foldtutorial.js`, `foldmotion.js`, `dom.js`, `icons.js` and three.js r160 with the shims in `app/tool/tutorial_bundle/shims/`, plus the demo's CSS and fonts. |
| After M5 merges | the web app's `tutorial.html` entry | M5's Vite build. Copy its single-file output to `app/assets/tutorial/index.html`. |

The file must be self-contained (scripts, styles and fonts inline) and must not fetch anything: the WebView loads it from the app's assets, offline.

## App → bundle

When the page is ready, the app calls:

```js
window.zmTutorial.start({
  pageWidthMm: 74.25,          // the zine's page size
  pageHeightMm: 105,
  filledPages: 5,              // filledPageCount(zine); 3 or more starts on "Your pages"
  pages: {
    yours:   [/* 8 PNG data URLs, pages 1–8, the user's content */],
    numbers: [/* 8 PNG data URLs, pages 1–8, big page numbers (fold test) */],
  },
});
```

- Pages are rendered by the app's own renderer (D2c) at 420 px wide, print target (white paper), in order 1–8.
- Pages are plain renders: the bundle draws the red cut line on pages 3, 4, 7 and 8 itself.

## Bundle → app

Messages are JSON strings sent with `window.ZmTutorial.postMessage(JSON.stringify(msg))` when that channel exists (it does inside the app; in a browser it's absent and nothing is sent).

| `type` | Extra fields | When | The app |
|---|---|---|---|
| `ready` | — | The script has loaded and `zmTutorial.start` can be called | Renders the pages and calls `start` |
| `step` | `index` (0-based) | The shown step changes | Nothing yet |
| `fallback` | `reason` (text) | 3D can't run here (three.js or WebGL failed) | Closes the tutorial and shows the native picture steps with the reason |
| `pictures` | — | The user asked for "the steps as pictures instead" | Closes the tutorial and shows the native picture steps |
| `close` | — | The user closed the tutorial (also sent just before `pictures` or `fallback`) | Closes the tutorial screen after 250 ms unless `pictures` or `fallback` follows |

Android's back button also closes the tutorial screen.

## Checks

- `integration_test/app_flow_test.dart` opens the tutorial on a device and checks it doesn't fall back to pictures.
- To try the bundle in a desktop browser: open `app/assets/tutorial/index.html`, then in the console define `window.ZmTutorial = { postMessage: console.log }` before reloading, and call `zmTutorial.start(...)` with any 8 images.
