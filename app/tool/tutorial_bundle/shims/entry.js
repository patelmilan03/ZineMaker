// Interim fold tutorial bundle for the Android app (D4c). Runs the frozen
// demo's foldtutorial.js unchanged inside a WebView, with small shims in place
// of the demo's renderer, image store and app shell. Replaced by the web
// app's own tutorial bundle (M5, tutorial.html) once that exists; the
// message interface is the same (docs/fold-tutorial-bundle.md).
import { openFoldTutorial } from './ui/foldtutorial.js';
import { setPages } from './render.js';
import { post } from './bridge.js';

const app = {
  // The demo calls this for its picture-steps fallback; the app draws them natively.
  openFoldSteps2D(format, note) {
    post(note ? { type: 'fallback', reason: note } : { type: 'pictures' });
  },
};

function loadImage(src) {
  return new Promise((resolve, reject) => {
    const img = new Image();
    img.onload = () => resolve(img);
    img.onerror = reject;
    img.src = src;
  });
}

window.zmTutorial = {
  /** { pageWidthMm, pageHeightMm, filledPages, pages: { yours: [8], numbers: [8] } } */
  async start(opts) {
    const [yours, numbers] = await Promise.all([
      Promise.all(opts.pages.yours.map(loadImage)),
      Promise.all(opts.pages.numbers.map(loadImage)),
    ]);
    setPages({ yours, numbers });
    const zine = {
      pageWidthMm: opts.pageWidthMm,
      pageHeightMm: opts.pageHeightMm,
      filledPages: opts.filledPages,
      pages: [],
    };
    // Report step changes from the step chip the demo updates.
    let last = -1;
    const watch = new MutationObserver(() => {
      const chip = document.querySelector('.f3-chip');
      const m = chip && /Step (\d+)/.exec(chip.textContent || '');
      if (m && Number(m[1]) - 1 !== last) {
        last = Number(m[1]) - 1;
        post({ type: 'step', index: last });
      }
    });
    watch.observe(document.body, { subtree: true, childList: true, characterData: true });
    await openFoldTutorial(app, zine);
  },
};

post({ type: 'ready' });
