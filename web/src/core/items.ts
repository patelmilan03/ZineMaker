// Extra text and photo items that can go on ANY page, on top of whatever the
// page role already draws (#93). Pure, ported line for line to Dart.
//
// Box fields are fractions of the page width/height, so an item carries over
// to another paper size. The box is the on-page box; `rotation` only turns the
// content inside it (quarter turns, like the Instagram-story snap).

import type { TextSize, BlockAlign } from './config.ts';
import { pageMargin, type Box } from './layout.ts';

export type ItemRotation = 0 | 90 | 180 | 270;
export type ItemSlot = 'full' | 'top' | 'bottom' | 'left' | 'right';
export const ITEM_SLOTS: readonly ItemSlot[] = ['full', 'top', 'bottom', 'left', 'right'];
/** Smallest side of an item, as a fraction of the page side. */
export const ITEM_MIN = 0.08;

export interface ItemPhoto {
  imageId: string;
  mode: 'fill' | 'fit';
  zoom: number;
  quarter: number;
  fine: number;
  panX: number;
  panY: number;
}

export interface PageItem {
  id: string;
  kind: 'text' | 'photo';
  x: number;
  y: number;
  w: number;
  h: number;
  rotation: ItemRotation;
  slot?: ItemSlot; // the preset it sits in; missing = placed freely
  text?: string;
  size?: TextSize;
  align?: BlockAlign;
  photo?: ItemPhoto | null; // null or missing = empty photo slot
}

type Frac = Pick<PageItem, 'x' | 'y' | 'w' | 'h'>;

const clamp = (v: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, v));

/** A preset box inside the page's safe margin. */
export function slotFrac(slot: ItemSlot, pageW: number, pageH: number): Frac {
  const m = pageMargin(pageW);
  const gap = m / 2;
  const W = pageW - 2 * m;
  const H = pageH - 2 * m;
  const halfW = (W - gap) / 2;
  const halfH = (H - gap) / 2;
  const mm: Record<ItemSlot, Box> = {
    full: { x: m, y: m, w: W, h: H },
    top: { x: m, y: m, w: W, h: halfH },
    bottom: { x: m, y: m + halfH + gap, w: W, h: halfH },
    left: { x: m, y: m, w: halfW, h: H },
    right: { x: m + halfW + gap, y: m, w: halfW, h: H },
  };
  const b = mm[slot];
  return { x: b.x / pageW, y: b.y / pageH, w: b.w / pageW, h: b.h / pageH };
}

/** Where a newly added free item lands: centred. */
export function freeFrac(kind: PageItem['kind']): Frac {
  return kind === 'text' ? { x: 0.15, y: 0.4, w: 0.7, h: 0.2 } : { x: 0.2, y: 0.25, w: 0.6, h: 0.5 };
}

export function itemBox(item: Frac, pageW: number, pageH: number): Box {
  return { x: item.x * pageW, y: item.y * pageH, w: item.w * pageW, h: item.h * pageH };
}

/** The content box, centred on the item's centre, before rotation. */
export function contentBox(item: PageItem, pageW: number, pageH: number): Box {
  const b = itemBox(item, pageW, pageH);
  const turned = item.rotation % 180 !== 0;
  const w = turned ? b.h : b.w;
  const h = turned ? b.w : b.h;
  return { x: -w / 2, y: -h / 2, w, h };
}

/** Move by fractions of the page; an item may hang off the edge but its centre stays on the page. */
export function moveFrac(item: Frac, dx: number, dy: number): Frac {
  return {
    x: clamp(item.x + dx, -item.w / 2, 1 - item.w / 2),
    y: clamp(item.y + dy, -item.h / 2, 1 - item.h / 2),
    w: item.w,
    h: item.h,
  };
}

/** Resize from the bottom-right corner. */
export function resizeFrac(item: Frac, dw: number, dh: number): Frac {
  return { x: item.x, y: item.y, w: clamp(item.w + dw, ITEM_MIN, 1), h: clamp(item.h + dh, ITEM_MIN, 1) };
}

export function nextRotation(r: ItemRotation): ItemRotation {
  return ((r + 90) % 360) as ItemRotation;
}

/** The topmost item under a point given as page fractions, or null. */
export function itemAt(items: readonly PageItem[] | undefined, fx: number, fy: number): PageItem | null {
  if (!items) return null;
  for (let i = items.length - 1; i >= 0; i--) {
    const it = items[i]!;
    if (fx >= it.x && fx <= it.x + it.w && fy >= it.y && fy <= it.y + it.h) return it;
  }
  return null;
}
