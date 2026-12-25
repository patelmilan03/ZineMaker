// Extra text and photo items that can go on ANY page, on top of whatever the
// page role already draws (#93). Pure, ported line for line to Dart.
//
// Box fields are fractions of the page width/height, so an item carries over
// to another paper size. The box is the on-page box; `rotation` only turns the
// content inside it (quarter turns, like the Instagram-story snap).

import type { TextSize, BlockAlign, FontId } from './config.ts';
import { pageMargin, BIG_HEIGHT, SMALL_WIDTH, type Box, type PhotoLayout } from './layout.ts';
import type { LookSettings } from './looks.ts';

export type ItemRotation = 0 | 90 | 180 | 270;
export type ItemSlot = 'full' | 'top' | 'bottom' | 'left' | 'right' | 'small' | 'topRight' | 'bottomLeft' | 'bottomRight';
/** The places offered for any added box; the others belong to a photo layout. */
export const ITEM_SLOTS: readonly ItemSlot[] = ['full', 'top', 'bottom', 'left', 'right'];
/** Where the photos after the page's own go in each photo layout. */
export const LAYOUT_SLOTS: Readonly<Record<PhotoLayout, readonly ItemSlot[]>> = {
  sideBySide: ['right'],
  stacked: ['bottom'],
  bigSmall: ['small'],
  four: ['topRight', 'bottomLeft', 'bottomRight'],
};
/** Smallest side of an item, as a fraction of the page side. */
export const ITEM_MIN = 0.08;

/** Ink colours for added text; the first is the zine's usual ink. */
export type ItemColor = 'ink' | 'white' | 'red' | 'blue' | 'green' | 'sepia';
export const ITEM_COLORS: Readonly<Record<ItemColor, { label: string; hex: string }>> = {
  ink: { label: 'Black', hex: '#1d1c22' },
  white: { label: 'White', hex: '#ffffff' },
  red: { label: 'Red', hex: '#c0392b' },
  blue: { label: 'Blue', hex: '#2f5fa8' },
  green: { label: 'Green', hex: '#2f7d54' },
  sepia: { label: 'Sepia', hex: '#8a5a2b' },
};
export const ITEM_COLOR_IDS: readonly ItemColor[] = ['ink', 'white', 'red', 'blue', 'green', 'sepia'];
export const itemColorHex = (c: ItemColor | undefined): string => ITEM_COLORS[c ?? 'ink'].hex;

export interface ItemPhoto extends LookSettings {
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
  font?: FontId; // text font; missing = the usual typewriter font
  color?: ItemColor; // text colour; missing = ink
  /** True when the item may run past the page edge; missing = kept inside the page. */
  unbound?: true;
  photo?: ItemPhoto | null; // null or missing = empty photo slot
  /** A photo the page's layout has no place for: kept but not shown, until a layout with more places is picked. */
  parked?: true;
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
    small: { x: m + W * (1 - SMALL_WIDTH), y: m + (H - gap) * BIG_HEIGHT + gap, w: W * SMALL_WIDTH, h: (H - gap) * (1 - BIG_HEIGHT) },
    topRight: { x: m + halfW + gap, y: m, w: halfW, h: halfH },
    bottomLeft: { x: m, y: m + halfH + gap, w: halfW, h: halfH },
    bottomRight: { x: m + halfW + gap, y: m + halfH + gap, w: halfW, h: halfH },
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

/**
 * Move by fractions of the page. Kept inside the page, or (inside = false) an
 * item may hang off the edge as long as its centre stays on the page.
 */
export function moveFrac(item: Frac, dx: number, dy: number, inside = false): Frac {
  return {
    x: inside ? clamp(item.x + dx, 0, 1 - item.w) : clamp(item.x + dx, -item.w / 2, 1 - item.w / 2),
    y: inside ? clamp(item.y + dy, 0, 1 - item.h) : clamp(item.y + dy, -item.h / 2, 1 - item.h / 2),
    w: item.w,
    h: item.h,
  };
}

/**
 * Snap a dragged box to the page centre when its own centre is within the
 * tolerance (fractions of the page). `vertical` / `horizontal` say which guide
 * line to show.
 */
export function snapToCentre(item: Frac, tolX: number, tolY: number): { frac: Frac; vertical: boolean; horizontal: boolean } {
  const vertical = Math.abs(item.x + item.w / 2 - 0.5) <= tolX;
  const horizontal = Math.abs(item.y + item.h / 2 - 0.5) <= tolY;
  return {
    frac: { x: vertical ? (1 - item.w) / 2 : item.x, y: horizontal ? (1 - item.h) / 2 : item.y, w: item.w, h: item.h },
    vertical,
    horizontal,
  };
}

/** Resize from the bottom-right corner; inside stops at the page edge. */
export function resizeFrac(item: Frac, dw: number, dh: number, inside = false): Frac {
  const maxW = inside ? Math.max(ITEM_MIN, 1 - item.x) : 1;
  const maxH = inside ? Math.max(ITEM_MIN, 1 - item.y) : 1;
  return { x: item.x, y: item.y, w: clamp(item.w + dw, ITEM_MIN, maxW), h: clamp(item.h + dh, ITEM_MIN, maxH) };
}

/** Pull a box that hangs off the page back inside it, shrinking it if it is bigger than the page. */
export function fitInside(item: Frac): Frac {
  const w = clamp(item.w, ITEM_MIN, 1);
  const h = clamp(item.h, ITEM_MIN, 1);
  return { x: clamp(item.x, 0, 1 - w), y: clamp(item.y, 0, 1 - h), w, h };
}

export function nextRotation(r: ItemRotation): ItemRotation {
  return ((r + 90) % 360) as ItemRotation;
}

/** The topmost item under a point given as page fractions, or null. */
export function itemAt(items: readonly PageItem[] | undefined, fx: number, fy: number): PageItem | null {
  if (!items) return null;
  for (let i = items.length - 1; i >= 0; i--) {
    const it = items[i]!;
    if (!it.parked && fx >= it.x && fx <= it.x + it.w && fy >= it.y && fy <= it.y + it.h) return it;
  }
  return null;
}
