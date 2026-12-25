// Print-ready PDF, built in the browser with pdf-lib 1.17.1 (D3b).
// Ported from the demo's pdf.js (M3). Each zine page is rendered once at
// print DPI by the same renderer as the editor, then placed on the sheets
// the imposition describes. The fold test sheet gains a 5 cm check line.

import { PDFDocument, StandardFonts, rgb, type PDFImage } from 'pdf-lib';
import { impose, sheetsOfPlan, POSTER_PAGE } from '../core/imposition.ts';
import { renderPageToCanvas, type ImageSource } from '../render/render.ts';
import { ensureFonts } from '../render/fonts.ts';
import { loadPrintSource, imageInfo } from '../images/images.ts';
import { resolvePhoto, pageBoxes, PT_PER_MM, type Box, type PhotoTransform } from '../core/layout.ts';
import { contentBox } from '../core/items.ts';
import { pageRole, pageFullBleed, boxOptsOf, zinePageSize, posterSheetZine, type Zine } from '../core/model.ts';
import { PRINT, APP } from '../core/config.ts';
import { checkLine } from './testsheet.ts';
import { zipStore } from './zip.ts';

export { pdfFilename } from './filename.ts';

export class ExportCancelled extends Error {}

export interface BuildPdfOptions {
  test?: boolean; // large page numbers instead of content
  onProgress?: (fraction: number, label: string) => void;
  isCancelled?: () => boolean;
}

export interface BuiltPdf {
  bytes: Uint8Array;
  blob: Blob;
  sheets: number;
  sides: number;
}

const tick = () => new Promise<void>((r) => setTimeout(r, 0));

function canvasToBytes(canvas: HTMLCanvasElement, type: string, quality?: number): Promise<Uint8Array> {
  return new Promise((resolve, reject) => {
    canvas.toBlob(
      async (b) => {
        if (!b) return reject(new Error('Couldn’t encode a page (the image may be too large for this device).'));
        resolve(new Uint8Array(await b.arrayBuffer()));
      },
      type,
      quality,
    );
  });
}

/** Decode the original photos for one page at the size they print. */
async function printSourcesFor(zine: Zine, pageNumber: number, k: number): Promise<Map<string, ImageSource>> {
  const page = zine.pages[pageNumber - 1]!;
  const { widthMm: W, heightMm: H } = zinePageSize(zine);
  const wanted: Array<{ slot: Box; photo: PhotoTransform & { imageId: string } }> = [];
  const main = pageBoxes(pageRole(zine, pageNumber), W, H, pageFullBleed(zine, pageNumber), boxOptsOf(zine, pageNumber)).photo;
  if (main && page.photo) wanted.push({ slot: main, photo: page.photo });
  for (const it of page.items ?? []) if (it.kind === 'photo' && it.photo && !it.parked) wanted.push({ slot: contentBox(it, W, H), photo: it.photo });
  // One decode per image, at the largest size any use of it prints.
  const sizes = new Map<string, { w: number; h: number }>();
  for (const { slot, photo } of wanted) {
    const info = await imageInfo(photo.imageId);
    if (!info) continue;
    const r = resolvePhoto(slot, photo, info.w, info.h);
    const prev = sizes.get(photo.imageId);
    const w = info.w * r.scale * k;
    if (!prev || w > prev.w) sizes.set(photo.imageId, { w, h: info.h * r.scale * k });
  }
  const out = new Map<string, ImageSource>();
  for (const [id, s] of sizes) {
    const src = await loadPrintSource(id, s.w, s.h);
    if (src) out.set(id, src);
  }
  return out;
}

export async function buildPdf(zine: Zine, { test = false, onProgress, isCancelled }: BuildPdfOptions = {}): Promise<BuiltPdf> {
  onProgress?.(0, 'Preparing…');
  await ensureFonts();
  const plan = impose(zine.format, zine.pageCount, zine.paper);
  const dpi = test ? PRINT.testSheetDpi : PRINT.dpi;
  const k = dpi / 25.4;
  const doc = await PDFDocument.create();
  doc.setTitle(test ? `${zine.name} (fold test)` : zine.name);
  doc.setCreator(APP.name);
  doc.setProducer(`${APP.name}, rendered on-device`);
  doc.setCreationDate(new Date());

  const rotation = new Map<number, number>();
  plan.sides.forEach((s) => s.cells.forEach((c) => rotation.set(c.page, c.rotation)));

  const hasPoster = plan.sides.some((s) => s.cells.some((c) => c.page === POSTER_PAGE));
  const total = zine.pageCount + plan.sides.length + (hasPoster ? 1 : 0);
  let done = 0;
  const embedded = new Map<number, PDFImage>();

  for (let p = 1; p <= zine.pageCount; p++) {
    if (isCancelled?.()) throw new ExportCancelled();
    onProgress?.(done / total, `Rendering page ${p} of ${zine.pageCount}`);
    await tick();
    const sources = test ? new Map<string, ImageSource>() : await printSourcesFor(zine, p, k);
    const getImage = (id: string) => sources.get(id) ?? null;
    const { canvas } = renderPageToCanvas(zine, p, plan.pageWidthMm * k, {
      target: 'print',
      getImage,
      test,
      rotate180: rotation.get(p) === 180,
    });
    const photo = sources.size > 0;
    const bytes = await canvasToBytes(canvas, photo ? 'image/jpeg' : 'image/png', PRINT.jpegQuality);
    embedded.set(p, photo ? await doc.embedJpg(bytes) : await doc.embedPng(bytes));
    canvas.width = 0;
    canvas.height = 0;
    for (const src of sources.values()) {
      try {
        (src.img as ImageBitmap | undefined)?.close?.();
      } catch {
        // ignore
      }
    }
    done++;
  }

  if (hasPoster) {
    // The poster side: page 1 drawn at the size of the whole sheet.
    const pz = posterSheetZine(zine);
    const sources = test ? new Map<string, ImageSource>() : await printSourcesFor(pz, 1, k);
    const { canvas } = renderPageToCanvas(pz, 1, plan.sheetWidthMm * k, { target: 'print', getImage: (id) => sources.get(id) ?? null, test });
    const photo = sources.size > 0;
    const bytes = await canvasToBytes(canvas, photo ? 'image/jpeg' : 'image/png', PRINT.jpegQuality);
    embedded.set(POSTER_PAGE, photo ? await doc.embedJpg(bytes) : await doc.embedPng(bytes));
    canvas.width = 0;
    canvas.height = 0;
    done++;
  }

  const helv = test ? await doc.embedFont(StandardFonts.Helvetica) : null;
  const gray = rgb(PRINT.cutLine.gray, PRINT.cutLine.gray, PRINT.cutLine.gray);
  const sheetW = plan.sheetWidthMm * PT_PER_MM;
  const sheetH = plan.sheetHeightMm * PT_PER_MM;
  const pt = (xMm: number, yMm: number) => ({ x: xMm * PT_PER_MM, y: sheetH - yMm * PT_PER_MM });

  for (const side of plan.sides) {
    onProgress?.(done / total, 'Placing pages on sheets');
    const page = doc.addPage([sheetW, sheetH]);
    for (const cell of side.cells) {
      page.drawImage(embedded.get(cell.page)!, {
        x: cell.xMm * PT_PER_MM,
        y: sheetH - (cell.yMm + cell.heightMm) * PT_PER_MM,
        width: cell.widthMm * PT_PER_MM,
        height: cell.heightMm * PT_PER_MM,
      });
    }
    for (const m of side.marks) {
      if (m.kind !== 'cut') continue;
      page.drawLine({
        start: pt(m.x1Mm, m.y1Mm),
        end: pt(m.x2Mm, m.y2Mm),
        thickness: PRINT.cutLine.width,
        color: gray,
        dashArray: [...PRINT.cutLine.dash],
      });
    }
    if (test && helv) {
      const label =
        plan.format === 'mini'
          ? 'Fold test · print one side · cut the dashed line'
          : plan.format === 'accordion'
            ? `Fold test · strip sheet ${side.sheetIndex + 1} of 2 · print one side`
            : plan.format === 'poster'
              ? `Fold test · ${side.side === 'front' ? 'pages side · cut the dashed line' : 'poster side'}`
          : `Fold test · sheet ${side.sheetIndex + 1} of ${plan.sides.length / 2} · ${side.side} side`;
      const size = 8;
      const w = helv.widthOfTextAtSize(label, size);
      page.drawText(label, { x: (sheetW - w) / 2, y: 7 * PT_PER_MM, size, font: helv, color: gray });
      // 5 cm check line (D14g): measure it to confirm the sheet printed at 100%.
      const c = checkLine(plan.sheetWidthMm, plan.sheetHeightMm);
      const ink = rgb(0.2, 0.2, 0.22);
      page.drawLine({ start: pt(c.line.x1Mm, c.line.y1Mm), end: pt(c.line.x2Mm, c.line.y2Mm), thickness: 0.75, color: ink });
      for (const t of c.ticks) {
        page.drawLine({ start: pt(t.x1Mm, t.y1Mm), end: pt(t.x2Mm, t.y2Mm), thickness: 0.75, color: ink });
      }
      const capSize = 7;
      const cw = helv.widthOfTextAtSize(c.caption, capSize);
      const cap = pt(c.captionXMm, c.captionYMm);
      page.drawText(c.caption, { x: cap.x - cw / 2, y: cap.y, size: capSize, font: helv, color: ink });
    }
    done++;
  }

  onProgress?.(0.98, 'Saving PDF…');
  await tick();
  const bytes = await doc.save();
  onProgress?.(1, 'Done');
  return {
    bytes,
    blob: new Blob([bytes as BlobPart], { type: 'application/pdf' }),
    sheets: sheetsOfPlan(plan),
    sides: plan.sides.length,
  };
}

export type ImageFormat = 'jpeg' | 'png';

export interface BuiltImages {
  blob: Blob;
  /** Sheet sides drawn; more than one are bundled in a zip. */
  sides: number;
  zipped: boolean;
}

/** iOS Safari refuses canvases over this many pixels; only A3 gets near it. */
const MAX_CANVAS_PIXELS = 16_700_000;

/**
 * The printed sheets as pictures: the same imposed layout as the PDF, cut line
 * included, one picture per sheet side. A mini-zine is a single picture.
 */
export async function buildImages(
  zine: Zine,
  format: ImageFormat,
  { onProgress, isCancelled }: Pick<BuildPdfOptions, 'onProgress' | 'isCancelled'> = {},
): Promise<BuiltImages> {
  onProgress?.(0, 'Preparing…');
  await ensureFonts();
  const plan = impose(zine.format, zine.pageCount, zine.paper);
  const k = Math.min(PRINT.dpi / 25.4, Math.sqrt(MAX_CANVAS_PIXELS / (plan.sheetWidthMm * plan.sheetHeightMm)));
  const ext = format === 'jpeg' ? 'jpg' : 'png';
  const type = format === 'jpeg' ? 'image/jpeg' : 'image/png';
  const entries: Array<{ name: string; bytes: Uint8Array }> = [];
  let done = 0;
  for (const side of plan.sides) {
    const sheet = document.createElement('canvas');
    sheet.width = Math.floor(plan.sheetWidthMm * k);
    sheet.height = Math.floor(plan.sheetHeightMm * k);
    const ctx = sheet.getContext('2d');
    if (!ctx) throw new Error('Couldn’t draw the sheet (it may be too large for this device).');
    ctx.fillStyle = '#fff';
    ctx.fillRect(0, 0, sheet.width, sheet.height);
    for (const cell of side.cells) {
      if (isCancelled?.()) throw new ExportCancelled();
      onProgress?.(done / zine.pageCount, `Rendering page ${cell.page}`);
      await tick();
      const poster = cell.page === POSTER_PAGE;
      const cz = poster ? posterSheetZine(zine) : zine;
      const cp = poster ? 1 : cell.page;
      const sources = await printSourcesFor(cz, cp, k);
      const { canvas } = renderPageToCanvas(cz, cp, cell.widthMm * k, {
        target: 'print',
        getImage: (id) => sources.get(id) ?? null,
        rotate180: cell.rotation === 180,
      });
      ctx.drawImage(canvas, cell.xMm * k, cell.yMm * k, cell.widthMm * k, cell.heightMm * k);
      canvas.width = 0;
      canvas.height = 0;
      for (const src of sources.values()) {
        try {
          (src.img as ImageBitmap | undefined)?.close?.();
        } catch {
          // ignore
        }
      }
      done++;
    }
    const pxPerPt = k / PT_PER_MM;
    for (const m of side.marks) {
      if (m.kind !== 'cut') continue;
      const g = Math.round(PRINT.cutLine.gray * 255);
      ctx.strokeStyle = `rgb(${g}, ${g}, ${g})`;
      ctx.lineWidth = PRINT.cutLine.width * pxPerPt;
      ctx.setLineDash(PRINT.cutLine.dash.map((d) => d * pxPerPt));
      ctx.beginPath();
      ctx.moveTo(m.x1Mm * k, m.y1Mm * k);
      ctx.lineTo(m.x2Mm * k, m.y2Mm * k);
      ctx.stroke();
    }
    entries.push({ name: `sheet-${side.sheetIndex + 1}-${side.side}.${ext}`, bytes: await canvasToBytes(sheet, type, PRINT.jpegQuality) });
    sheet.width = 0;
    sheet.height = 0;
  }
  onProgress?.(0.98, 'Saving…');
  await tick();
  const zipped = entries.length > 1;
  const blob = zipped ? new Blob([zipStore(entries) as BlobPart], { type: 'application/zip' }) : new Blob([entries[0]!.bytes as BlobPart], { type });
  onProgress?.(1, 'Done');
  return { blob, sides: entries.length, zipped };
}

/** Save a file with a normal download link (the demo's Claude-only path is gone, HANDOFF §3). */
export function saveFile(blob: Blob, filename: string): void {
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 20000);
}
