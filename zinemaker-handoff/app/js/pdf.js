// Print-ready PDF, built entirely in the browser with pdf-lib.
// Each zine page is rendered once at print DPI (the same renderer as the
// editor), then placed on the sheets the imposition module describes.

import { impose } from './imposition.js';
import { renderPageToCanvas, ensureFonts } from './render.js';
import { loadPrintSource, imageInfo } from './images.js';
import { resolvePhoto, pageBoxes, PT_PER_MM } from './layout.js';
import { pageRole, zinePageSize } from './model.js';
import { PRINT, APP } from './config.js';

// pdf-lib 1.17.1 ships with the app; the pinned CDN copy is a fallback.
const PDF_LIB_SOURCES = ['vendor/pdf-lib.min.js', 'https://cdnjs.cloudflare.com/ajax/libs/pdf-lib/1.17.1/pdf-lib.min.js'];
let libPromise = null;

function loadScript(src) {
  return new Promise((resolve, reject) => {
    const s = document.createElement('script');
    s.src = src;
    s.onload = () => (window.PDFLib ? resolve(window.PDFLib) : reject(new Error('PDF engine missing')));
    s.onerror = () => {
      s.remove();
      reject(new Error('load'));
    };
    document.head.appendChild(s);
  });
}

export function loadPdfLib() {
  if (window.PDFLib) return Promise.resolve(window.PDFLib);
  if (!libPromise) {
    libPromise = (async () => {
      for (const src of PDF_LIB_SOURCES) {
        try {
          return await loadScript(src);
        } catch {}
      }
      libPromise = null;
      throw new Error('Couldn’t load the PDF engine. Check your connection and try again.');
    })();
  }
  return libPromise;
}

export class ExportCancelled extends Error {}

const tick = () => new Promise((r) => setTimeout(r, 0));

function canvasToBytes(canvas, type, quality) {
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
async function printSourceFor(zine, pageNumber, k) {
  const page = zine.pages[pageNumber - 1];
  if (!page.photo) return null;
  const { widthMm: W, heightMm: H } = zinePageSize(zine);
  const slot = pageBoxes(pageRole(zine, pageNumber), W, H).photo;
  if (!slot) return null;
  const info = await imageInfo(page.photo.imageId);
  if (!info) return null;
  const r = resolvePhoto(slot, page.photo, info.w, info.h);
  return loadPrintSource(page.photo.imageId, info.w * r.scale * k, info.h * r.scale * k);
}

/**
 * Build the PDF. Options:
 *   test        large page numbers instead of content
 *   onProgress  (fraction 0..1, label)
 *   isCancelled () => boolean
 * Returns { blob, sheets, sides }.
 */
export async function buildPdf(zine, { test = false, onProgress, isCancelled } = {}) {
  onProgress?.(0, 'Loading the PDF engine…');
  const PDFLib = await loadPdfLib();
  await ensureFonts();
  const plan = impose(zine.format, zine.pageCount, zine.paper);
  const dpi = test ? PRINT.testSheetDpi : PRINT.dpi;
  const k = dpi / 25.4;
  const doc = await PDFLib.PDFDocument.create();
  doc.setTitle(test ? `${zine.name} (fold test)` : zine.name);
  doc.setCreator(APP.name);
  doc.setProducer(`${APP.name}, rendered on-device`);
  doc.setCreationDate(new Date());

  const rotation = new Map();
  plan.sides.forEach((s) => s.cells.forEach((c) => rotation.set(c.page, c.rotation)));

  const total = zine.pageCount + plan.sides.length;
  let done = 0;
  const embedded = new Map();

  for (let p = 1; p <= zine.pageCount; p++) {
    if (isCancelled?.()) throw new ExportCancelled();
    onProgress?.(done / total, `Rendering page ${p} of ${zine.pageCount}`);
    await tick();
    const src = test ? null : await printSourceFor(zine, p, k);
    const imageId = zine.pages[p - 1].photo?.imageId;
    const getImage = (id) => (src && id === imageId ? src : null);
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
      src?.img?.close?.();
    } catch {}
    done++;
  }

  const helv = test ? await doc.embedFont(PDFLib.StandardFonts.Helvetica) : null;
  const gray = PDFLib.rgb(PRINT.cutLine.gray, PRINT.cutLine.gray, PRINT.cutLine.gray);
  const sheetW = plan.sheetWidthMm * PT_PER_MM;
  const sheetH = plan.sheetHeightMm * PT_PER_MM;

  plan.sides.forEach((side) => {
    onProgress?.(done / total, 'Placing pages on sheets');
    const page = doc.addPage([sheetW, sheetH]);
    for (const cell of side.cells) {
      page.drawImage(embedded.get(cell.page), {
        x: cell.xMm * PT_PER_MM,
        y: sheetH - (cell.yMm + cell.heightMm) * PT_PER_MM,
        width: cell.widthMm * PT_PER_MM,
        height: cell.heightMm * PT_PER_MM,
      });
    }
    for (const m of side.marks) {
      if (m.kind !== 'cut') continue;
      page.drawLine({
        start: { x: m.x1Mm * PT_PER_MM, y: sheetH - m.y1Mm * PT_PER_MM },
        end: { x: m.x2Mm * PT_PER_MM, y: sheetH - m.y2Mm * PT_PER_MM },
        thickness: PRINT.cutLine.width,
        color: gray,
        dashArray: PRINT.cutLine.dash,
      });
    }
    if (test) {
      const label =
        plan.format === 'mini'
          ? 'Fold test · print one side · cut the dashed line'
          : `Fold test · sheet ${side.sheetIndex + 1} of ${plan.sides.length / 2} · ${side.side} side`;
      const size = 8;
      const w = helv.widthOfTextAtSize(label, size);
      page.drawText(label, { x: (sheetW - w) / 2, y: 7 * PT_PER_MM, size, font: helv, color: gray });
    }
    done++;
  });

  onProgress?.(0.98, 'Saving PDF…');
  await tick();
  const bytes = await doc.save();
  onProgress?.(1, 'Done');
  return {
    blob: new Blob([bytes], { type: 'application/pdf' }),
    sheets: plan.sides.length / (plan.format === 'mini' ? 1 : 2),
    sides: plan.sides.length,
  };
}

// ---------------------------------------------------------------- saving
let downloadsPromise = null;
function getDownloads() {
  if (!window.claude?.use) return Promise.resolve(undefined); // not inside Claude
  if (!downloadsPromise) {
    downloadsPromise = Promise.resolve(window.claude.use('downloads')).catch(() => null);
  }
  return downloadsPromise;
}

/** Warm up the capability once the app has started. */
export function prepareDownloads() {
  setTimeout(() => getDownloads(), 0);
}

const SAVE_MESSAGES = {
  declined: 'Save cancelled.',
  rate_limited: 'Another save is waiting. Try again in a moment.',
  too_large: 'This PDF is too large to save here.',
  host_unavailable: 'This app can’t save files here. Open ZineMaker in a browser or on a computer.',
  rejected_extension: 'PDF saving isn’t available here.',
  extension_not_enabled: 'PDF saving isn’t available here.',
};

/**
 * Hand a file to the viewer. Returns { ok, message }.
 * Inside Claude this goes through the downloads capability (the viewer
 * confirms); opened on its own, it falls back to a normal download link.
 */
export async function saveFile(blob, filename) {
  const api = await getDownloads();
  if (api === undefined) {
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 20000);
    return { ok: true, message: 'PDF saved.' };
  }
  if (!api) return { ok: false, message: 'Saving files isn’t available in this view.', unavailable: true };
  try {
    await api.save({ filename, data: blob });
    return { ok: true, message: 'PDF saved.' };
  } catch (err) {
    const code = err?.code || 'unavailable';
    return { ok: false, code, message: SAVE_MESSAGES[code] || 'Couldn’t save the PDF.' };
  }
}

export function pdfFilename(zine, test) {
  const base =
    (zine.name || 'zine')
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-+|-+$/g, '')
      .slice(0, 40) || 'zine';
  return `${base}${test ? '-fold-test' : ''}-${zine.paper}.pdf`;
}
