// Compares two PDFs the way D3c defines a match (D14f):
//  - structure: same number of sheets, same sheet sizes, every placed page
//    image at the same position and size within ±0.05 mm;
//  - pixels: each sheet rasterised with pdfjs-dist at 150 DPI and compared
//    with pixelmatch (threshold 0.1); a sheet fails above 0.1% differing pixels.
// The test sheet's 5 cm line is new in M3, so that strip can be masked.
import * as pdfjs from 'pdfjs-dist';
import workerUrl from 'pdfjs-dist/build/pdf.worker.min.mjs?url';
import pixelmatch from 'pixelmatch';
import { PT_PER_MM } from '../../src/core/layout.ts';

pdfjs.GlobalWorkerOptions.workerSrc = workerUrl;

export const RASTER_DPI = 150;
export const PIXEL_THRESHOLD = 0.1;
export const MAX_DIFF_RATIO = 0.001;
export const PLACEMENT_TOLERANCE_MM = 0.05;

export interface Placement {
  xMm: number;
  yMm: number;
  wMm: number;
  hMm: number;
}

export interface SheetResult {
  index: number;
  sizeMm: [number, number];
  width: number;
  height: number;
  diffPixels: number;
  diffRatio: number;
  placements: number;
  placementError: string | null;
  diffPng: string | null; // data URL, only when the sheet fails
}

export interface CompareResult {
  sheets: number;
  sheetCountMatch: boolean;
  results: SheetResult[];
  failures: string[];
}

type Matrix = [number, number, number, number, number, number];
const mul = (m: Matrix, n: Matrix): Matrix => [
  m[0] * n[0] + m[2] * n[1],
  m[1] * n[0] + m[3] * n[1],
  m[0] * n[2] + m[2] * n[3],
  m[1] * n[2] + m[3] * n[3],
  m[0] * n[4] + m[2] * n[5] + m[4],
  m[1] * n[4] + m[3] * n[5] + m[5],
];

/** Image placements on a page, from its operator list (pdf-lib writes q, cm, Do, Q). */
async function placements(page: pdfjs.PDFPageProxy): Promise<Placement[]> {
  const ops = await page.getOperatorList();
  const out: Placement[] = [];
  let ctm: Matrix = [1, 0, 0, 1, 0, 0];
  const stack: Matrix[] = [];
  for (let i = 0; i < ops.fnArray.length; i++) {
    const fn = ops.fnArray[i];
    const args = ops.argsArray[i] as unknown[];
    if (fn === pdfjs.OPS.save) stack.push(ctm);
    else if (fn === pdfjs.OPS.restore) ctm = stack.pop() ?? [1, 0, 0, 1, 0, 0];
    else if (fn === pdfjs.OPS.transform) ctm = mul(ctm, args as Matrix);
    else if (fn === pdfjs.OPS.paintImageXObject) {
      const mm = 1 / PT_PER_MM;
      out.push({ xMm: ctm[4] * mm, yMm: ctm[5] * mm, wMm: ctm[0] * mm, hMm: ctm[3] * mm });
    }
  }
  return out;
}

export async function rasterise(page: pdfjs.PDFPageProxy): Promise<{ data: Uint8ClampedArray; width: number; height: number }> {
  const viewport = page.getViewport({ scale: RASTER_DPI / 72 });
  const canvas = document.createElement('canvas');
  canvas.width = Math.round(viewport.width);
  canvas.height = Math.round(viewport.height);
  const ctx = canvas.getContext('2d', { willReadFrequently: true })!;
  await page.render({ canvas, canvasContext: ctx, viewport }).promise;
  return { data: ctx.getImageData(0, 0, canvas.width, canvas.height).data, width: canvas.width, height: canvas.height };
}

/** Copies a rectangle (px) of `from` into `to`, so it can't count as a difference. */
function mask(to: Uint8ClampedArray, from: Uint8ClampedArray, width: number, x0: number, y0: number, x1: number, y1: number) {
  for (let y = Math.max(0, y0); y < y1; y++) {
    for (let x = Math.max(0, x0); x < Math.min(width, x1); x++) {
      const i = (y * width + x) * 4;
      to[i] = from[i]!;
      to[i + 1] = from[i + 1]!;
      to[i + 2] = from[i + 2]!;
      to[i + 3] = from[i + 3]!;
    }
  }
}

export async function comparePdfs(
  demoBytes: Uint8Array,
  oursBytes: Uint8Array,
  { maskCheckLine }: { maskCheckLine: boolean },
): Promise<CompareResult> {
  const demoTask = pdfjs.getDocument({ data: demoBytes });
  const oursTask = pdfjs.getDocument({ data: oursBytes });
  const demo = await demoTask.promise;
  const ours = await oursTask.promise;
  const failures: string[] = [];
  const sheetCountMatch = demo.numPages === ours.numPages;
  if (!sheetCountMatch) failures.push(`sheet count: demo ${demo.numPages}, ours ${ours.numPages}`);
  const results: SheetResult[] = [];
  const n = Math.min(demo.numPages, ours.numPages);
  for (let i = 1; i <= n; i++) {
    const a = await demo.getPage(i);
    const b = await ours.getPage(i);
    const [, , aw, ah] = a.view;
    const [, , bw, bh] = b.view;
    const sizeMm: [number, number] = [bw! / PT_PER_MM, bh! / PT_PER_MM];
    if (Math.abs(aw! - bw!) > 1e-6 || Math.abs(ah! - bh!) > 1e-6) failures.push(`sheet ${i} size: demo ${aw}×${ah} pt, ours ${bw}×${bh} pt`);

    // Structure: placements in drawing order (= page order on the sheet).
    const pa = await placements(a);
    const pb = await placements(b);
    let placementError: string | null = null;
    if (pa.length !== pb.length) placementError = `${pa.length} vs ${pb.length} placed pages`;
    else {
      for (let j = 0; j < pa.length; j++) {
        const d = pa[j]!;
        const o = pb[j]!;
        const worst = Math.max(Math.abs(d.xMm - o.xMm), Math.abs(d.yMm - o.yMm), Math.abs(d.wMm - o.wMm), Math.abs(d.hMm - o.hMm));
        if (worst > PLACEMENT_TOLERANCE_MM) {
          placementError = `page image ${j + 1} off by ${worst.toFixed(4)} mm`;
          break;
        }
      }
    }
    if (placementError) failures.push(`sheet ${i} placement: ${placementError}`);

    // Pixels.
    const ra = await rasterise(a);
    const rb = await rasterise(b);
    const { width, height } = ra;
    let diffPixels = width * height;
    let diffPng: string | null = null;
    if (rb.width === width && rb.height === height) {
      if (maskCheckLine) {
        // 5 cm line, ticks and caption: centred ±40 mm, 20 mm to 10 mm above the bottom edge.
        const pxPerMm = RASTER_DPI / 25.4;
        const cx = width / 2;
        mask(rb.data, ra.data, width, Math.floor(cx - 40 * pxPerMm), Math.floor(height - 20 * pxPerMm), Math.ceil(cx + 40 * pxPerMm), Math.ceil(height - 10 * pxPerMm));
      }
      const out = new Uint8ClampedArray(width * height * 4);
      diffPixels = pixelmatch(ra.data, rb.data, out, width, height, { threshold: PIXEL_THRESHOLD });
      if (diffPixels / (width * height) > MAX_DIFF_RATIO) {
        const c = document.createElement('canvas');
        c.width = width;
        c.height = height;
        c.getContext('2d')!.putImageData(new ImageData(out, width, height), 0, 0);
        diffPng = c.toDataURL('image/png');
      }
    } else {
      failures.push(`sheet ${i} raster size: demo ${width}×${height}, ours ${rb.width}×${rb.height}`);
    }
    const diffRatio = diffPixels / (width * height);
    if (diffRatio > MAX_DIFF_RATIO) failures.push(`sheet ${i} pixels: ${(diffRatio * 100).toFixed(3)}% differ (max ${MAX_DIFF_RATIO * 100}%)`);
    results.push({ index: i, sizeMm, width, height, diffPixels, diffRatio, placements: pb.length, placementError, diffPng });
  }
  await demoTask.destroy();
  await oursTask.destroy();
  return { sheets: ours.numPages, sheetCountMatch, results, failures };
}

/** Every sheet side of a PDF rasterised at 150 DPI: RGBA pixels as base64 (reference images for Flutter, F2). */
export async function sheetRasters(bytes: Uint8Array): Promise<Array<{ width: number; height: number; rgba: string }>> {
  const task = pdfjs.getDocument({ data: bytes });
  const doc = await task.promise;
  const out: Array<{ width: number; height: number; rgba: string }> = [];
  for (let i = 1; i <= doc.numPages; i++) {
    const r = await rasterise(await doc.getPage(i));
    const u8 = new Uint8Array(r.data.buffer, r.data.byteOffset, r.data.byteLength);
    let bin = '';
    for (let j = 0; j < u8.length; j += 0x8000) bin += String.fromCharCode(...u8.subarray(j, j + 0x8000));
    out.push({ width: r.width, height: r.height, rgba: btoa(bin) });
  }
  await task.destroy();
  return out;
}
