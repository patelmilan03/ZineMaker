// Builds golden PDFs with the FROZEN demo (zinemaker-handoff/app, read only).
// Loads the demo's own fonts (fonts.css) and pdf-lib (vendor/), then calls
// its buildPdf on the same zines and test photos as ours.ts.
import { goldenCase } from '../golden/cases.ts';
import { loadTestImages, repoUrl, toBase64 } from './shared.ts';
import { storage, images, pdf, config as demoConfig } from './demo-modules.js';
import { TYPE } from '../../src/core/config.ts';

// Deliberate change since the demo froze (2026-12-02): full-page text starts
// smaller. Give the demo the same size rule so the rest stays comparable.
Object.assign(demoConfig.TYPE.full, TYPE.full);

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

/**
 * The demo breaks lines with canvas measureText. With hinted fonts (Chromium
 * on Linux by default) the 100 px advance is rounded to 60 px = 0.6 em
 * instead of Courier Prime's 1228/2048 em, so its line breaks would depend
 * on the OS (exactly what D11e removes). playwright.config.ts turns hinting
 * off; this check fails fast if the reference ever measures differently.
 */
async function checkDemoMeasure(): Promise<void> {
  await document.fonts.load('400 20px "Courier Prime"');
  const ctx = document.createElement('canvas').getContext('2d')!;
  ctx.font = '400 100px "Courier Prime", "Courier New", Courier, monospace';
  const em = ctx.measureText('M'.repeat(100)).width / 100 / 100;
  if (Math.abs(em - 1228 / 2048) > 1e-6) {
    throw new Error(`demo reference measures Courier Prime at ${em} em per character, not 1228/2048 (font hinting?)`);
  }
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
  await checkDemoMeasure();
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
