// Image size maths from the demo's images.js, kept pure so it can be tested.
import { IMAGES } from '../core/config.ts';

/** Editing preview: long edge at most IMAGES.previewMaxEdge, never upscaled. */
export function previewSize(w: number, h: number): { pw: number; ph: number } {
  const k = Math.min(1, IMAGES.previewMaxEdge / Math.max(w, h));
  return { pw: Math.max(1, Math.round(w * k)), ph: Math.max(1, Math.round(h * k)) };
}

/**
 * Pixels to decode an original at for print: enough to cover drawW × drawH
 * (device px at print DPI) with 5% headroom, never more than the original.
 */
export function printDecodeSize(w: number, h: number, drawW: number, drawH: number): { w: number; h: number } {
  const k = Math.min(1, Math.max(drawW / w, drawH / h) * 1.05);
  return { w: Math.max(1, Math.round(w * k)), h: Math.max(1, Math.round(h * k)) };
}
