// The front page's 3D desk: loads the scene and gives it real zine pages drawn
// by the app's own page engine. Loaded on demand, because it brings three.js
// with it. The scroll is in opening.ts.
import { Desk, type DeskArt } from './desk.js';
import { artCanvas, artImage, readyArt, STARTERS, startWith } from '../art/zines.ts';
import { createZine, pageImageIds, zinePageSize, type Zine } from '../core/model.ts';
import { impose, type Side } from '../core/imposition.ts';
import { drawPage } from '../render/render.ts';
import { FONTS, INK_COLOR, type FontId } from '../core/config.ts';
import type { PageItem } from '../core/items.ts';
import { ensureFonts } from '../render/fonts.ts';
import { peekPreview, preloadPreviews } from '../images/images.ts';

const mini = (name: string): Zine => createZine({ format: 'mini', pageCount: 8, paper: 'a4', name });
// The site's own drawings, or a photo from the visitor's library.
const printed = { target: 'print', getImage: (id: string) => artImage(id) ?? peekPreview(id) } as const;

/**
 * The words on the front page's own zine, as parts of the page's width. The
 * app's sizes are for reading in the hand; on the desk they would be specks.
 */
const LABEL_SIZE: Record<FontId, number> = { sans: 0.09, mono: 0.078, serif: 0.1, hand: 0.115, display: 0.136, condensed: 0.126 };

function drawLabel(ctx: CanvasRenderingContext2D, item: PageItem, w: number, h: number): void {
  const font = item.font ?? 'mono';
  const size = LABEL_SIZE[font] * w;
  const middle = item.align === 'center';
  ctx.font = `${font === 'display' || font === 'condensed' ? FONTS[font].bold : FONTS[font].regular} ${size}px "${FONTS[font].family}"`;
  ctx.fillStyle = INK_COLOR;
  ctx.textAlign = middle ? 'center' : 'left';
  ctx.textBaseline = 'alphabetic';
  const lines: string[] = [];
  for (const word of (item.text ?? '').split(' ')) {
    const longer = lines.length ? `${lines[lines.length - 1]} ${word}` : word;
    if (lines.length && ctx.measureText(longer).width <= item.w * w) lines[lines.length - 1] = longer;
    else lines.push(word);
  }
  lines.forEach((line, i) => ctx.fillText(line, (middle ? item.x + item.w / 2 : item.x) * w, item.y * h + size * (0.95 + i * 1.12)));
}

/** One page of a zine. On the front page's own zine the words are drawn larger. */
function page(ctx: CanvasRenderingContext2D, zine: Zine, number: number, k: number, w: number, h: number): void {
  if (zine !== star) return void drawPage(ctx, zine, number, { ...printed, k });
  const { items, ...bare } = zine.pages[number - 1]!;
  const pages = zine.pages.map((p, i) => (i === number - 1 ? bare : p));
  drawPage(ctx, { ...zine, pages }, number, { ...printed, k });
  for (const item of items ?? []) drawLabel(ctx, item, w, h);
}

/** The scene folds with the back cover at the bottom left; the app prints the same ring of pages two places along. */
const placed = (number: number): number => ((number + 1) % 8) + 1;

let star: Zine | null = null; // the front page's own zine

const art: DeskArt = {
  version: 1,
  drawPage(ctx, zine, index, x, y, w, h) {
    const size = zinePageSize(zine);
    ctx.save();
    ctx.beginPath();
    ctx.rect(x, y, w, h);
    ctx.clip();
    ctx.translate(x, y);
    ctx.scale(1, h / (size.heightMm * (w / size.widthMm)));
    page(ctx, zine, index + 1, w / size.widthMm, w, size.heightMm * (w / size.widthMm));
    ctx.restore();
  },
  drawSide(ctx, zine, side, w, h) {
    const sheet = impose(zine.format, zine.pageCount, zine.paper);
    const k = w / sheet.sheetWidthMm;
    ctx.fillStyle = '#fff';
    ctx.fillRect(0, 0, w, h);
    for (const cell of (side as Side).cells) {
      ctx.save();
      ctx.translate((cell.xMm + cell.widthMm / 2) * k, (cell.yMm + cell.heightMm / 2) * k);
      ctx.rotate((cell.rotation * Math.PI) / 180);
      ctx.translate((-cell.widthMm / 2) * k, (-cell.heightMm / 2) * k);
      page(ctx, zine, placed(cell.page), k, cell.widthMm * k, cell.heightMm * k);
      ctx.restore();
    }
  },
  sides: (zine) => impose(zine.format, zine.pageCount, zine.paper).sides,
  samples: () => STARTERS.map((s) => startWith(mini(s.title), s)),
  ready: async (zine) => {
    await readyArt(zine.pages);
    await preloadPreviews(zine.pages.flatMap(pageImageIds).filter((id) => !artImage(id)));
  },
  generate: artCanvas,
};

export interface SceneOptions {
  caps: HTMLElement;
  end: HTMLElement;
  zine: () => Zine;
  mine: Zine[];
  mat: { day: string; night: string; fill?: string; ink?: string };
  night: boolean;
  open: (id: string) => void;
  wake: () => void;
  onReady: () => void;
  onFail: () => void;
}

/** Builds the desk inside `box`. Nothing shows until its show() is called. */
export async function makeDesk(box: HTMLElement, o: SceneOptions): Promise<Desk> {
  // The starters' covers lie on the desk from the start, whoever's zines gather at the end.
  await Promise.all([ensureFonts(), readyArt(art.samples().map((z) => z.pages[0]!))]);
  star = o.zine();
  return new Desk(box, { ...o, A: art, zine: star, pause: () => new Promise((r) => setTimeout(r, 0)) });
}
