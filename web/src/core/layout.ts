// Page geometry and photo transform maths. Pure functions, millimetres.
// Ported from zinemaker-handoff/app/js/layout.js (M1).
// Shared by the editor, the 3D preview and the PDF export, so what you see
// is what prints. Ports to Dart unchanged.

import { TYPE, PHOTO, PRINT, TEXT_SIZE_SCALE, type TextSize } from './config.ts';

export const MM_PER_PT = 25.4 / 72;
export const PT_PER_MM = 72 / 25.4;

export interface Box {
  x: number;
  y: number;
  w: number;
  h: number;
}

export type PageRole = 'cover' | 'photo' | 'text' | 'back';

/** Several photos on one page. The page's own photo takes the first place; the others are page items in the remaining ones. */
export type PhotoLayout = 'sideBySide' | 'stacked' | 'bigSmall' | 'four';
/** Big and small: the big photo's share of the height, and the small one's share of the width. */
export const BIG_HEIGHT = 5 / 7;
export const SMALL_WIDTH = 9 / 16;
/** One photo running across two facing pages: which half of it this page shows. */
export type SpanSide = 'left' | 'right';
export interface BoxOptions {
  layout?: PhotoLayout;
  span?: SpanSide;
}

export interface PageBoxes {
  photo?: Box;
  title?: Box;
  full?: Box;
  caption?: Box;
  back?: Box;
}

export interface PhotoTransform {
  mode: 'fill' | 'fit';
  zoom?: number;
  quarter?: number;
  fine?: number;
  panX?: number;
  panY?: number;
}

export interface ResolvedPhoto {
  clip: Box;
  cx: number;
  cy: number;
  scale: number;
  angle: number;
  panX: number;
  panY: number;
  dpi: number;
}

export type DpiStatus = 'ok' | 'warn' | 'low';

const clamp = (v: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, v));

/** Outer safe margin for a page: home printers can't print to the edge. */
export function pageMargin(pageWmm: number): number {
  return clamp(pageWmm * 0.07, 4, 10);
}

/**
 * Boxes for every element a page role can hold, in mm from the page's
 * top-left corner.
 */
export function pageBoxes(role: PageRole, pageWmm: number, pageHmm: number, fullBleed = false, opts: BoxOptions = {}): PageBoxes {
  const W = pageWmm;
  const H = pageHmm;
  const m = pageMargin(W);
  const inset = m * 1.35;
  if (role === 'photo' && opts.span) {
    // One photo across both pages: the box is two pages wide; this page shows its half.
    const edge = fullBleed ? 0 : m;
    const w = 2 * W - 2 * edge;
    const h = H - 2 * edge;
    return { photo: { x: opts.span === 'left' ? edge : edge - W, y: edge, w, h } };
  }
  if (role === 'photo' && opts.layout) {
    const gap = m / 2;
    const iw = W - 2 * m;
    const ih = H - 2 * m;
    const w = opts.layout === 'sideBySide' || opts.layout === 'four' ? (iw - gap) / 2 : iw;
    const h = opts.layout === 'sideBySide' ? ih : (ih - gap) * (opts.layout === 'bigSmall' ? BIG_HEIGHT : 1 / 2);
    return { photo: { x: m, y: m, w, h } };
  }
  if (fullBleed && (role === 'cover' || role === 'photo')) {
    // Photo runs edge to edge. On the cover the title sits over its lower part.
    const photo = { x: 0, y: 0, w: W, h: H };
    if (role === 'photo') return { photo };
    const titleTop = H * 0.78;
    return { photo, title: { x: m, y: titleTop, w: W - 2 * m, h: H - m - titleTop } };
  }
  switch (role) {
    case 'cover': {
      const photoBottom = H * 0.74;
      const titleTop = photoBottom + m * 0.5;
      return {
        photo: { x: m, y: m, w: W - 2 * m, h: photoBottom - m },
        title: { x: m, y: titleTop, w: W - 2 * m, h: H - m - titleTop },
      };
    }
    case 'photo':
      return { photo: { x: m, y: m, w: W - 2 * m, h: H - 2 * m } };
    case 'text':
      return {
        full: { x: inset, y: inset, w: W - 2 * inset, h: H - 2 * inset },
        caption: { x: inset, y: H * 0.5, w: W - 2 * inset, h: H * 0.5 - inset },
      };
    case 'back':
      return { back: { x: inset, y: H * 0.62, w: W - 2 * inset, h: H * 0.38 - inset * 1.2 } };
    default:
      return {};
  }
}

// ---------------------------------------------------------------------------
// Font sizes (points) derived from the page width.
// ---------------------------------------------------------------------------
export function captionSizePt(pageWmm: number): number {
  const c = TYPE.caption;
  return clamp(pageWmm / c.divisor, c.min, c.max);
}

export function fullTextRangePt(pageWmm: number, size: TextSize = 'medium'): { max: number; min: number } {
  const f = TYPE.full;
  const max = clamp(pageWmm / f.maxDivisor, f.maxMin, f.maxMax) * TEXT_SIZE_SCALE[size];
  return { max, min: Math.min(max, clamp(pageWmm / f.minDivisor, f.minMin, f.minMax)) };
}

export function titleRangePt(pageWmm: number, label = false): { max: number; min: number } {
  const t = label ? TYPE.label : TYPE.title;
  return { max: Math.min(pageWmm / t.maxDivisor, t.maxMax), min: t.minPt };
}

export function backSizePt(pageWmm: number): number {
  const b = TYPE.back;
  return clamp(pageWmm / b.divisor, b.min, b.max);
}

// ---------------------------------------------------------------------------
// Photo transform.
// A photo has: mode 'fill' | 'fit', zoom (>= 1), quarter turns (0..3),
// fine rotation (degrees), pan (fraction of the visible box's size).
// ---------------------------------------------------------------------------

export function photoAngleRad(photo: PhotoTransform): number {
  return (((photo.quarter || 0) * 90 + (photo.fine || 0)) * Math.PI) / 180;
}

/** Smallest scale (mm per image px) at which the rotated photo covers the box. */
export function coverScale(boxW: number, boxH: number, imgW: number, imgH: number, angle: number): number {
  const c = Math.abs(Math.cos(angle));
  const s = Math.abs(Math.sin(angle));
  const bw = boxW * c + boxH * s; // box's bounding size in the photo's frame
  const bh = boxW * s + boxH * c;
  return Math.max(bw / imgW, bh / imgH);
}

/** Largest scale at which the whole rotated photo fits inside the box. */
export function containScale(boxW: number, boxH: number, imgW: number, imgH: number, angle: number): number {
  const c = Math.abs(Math.cos(angle));
  const s = Math.abs(Math.sin(angle));
  return Math.min(boxW / (imgW * c + imgH * s), boxH / (imgW * s + imgH * c));
}

/** In Fit mode the visible box is the slot minus a paper-coloured border. */
export function fitInnerBox(slot: Box): Box {
  const b = Math.min(slot.w, slot.h) * PHOTO.fitBorderRatio;
  return { x: slot.x + b, y: slot.y + b, w: slot.w - 2 * b, h: slot.h - 2 * b };
}

function clampPanFill(
  px: number,
  py: number,
  box: Box,
  imgW: number,
  imgH: number,
  scale: number,
  angle: number,
): { x: number; y: number } {
  const c = Math.cos(angle);
  const s = Math.sin(angle);
  const ac = Math.abs(c);
  const as = Math.abs(s);
  const bw = box.w * ac + box.h * as;
  const bh = box.w * as + box.h * ac;
  const limX = Math.max(0, (imgW * scale - bw) / 2);
  const limY = Math.max(0, (imgH * scale - bh) / 2);
  // Into the photo's frame, clamp, and back.
  let ux = px * c + py * s;
  let uy = -px * s + py * c;
  ux = clamp(ux, -limX, limX);
  uy = clamp(uy, -limY, limY);
  return { x: ux * c - uy * s, y: ux * s + uy * c };
}

function clampPanFit(
  px: number,
  py: number,
  box: Box,
  imgW: number,
  imgH: number,
  scale: number,
  angle: number,
): { x: number; y: number } {
  const ac = Math.abs(Math.cos(angle));
  const as = Math.abs(Math.sin(angle));
  const BW = scale * (imgW * ac + imgH * as);
  const BH = scale * (imgW * as + imgH * ac);
  const limX = Math.max(0, (BW - box.w) / 2);
  const limY = Math.max(0, (BH - box.h) / 2);
  return { x: clamp(px, -limX, limX), y: clamp(py, -limY, limY) };
}

/**
 * Resolve a photo inside its slot.
 * imgW/imgH are the ORIGINAL pixel dimensions (resolution-independent maths).
 * Returns the clip box, the photo's centre, scale (mm per original px),
 * angle, clamped pan fractions and the effective print DPI.
 */
export function resolvePhoto(slot: Box, photo: PhotoTransform, imgW: number, imgH: number): ResolvedPhoto {
  const angle = photoAngleRad(photo);
  const zoom = clamp(photo.zoom || 1, PHOTO.zoomMin, PHOTO.zoomMax);
  const fit = photo.mode === 'fit';
  const box = fit ? fitInnerBox(slot) : slot;
  const base = fit
    ? containScale(box.w, box.h, imgW, imgH, angle)
    : coverScale(box.w, box.h, imgW, imgH, angle);
  const scale = base * zoom;
  const rawX = (photo.panX || 0) * box.w;
  const rawY = (photo.panY || 0) * box.h;
  const pan = fit
    ? clampPanFit(rawX, rawY, box, imgW, imgH, scale, angle)
    : clampPanFill(rawX, rawY, box, imgW, imgH, scale, angle);
  return {
    clip: box,
    cx: box.x + box.w / 2 + pan.x,
    cy: box.y + box.h / 2 + pan.y,
    scale,
    angle,
    panX: pan.x / box.w,
    panY: pan.y / box.h,
    dpi: 25.4 / scale,
  };
}

/**
 * How far a photo can move each way, as a fraction of its visible box
 * (0 when it has no room to move). Used by the advanced position sliders.
 */
export function panLimitFractions(slot: Box, photo: PhotoTransform, imgW: number, imgH: number): { x: number; y: number } {
  const x = resolvePhoto(slot, { ...photo, panX: 1e6, panY: 0 }, imgW, imgH).panX;
  const y = resolvePhoto(slot, { ...photo, panX: 0, panY: 1e6 }, imgW, imgH).panY;
  return { x: Math.abs(x), y: Math.abs(y) };
}

/** Pixels a photo needs to fill a box of this size (mm) at a given print resolution. */
export function pixelsFor(wMm: number, hMm: number, dpi: number): { w: number; h: number } {
  return { w: Math.ceil((wMm / 25.4) * dpi), h: Math.ceil((hMm / 25.4) * dpi) };
}

/** 'ok' | 'warn' | 'low' for a photo's effective print resolution. */
export function dpiStatus(dpi: number): DpiStatus {
  if (dpi >= PRINT.goodDpi * 0.98) return 'ok'; // tolerate rounding
  if (dpi >= PRINT.lowDpi) return 'warn';
  return 'low';
}
