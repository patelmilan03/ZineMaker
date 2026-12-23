// A picture of one printed side: every page in its printing place, with page
// numbers and the cut. Used by Export and by the preview on New zine.
import { POSTER_PAGE, type Imposition, type Side } from '../core/imposition.ts';
import { posterSheetZine, type Zine } from '../core/model.ts';
import { renderPageToCanvas, type RenderTarget } from '../render/render.ts';
import type { ImageSource } from '../render/render.ts';

/** A token's value, for canvas drawing (CSS variables do not work there). */
function token(name: string): string {
  return getComputedStyle(document.documentElement).getPropertyValue(`--${name}`).trim();
}

export interface SideOptions {
  cssWidth: number;
  target: RenderTarget;
  getImage: (id: string) => ImageSource | null;
}

export function drawSide(zine: Zine, plan: Imposition, side: Side, { cssWidth, target, getImage }: SideOptions): HTMLCanvasElement {
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  const k = (cssWidth * dpr) / plan.sheetWidthMm;
  const c = document.createElement('canvas');
  c.width = Math.round(plan.sheetWidthMm * k);
  c.height = Math.round(plan.sheetHeightMm * k);
  c.style.width = `${cssWidth}px`;
  c.style.aspectRatio = `${plan.sheetWidthMm} / ${plan.sheetHeightMm}`;
  c.style.height = 'auto';
  const ctx = c.getContext('2d')!;
  ctx.fillStyle = '#fff';
  ctx.fillRect(0, 0, c.width, c.height);
  for (const cell of side.cells) {
    const poster = cell.page === POSTER_PAGE;
    const { canvas } = renderPageToCanvas(poster ? posterSheetZine(zine) : zine, poster ? 1 : cell.page, cell.widthMm * k, {
      target,
      getImage,
      rotate180: cell.rotation === 180,
    });
    ctx.drawImage(canvas, cell.xMm * k, cell.yMm * k, cell.widthMm * k, cell.heightMm * k);
    // light page edge so the fold positions are visible on screen
    ctx.strokeStyle = `${token('print-ink')}40`;
    ctx.lineWidth = 1;
    ctx.strokeRect(cell.xMm * k + 0.5, cell.yMm * k + 0.5, cell.widthMm * k - 1, cell.heightMm * k - 1);
    // page number tag
    const tag = poster ? 'Poster' : String(cell.page);
    const fs = Math.max(10, 12 * dpr);
    ctx.save();
    ctx.font = `700 ${fs}px "Anek Latin Variable", system-ui, sans-serif`;
    const tw = Math.max(fs * 1.6, ctx.measureText(tag).width + fs * 0.9);
    const tx = cell.xMm * k;
    const ty = cell.rotation === 180 ? (cell.yMm + cell.heightMm) * k - fs * 1.6 : cell.yMm * k;
    ctx.fillStyle = token('print-ink');
    ctx.fillRect(tx, ty, tw, fs * 1.6);
    ctx.fillStyle = '#fff';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(tag, tx + tw / 2, ty + fs * 0.86);
    ctx.restore();
  }
  for (const m of side.marks) {
    ctx.save();
    ctx.strokeStyle = token('cut-line');
    ctx.lineWidth = 2 * dpr;
    ctx.setLineDash([6 * dpr, 4 * dpr]);
    ctx.beginPath();
    ctx.moveTo(m.x1Mm * k, m.y1Mm * k);
    ctx.lineTo(m.x2Mm * k, m.y2Mm * k);
    ctx.stroke();
    ctx.restore();
  }
  return c;
}
