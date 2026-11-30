// Builds golden PDFs with the M3 web pipeline and compares them with the
// demo's (D14). Dev server only.
import { goldenCase } from '../golden/cases.ts';
import { buildPdf } from '../../src/pdf/pdf.ts';
import { MemoryImageStore } from '../../src/images/store.ts';
import { useImageStore } from '../../src/images/images.ts';
import { comparePdfs, sheetRasters } from './compare.ts';
import { loadTestImages, toBase64, fromBase64 } from './shared.ts';

async function setup() {
  const store = new MemoryImageStore();
  for (const img of await loadTestImages()) {
    await store.putImage({ id: img.id, zineId: 'golden', blob: img.blob, preview: img.blob, w: img.w, h: img.h, pw: img.w, ph: img.h, createdAt: 0 });
  }
  useImageStore(store);
}

const ready = setup();

async function build(name: string): Promise<string> {
  await ready;
  const c = goldenCase(name);
  const out = await buildPdf(c.zine, { test: c.test });
  return toBase64(out.bytes);
}

async function compare(demoB64: string, oursB64: string, opts: { maskCheckLine: boolean }) {
  return comparePdfs(fromBase64(demoB64), fromBase64(oursB64), opts);
}

async function sheets(b64: string) {
  return sheetRasters(fromBase64(b64));
}

Object.assign(window, { zmOurs: { ready: ready.then(() => true), build, compare, sheets } });
