// Builds golden PDFs with the FROZEN demo (zinemaker-handoff/app, read only).
// Loads the demo's own fonts (fonts.css) and pdf-lib (vendor/), then calls
// its buildPdf on the same zines and test photos as ours.ts.
import { goldenCase } from '../golden/cases.ts';
import { loadTestImages, repoUrl, toBase64 } from './shared.ts';
import { storage, images, pdf } from './demo-modules.js';

const DEMO = 'zinemaker-handoff/app';

function loadScript(src: string): Promise<void> {
  return new Promise((resolve, reject) => {
    const s = document.createElement('script');
    s.src = src;
    s.onload = () => resolve();
    s.onerror = () => reject(new Error(`load ${src}`));
    document.head.appendChild(s);
  });
}

function loadCss(href: string): Promise<void> {
  return new Promise((resolve, reject) => {
    const l = document.createElement('link');
    l.rel = 'stylesheet';
    l.href = href;
    l.onload = () => resolve();
    l.onerror = () => reject(new Error(`load ${href}`));
    document.head.appendChild(l);
  });
}

async function setup() {
  await loadCss(repoUrl(`${DEMO}/css/fonts.css`));
  await loadScript(repoUrl(`${DEMO}/vendor/pdf-lib.min.js`)); // sets window.PDFLib, so loadPdfLib skips its own loader
  // storage.js stays in memory mode (initStorage is never called).
  for (const img of await loadTestImages()) {
    await storage.putImage({ id: img.id, zineId: 'golden', blob: img.blob, preview: img.blob, w: img.w, h: img.h, pw: img.w, ph: img.h });
  }
  // Prove the demo's pdf.js sees the same storage module instance.
  const probe = await images.imageInfo('portrait.png');
  if (!probe) throw new Error('demo images.js does not see the harness storage');
  return pdf;
}

const ready = setup();

async function build(name: string): Promise<string> {
  const pdf = await ready;
  const c = goldenCase(name);
  const out = await pdf.buildPdf(c.zine, { test: c.test });
  return toBase64(new Uint8Array(await out.blob.arrayBuffer()));
}

Object.assign(window, { zmDemo: { ready: ready.then(() => true), build } });
