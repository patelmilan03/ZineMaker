// Print-ready PDF, built in the browser with pdf-lib 1.17.1 (D3b).
// Ported from the demo's pdf.js (M3). Each zine page is rendered once at
// print DPI by the same renderer as the editor, then placed on the sheets
// the imposition describes. The fold test sheet gains a 5 cm check line.

import { PDFDocument, StandardFonts, rgb, type PDFImage } from 'pdf-lib';
import { impose } from '../core/imposition.ts';
import { renderPageToCanvas, type ImageSource } from '../render/render.ts';
import { ensureFonts } from '../render/fonts.ts';
import { loadPrintSource, imageInfo } from '../images/images.ts';
import { resolvePhoto, pageBoxes, PT_PER_MM } from '../core/layout.ts';
import { pageRole, zinePageSize, type Zine } from '../core/model.ts';
import { PRINT, APP } from '../core/config.ts';
import { checkLine } from './testsheet.ts';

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

/** Decode the original photo for one page at the size it prints. */
async function printSourceFor(zine: Zine, pageNumber: number, k: number): Promise<ImageSource | null> {
  const page = zine.pages[pageNumber - 1]!;
  if (!page.photo) return null;
  const { widthMm: W, heightMm: H } = zinePageSize(zine);
  const slot = pageBoxes(pageRole(zine, pageNumber), W, H, zine.fullBleed === true).photo;
  if (!slot) return null;
  const info = await imageInfo(page.photo.imageId);
  if (!info) return null;
  const r = resolvePhoto(slot, page.photo, info.w, info.h);
  return loadPrintSource(page.photo.imageId, info.w * r.scale * k, info.h * r.scale * k);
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

  const total = zine.pageCount + plan.sides.length;
  let done = 0;
  const embedded = new Map<number, PDFImage>();

  for (let p = 1; p <= zine.pageCount; p++) {
    if (isCancelled?.()) throw new ExportCancelled();
    onProgress?.(done / total, `Rendering page ${p} of ${zine.pageCount}`);
    await tick();
    const src = test ? null : await printSourceFor(zine, p, k);
    const imageId = zine.pages[p - 1]!.photo?.imageId;
    const getImage = (id: string) => (src && id === imageId ? src : null);
    const { canvas } = renderPageToCanvas(zine, p, plan.pageWidthMm * k, {
      target: 'print',
      getImage,
      test,
      rotate180: rotation.get(p) === 180,
    });
    const photo = Boolean(src);
    const bytes = await canvasToBytes(canvas, photo ? 'image/jpeg' : 'image/png', PRINT.jpegQuality);
    embedded.set(p, photo ? await doc.embedJpg(bytes) : await doc.embedPng(bytes));
    canvas.width = 0;
    canvas.height = 0;
    try {
      (src?.img as ImageBitmap | undefined)?.close?.();
    } catch {
      // ignore
    }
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
    sheets: plan.sides.length / (plan.format === 'mini' ? 1 : 2),
    sides: plan.sides.length,
  };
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
