// Draws one zine page onto a 2D canvas. Ported from the demo's render.js (M3).
// The same function paints the editor, thumbnails, the 3D preview and the
// 300 DPI export, so the printed page matches the screen (D2c).
//
// One change from the demo: text is measured with courierMeasureEm (D11e)
// instead of canvas measureText. With Courier Prime loaded both give exactly
// 1228/2048 em per character, so line breaks are the same as the demo's.

import {
  TYPE,
  PAPER_COLOR,
  INK_COLOR,
  BACKGROUND,
  FONTS,
  DEFAULT_FONT,
  ITALIC_SKEW,
  UNDERLINE,
  type BackgroundSettings,
  type BlockAlign,
  type FontId,
} from '../core/config.ts';
import {
  pageBoxes,
  resolvePhoto,
  captionSizePt,
  fullTextRangePt,
  titleRangePt,
  backSizePt,
  type Box,
  type PageRole,
  type ResolvedPhoto,
} from '../core/layout.ts';
import { contentBox, itemBox, itemColorHex, type PageItem } from '../core/items.ts';
import { fitRichText, layoutRichAt, lineRuns, type RichTextLayout } from '../core/textfit.ts';
import { normalizeMarks, styledCharEm, fontOf, type Mark, type TextField } from '../core/richtext.ts';
import { pageRole, zinePageSize, pageBackground, pageFullBleed, boxOptsOf, titleStyleOf, type Page, type Photo, type Zine } from '../core/model.ts';
import { drawSticker, drawStroke, lookImage } from './decor.ts';
import { FONT_STACK } from './fonts.ts';

export type RenderTarget = 'screen' | 'thumb' | 'print';

/** A decoded photo: the drawable plus the ORIGINAL pixel size (for the maths). */
export interface ImageSource {
  img: CanvasImageSource;
  w: number;
  h: number;
}

export interface PageTextLayout extends RichTextLayout {
  box: Box;
  bold: boolean; // the block's base weight (cover titles are bold)
  align: BlockAlign;
  valign: 'top' | 'middle' | 'bottom';
  text: string; // the block's text (marks index into it)
  font: FontId;
  marks: Mark[];
  /** Courier Prime, no marks, usual alignment: drawn line by line as before. */
  plain: boolean;
  /** The white label behind a cover title. */
  label?: Box;
}

export interface DrawOptions {
  k: number; // px per mm
  target?: RenderTarget;
  getImage?: (imageId: string) => ImageSource | null;
  test?: boolean; // draw the fold-check page instead of content
}

export interface DrawInfo {
  role: PageRole;
  photo: ResolvedPhoto | null;
  text: PageTextLayout | null;
  missingImage: boolean;
}

// ---------------------------------------------------------------- text layout
type BlockSpec = { text: string; field: TextField; box: Box; bold: boolean; align: BlockAlign; valign: PageTextLayout['valign'] };

function finish(spec: BlockSpec, page: Page, t: RichTextLayout): PageTextLayout {
  const style = page.textStyle;
  const font = fontOf(style);
  const marks = normalizeMarks(spec.text, style?.marks?.[spec.field]);
  const align = style?.align ?? spec.align;
  const plain = font === DEFAULT_FONT && marks.length === 0 && align === spec.align;
  return { ...t, box: spec.box, bold: spec.bold, align, valign: spec.valign, text: spec.text, font, marks, plain };
}

function measureFor(spec: BlockSpec, page: Page) {
  const marks = normalizeMarks(spec.text, page.textStyle?.marks?.[spec.field]);
  return styledCharEm(fontOf(page.textStyle), spec.bold, marks);
}

/** A cover title on a white label near the bottom of a full-page photo. */
function labelTitle(page: Page, W: number, H: number): PageTextLayout {
  const m = W * 0.07;
  const spec: BlockSpec = { text: page.title, field: 'title', box: { x: m, y: 0, w: W * 0.78, h: H * 0.34 }, bold: true, align: 'left', valign: 'middle' };
  const r = titleRangePt(W, true);
  const t = finish(spec, page, fitRichText(spec.text, spec.box, r.min, r.max, 1.12, measureFor(spec, page), TYPE.label.maxLines));
  const pad = t.sizeMm * 0.32;
  const h = Math.min(t.heightMm, spec.box.h);
  const y = H - m - pad - h;
  return { ...t, box: { x: m + pad, y, w: spec.box.w, h }, label: { x: m, y: y - pad, w: spec.box.w + 2 * pad, h: h + 2 * pad } };
}

/**
 * Text layout for a page, in mm. Used both to draw and by the editor to
 * decide whether more typing still fits.
 */
export function pageTextLayout(zine: Zine, pageNumber: number, overrides: Partial<Page> = {}): PageTextLayout | null {
  const page: Page = { ...zine.pages[pageNumber - 1]!, ...overrides };
  const role = pageRole(zine, pageNumber);
  const { widthMm: W, heightMm: H } = zinePageSize(zine);
  const boxes = pageBoxes(role, W, H, pageFullBleed(zine, pageNumber), boxOptsOf(zine, pageNumber));
  const lh = TYPE.lineHeight;
  if (role === 'cover') {
    if (!page.title) return null;
    if (pageFullBleed(zine, pageNumber) && titleStyleOf(zine) === 'label') return labelTitle(page, W, H);
    const spec: BlockSpec = { text: page.title, field: 'title', box: boxes.title!, bold: true, align: 'left', valign: 'middle' };
    const r = titleRangePt(W);
    return finish(spec, page, fitRichText(spec.text, spec.box, r.min, r.max, 1.12, measureFor(spec, page), TYPE.title.maxLines));
  }
  if (role === 'text') {
    if (page.textMode === 'caption' && page.caption) {
      const spec: BlockSpec = { text: page.caption, field: 'caption', box: boxes.caption!, bold: false, align: 'left', valign: 'bottom' };
      return finish(spec, page, layoutRichAt(spec.text, spec.box, captionSizePt(W), lh, measureFor(spec, page)));
    }
    if (page.textMode === 'full' && page.body) {
      const spec: BlockSpec = { text: page.body, field: 'body', box: boxes.full!, bold: false, align: 'left', valign: 'top' };
      const r = fullTextRangePt(W, page.textSize);
      return finish(spec, page, fitRichText(spec.text, spec.box, r.min, r.max, lh, measureFor(spec, page)));
    }
    return null;
  }
  if (role === 'back') {
    if (page.backMode !== 'text' || !page.backText) return null;
    const spec: BlockSpec = { text: page.backText, field: 'backText', box: boxes.back!, bold: false, align: 'center', valign: 'middle' };
    return finish(spec, page, layoutRichAt(spec.text, spec.box, backSizePt(W), lh, measureFor(spec, page)));
  }
  return null;
}

function fontCss(font: FontId, bold: boolean, sizePx: number): string {
  const f = FONTS[font];
  return `${bold ? f.bold : f.regular} ${sizePx}px "${f.family}", ${FONT_STACK}`;
}

/** Hollow white lettering: only the outline is drawn, so the photo shows through. */
const OUTLINE_EM = 0.045;

function drawTextLayout(ctx: CanvasRenderingContext2D, t: PageTextLayout, k: number, color: string, outline = false): void {
  const { box } = t;
  const paint = (text: string, x: number, y: number) => {
    if (outline) {
      ctx.lineJoin = 'round';
      ctx.lineWidth = Math.max(t.sizeMm * k * OUTLINE_EM, 1);
      ctx.strokeStyle = color;
      ctx.strokeText(text, x, y);
    } else ctx.fillText(text, x, y);
  };
  let top = box.y;
  if (t.valign === 'bottom') top = box.y + box.h - t.heightMm;
  if (t.valign === 'middle') top = box.y + (box.h - t.heightMm) / 2;
  ctx.save();
  ctx.beginPath();
  ctx.rect(box.x * k, (box.y - t.sizeMm) * k, box.w * k, (box.h + 2 * t.sizeMm) * k);
  ctx.clip();
  ctx.fillStyle = color;
  ctx.textBaseline = 'alphabetic';
  if (t.plain) {
    // Unstyled Courier Prime: exactly the original drawing.
    ctx.font = `${t.bold ? 700 : 400} ${t.sizeMm * k}px ${FONT_STACK}`;
    ctx.textAlign = t.align === 'center' ? 'center' : 'left';
    const x = t.align === 'center' ? box.x + box.w / 2 : box.x;
    t.lines.forEach((line, i) => {
      const baseline = top + i * t.lineMm + t.lineMm / 2 + t.sizeMm * 0.3;
      paint(line, x * k, baseline * k);
    });
    ctx.restore();
    return;
  }
  ctx.textAlign = 'left';
  if ('fontKerning' in ctx) ctx.fontKerning = 'none';
  const charEm = styledCharEm(t.font, t.bold, t.marks);
  t.rich.forEach((line, i) => {
    const baseline = top + i * t.lineMm + t.lineMm / 2 + t.sizeMm * 0.3;
    for (const run of lineRuns(t.text, line, { align: t.align, x: box.x, w: box.w, sizeMm: t.sizeMm, charEm, marks: t.marks, baseBold: t.bold })) {
      const x = run.x * k;
      const y = baseline * k;
      ctx.font = fontCss(t.font, run.bold, t.sizeMm * k);
      if (run.italic) {
        ctx.save();
        ctx.translate(x, y);
        ctx.transform(1, 0, -ITALIC_SKEW, 1, 0, 0);
        paint(run.text, 0, 0);
        ctx.restore();
      } else {
        paint(run.text, x, y);
      }
      if (run.underline) {
        const ux = x;
        const uy = (baseline + UNDERLINE.offsetEm * t.sizeMm) * k;
        const uh = Math.max(UNDERLINE.thicknessEm * t.sizeMm * k, 0.5);
        if (outline) {
          ctx.lineWidth = Math.max(uh * 0.4, 1);
          ctx.strokeRect(ux, uy, run.w * k, uh);
        } else ctx.fillRect(ux, uy, run.w * k, uh);
      }
    }
  });
  ctx.restore();
}

// ---------------------------------------------------------------- backgrounds
/**
 * Square grid or dot grid across the whole page, centred so the margins
 * are even. Line and dot sizes are real millimetres; on screen they are
 * kept at least about one device pixel so they stay visible.
 */
export function drawBackground(
  ctx: CanvasRenderingContext2D,
  bg: BackgroundSettings | null,
  W: number,
  H: number,
  k: number,
  target: RenderTarget,
): void {
  if (!bg || bg.pattern === 'none') return;
  const s = bg.spacingMm;
  if (!(s > 0) || s * k < 2.5) return; // too dense to read at this size
  const color = BACKGROUND.colors[bg.color]?.hex || BACKGROUND.colors.grey.hex;
  const nx = Math.floor(W / s + 1e-6);
  const ny = Math.floor(H / s + 1e-6);
  const x0 = (W - nx * s) / 2;
  const y0 = (H - ny * s) / 2;
  const screen = target !== 'print';
  ctx.save();
  // Fade very dense grids (tiny thumbnails) so they read as texture, not a mesh.
  const density = Math.min(1, Math.max(0.35, (s * k - 2.5) / 6));
  ctx.globalAlpha = Math.max(0, Math.min(1, bg.opacity)) * density;
  ctx.fillStyle = color;
  ctx.strokeStyle = color;
  ctx.beginPath();
  if (bg.pattern === 'squares') {
    const lw = screen ? Math.max(BACKGROUND.lineMm * k, 0.75) : BACKGROUND.lineMm * k;
    ctx.lineWidth = lw;
    const snap = (v: number) => (screen && lw < 1.5 ? Math.round(v) + 0.5 : v);
    for (let i = 0; i <= nx; i++) {
      const x = snap((x0 + i * s) * k);
      ctx.moveTo(x, 0);
      ctx.lineTo(x, H * k);
    }
    for (let j = 0; j <= ny; j++) {
      const y = snap((y0 + j * s) * k);
      ctx.moveTo(0, y);
      ctx.lineTo(W * k, y);
    }
    ctx.stroke();
  } else if (bg.pattern === 'dots') {
    const r = screen ? Math.max((BACKGROUND.dotMm / 2) * k, 0.75) : (BACKGROUND.dotMm / 2) * k;
    for (let i = 0; i <= nx; i++) {
      for (let j = 0; j <= ny; j++) {
        const x = (x0 + i * s) * k;
        const y = (y0 + j * s) * k;
        ctx.moveTo(x + r, y);
        ctx.arc(x, y, r, 0, Math.PI * 2);
      }
    }
    ctx.fill();
  }
  ctx.restore();
}

// ---------------------------------------------------------------- photos
function drawPhoto(
  ctx: CanvasRenderingContext2D,
  slot: Box,
  photo: Photo,
  src: ImageSource,
  k: number,
  matColor: string | null = null,
): ResolvedPhoto {
  const r = resolvePhoto(slot, photo, src.w, src.h);
  if (matColor) {
    // Plain border: clear the grid in a band around the photo as it appears.
    const b = Math.max(r.clip.x - slot.x, 0.5);
    ctx.save();
    ctx.beginPath();
    ctx.rect(slot.x * k, slot.y * k, slot.w * k, slot.h * k);
    ctx.clip();
    ctx.translate(r.cx * k, r.cy * k);
    ctx.rotate(r.angle);
    const mw = (src.w * r.scale + 2 * b) * k;
    const mh = (src.h * r.scale + 2 * b) * k;
    ctx.fillStyle = matColor;
    ctx.fillRect(-mw / 2, -mh / 2, mw, mh);
    ctx.restore();
    // Zoomed past the frame, the photo overflows its box, so this band
    // already covers the whole slot and leaves a plain border round the box.
  }
  ctx.save();
  ctx.beginPath();
  ctx.rect(r.clip.x * k, r.clip.y * k, r.clip.w * k, r.clip.h * k);
  ctx.clip();
  ctx.translate(r.cx * k, r.cy * k);
  ctx.rotate(r.angle);
  const dw = src.w * r.scale * k;
  const dh = src.h * r.scale * k;
  ctx.imageSmoothingEnabled = true;
  ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(lookImage(src.img, photo), -dw / 2, -dh / 2, dw, dh);
  ctx.restore();
  return r;
}

function drawEmptySlot(ctx: CanvasRenderingContext2D, slot: Box, k: number, target: RenderTarget): void {
  ctx.save();
  ctx.fillStyle = '#ecebf1';
  ctx.fillRect(slot.x * k, slot.y * k, slot.w * k, slot.h * k);
  const lw = Math.max(1, slot.w * k * 0.006);
  ctx.strokeStyle = '#b9b6c8';
  ctx.lineWidth = lw;
  ctx.setLineDash([lw * 5, lw * 4]);
  ctx.strokeRect(slot.x * k + lw, slot.y * k + lw, slot.w * k - 2 * lw, slot.h * k - 2 * lw);
  ctx.setLineDash([]);
  // Simple picture glyph: frame, sun, hill.
  const s = Math.min(slot.w, slot.h) * k * 0.16;
  const cx = (slot.x + slot.w / 2) * k;
  const cy = (slot.y + slot.h / 2) * k - (target === 'screen' ? s * 0.35 : 0);
  ctx.strokeStyle = '#7d7a90';
  ctx.lineWidth = Math.max(1, s * 0.08);
  ctx.lineJoin = 'round';
  ctx.strokeRect(cx - s, cy - s * 0.75, s * 2, s * 1.5);
  ctx.beginPath();
  ctx.arc(cx + s * 0.45, cy - s * 0.25, s * 0.18, 0, Math.PI * 2);
  ctx.stroke();
  ctx.beginPath();
  ctx.moveTo(cx - s, cy + s * 0.55);
  ctx.lineTo(cx - s * 0.3, cy - s * 0.05);
  ctx.lineTo(cx + s * 0.2, cy + s * 0.4);
  ctx.lineTo(cx + s * 0.5, cy + s * 0.15);
  ctx.lineTo(cx + s, cy + s * 0.55);
  ctx.stroke();
  if (target === 'screen') {
    // Nunito is self-hosted in M5; until then the system sans-serif is used.
    ctx.fillStyle = '#5d5b6e';
    ctx.font = `700 ${Math.max(11, s * 0.42)}px Nunito, system-ui, sans-serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('Add photo', cx, cy + s * 1.25);
  }
  ctx.restore();
}

function drawHint(
  ctx: CanvasRenderingContext2D,
  text: string,
  box: Box,
  k: number,
  align: CanvasTextAlign = 'left',
  valign: 'top' | 'middle' | 'bottom' = 'top',
): void {
  ctx.save();
  ctx.fillStyle = '#a9a6b8';
  const size = Math.max(10, Math.min(box.w * k * 0.075, 16));
  ctx.font = `400 ${size}px ${FONT_STACK}`;
  ctx.textAlign = align;
  ctx.textBaseline = valign === 'bottom' ? 'bottom' : valign === 'middle' ? 'middle' : 'top';
  const x = align === 'center' ? (box.x + box.w / 2) * k : box.x * k;
  const y = valign === 'bottom' ? (box.y + box.h) * k : valign === 'middle' ? (box.y + box.h / 2) * k : box.y * k;
  ctx.fillText(text, x, y);
  ctx.restore();
}

// ---------------------------------------------------------------- added items
/** Text layout for an added text item, in the item's own (unrotated) frame. */
function itemTextLayout(item: PageItem, box: Box, pageW: number): PageTextLayout | null {
  const text = item.text ?? '';
  if (!text) return null;
  const range = fullTextRangePt(pageW, item.size);
  const align = item.align ?? 'center';
  const font = item.font ?? DEFAULT_FONT;
  const t = fitRichText(text, box, range.min, range.max, TYPE.lineHeight, styledCharEm(font, false, []));
  return { ...t, box, bold: false, align, valign: 'middle', text, font, marks: [], plain: font === DEFAULT_FONT && (align === 'left' || align === 'center') };
}

function drawItem(ctx: CanvasRenderingContext2D, item: PageItem, W: number, H: number, k: number, opts: DrawOptions): void {
  const target = opts.target ?? 'screen';
  if (item.parked) return;
  const b = itemBox(item, W, H);
  const box = contentBox(item, W, H);
  ctx.save();
  ctx.translate((b.x + b.w / 2) * k, (b.y + b.h / 2) * k);
  ctx.rotate((item.rotation * Math.PI) / 180);
  if (item.kind === 'photo') {
    const src = item.photo ? opts.getImage?.(item.photo.imageId) : null;
    if (item.photo && src) drawPhoto(ctx, box, item.photo, src, k);
    else if (target !== 'print') drawEmptySlot(ctx, box, k, target);
  } else {
    const t = itemTextLayout(item, box, W);
    if (t) drawTextLayout(ctx, t, k, itemColorHex(item.color));
    else if (target === 'screen') drawHint(ctx, 'Your text…', box, k, 'center', 'middle');
  }
  ctx.restore();
}

// ---------------------------------------------------------------- test page
function drawTestPage(ctx: CanvasRenderingContext2D, zine: Zine, pageNumber: number, W: number, H: number, k: number): void {
  const role = pageRole(zine, pageNumber);
  ctx.save();
  ctx.strokeStyle = '#9a98a8';
  ctx.lineWidth = Math.max(1, 0.4 * k);
  ctx.strokeRect(3 * k, 3 * k, (W - 6) * k, (H - 6) * k);
  ctx.fillStyle = '#1d1c22';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.font = `700 ${W * 0.42 * k}px ${FONT_STACK}`;
  ctx.fillText(String(pageNumber), (W / 2) * k, H * 0.48 * k);
  const label =
    role === 'cover' ? 'FRONT COVER' : role === 'back' ? 'BACK COVER' : role === 'photo' ? 'photo page' : 'text page';
  ctx.font = `700 ${W * 0.075 * k}px ${FONT_STACK}`;
  ctx.fillText(label, (W / 2) * k, H * 0.74 * k);
  // "this way up" arrow
  const ax = (W / 2) * k;
  const ay = H * 0.12 * k;
  const as = W * 0.06 * k;
  ctx.beginPath();
  ctx.moveTo(ax, ay - as);
  ctx.lineTo(ax - as, ay + as * 0.2);
  ctx.lineTo(ax + as, ay + as * 0.2);
  ctx.closePath();
  ctx.fill();
  ctx.font = `400 ${W * 0.05 * k}px ${FONT_STACK}`;
  ctx.fillText('top', ax, ay + as * 0.95);
  ctx.restore();
}

// ---------------------------------------------------------------- main
/**
 * Draw page `pageNumber` (1-based) of `zine`.
 * Returns info the editor needs (resolved photo for the DPI badge, text fit).
 */
export function drawPage(ctx: CanvasRenderingContext2D, zine: Zine, pageNumber: number, opts: DrawOptions): DrawInfo {
  const { k, target = 'screen', getImage, test = false } = opts;
  const { widthMm: W, heightMm: H } = zinePageSize(zine);
  const page = zine.pages[pageNumber - 1]!;
  const role = pageRole(zine, pageNumber);
  const boxes = pageBoxes(role, W, H, pageFullBleed(zine, pageNumber), boxOptsOf(zine, pageNumber));
  const info: DrawInfo = { role, photo: null, text: null, missingImage: false };

  ctx.save();
  ctx.fillStyle = target === 'print' ? PAPER_COLOR.print : PAPER_COLOR.screen;
  ctx.fillRect(0, 0, W * k, H * k);

  if (test) {
    drawTestPage(ctx, zine, pageNumber, W, H, k);
    ctx.restore();
    return info;
  }

  const bg = pageBackground(zine, pageNumber);
  drawBackground(ctx, bg, W, H, k, target);

  if (boxes.photo) {
    const src = page.photo ? getImage?.(page.photo.imageId) : null;
    if (page.photo && src) {
      const plainMat = page.photo.mode === 'fit' && bg.pattern !== 'none' && bg.photoMat === 'plain';
      const matColor = plainMat ? (target === 'print' ? PAPER_COLOR.print : PAPER_COLOR.screen) : null;
      info.photo = drawPhoto(ctx, boxes.photo, page.photo, src, k, matColor);
    } else if (page.photo && !src) {
      info.missingImage = true;
      if (target !== 'print') {
        ctx.fillStyle = '#e4e2ec';
        ctx.fillRect(boxes.photo.x * k, boxes.photo.y * k, boxes.photo.w * k, boxes.photo.h * k);
      }
    } else if (target !== 'print') {
      drawEmptySlot(ctx, boxes.photo, k, target);
    }
  }

  const t = pageTextLayout(zine, pageNumber);
  info.text = t;
  const bleedTitle = role === 'cover' && pageFullBleed(zine, pageNumber);
  const titleStyle = titleStyleOf(zine);
  if (t?.label) {
    const { x, y, w, h } = t.label;
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(x * k, y * k, w * k, h * k);
    drawTextLayout(ctx, t, k, INK_COLOR);
  } else if (bleedTitle && t) {
    if (titleStyle !== 'none') drawTextLayout(ctx, t, k, zine.titleInk === 'black' ? INK_COLOR : '#ffffff', titleStyle === 'outline');
  } else if (t) drawTextLayout(ctx, t, k, INK_COLOR);
  else if (target === 'screen') {
    if (role === 'cover') drawHint(ctx, 'Title', boxes.title!, k, 'left', 'middle');
    if (role === 'text' && page.textMode === 'caption') drawHint(ctx, 'Caption…', boxes.caption!, k, 'left', 'bottom');
    if (role === 'text' && page.textMode === 'full') drawHint(ctx, 'Your text…', boxes.full!, k, 'left', 'top');
    if (role === 'text' && page.textMode === 'blank' && !page.items?.some((it) => !it.parked) && !page.stickers?.length && !page.drawing?.length) drawHint(ctx, 'Blank page', { x: 0, y: 0, w: W, h: H }, k, 'center', 'middle');
  }

  for (const item of page.items ?? []) drawItem(ctx, item, W, H, k, opts);
  for (const s of page.stickers ?? []) drawSticker(ctx, s, W, H, k);
  for (const s of page.drawing ?? []) drawStroke(ctx, s, W, H, k);

  ctx.restore();
  return info;
}

/** The photo under a full-page cover's title, small, as RGBA pixels; null while there is no photo to read. */
export function photoUnderTitle(zine: Zine, getImage: NonNullable<DrawOptions['getImage']>): Uint8ClampedArray | null {
  const { widthMm: W, heightMm: H } = zinePageSize(zine);
  const { photo: slot, title } = pageBoxes('cover', W, H, pageFullBleed(zine, 1));
  const photo = zine.pages[0]?.photo;
  const src = photo && getImage(photo.imageId);
  if (!photo || !src || !slot || !title) return null;
  const k = 48 / W;
  const c = document.createElement('canvas');
  c.width = Math.round(title.w * k);
  c.height = Math.max(1, Math.round(title.h * k));
  const ctx = c.getContext('2d', { willReadFrequently: true })!;
  ctx.fillStyle = PAPER_COLOR.print; // what shows through a transparent picture
  ctx.fillRect(0, 0, c.width, c.height);
  ctx.translate(-title.x * k, -title.y * k);
  drawPhoto(ctx, slot, photo, src, k);
  return ctx.getImageData(0, 0, c.width, c.height).data;
}

export interface RenderOptions extends Omit<DrawOptions, 'k'> {
  rotate180?: boolean;
}

/** Convenience: draw a page into a (new or given) canvas at a pixel width. */
export function renderPageToCanvas(
  zine: Zine,
  pageNumber: number,
  widthPx: number,
  opts: RenderOptions = {},
  canvas: HTMLCanvasElement | null = null,
): { canvas: HTMLCanvasElement; info: DrawInfo } {
  const { widthMm: W, heightMm: H } = zinePageSize(zine);
  const k = widthPx / W;
  const c = canvas || document.createElement('canvas');
  const cw = Math.max(1, Math.round(W * k));
  const ch = Math.max(1, Math.round(H * k));
  if (c.width !== cw) c.width = cw;
  if (c.height !== ch) c.height = ch;
  const ctx = c.getContext('2d')!;
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  if (opts.rotate180) {
    ctx.translate(cw, ch);
    ctx.rotate(Math.PI);
  }
  const info = drawPage(ctx, zine, pageNumber, { ...opts, k });
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  return { canvas: c, info };
}
