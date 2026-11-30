// Image pipeline, ported from the demo's images.js (M3). Originals are stored
// untouched; editing uses a downscaled preview; export decodes the original
// at the size the slot needs, so huge photos never sit in memory at full size.
// Storage is behind ImageStore (D14b): in memory now, IndexedDB in M5.

import { IMAGES } from '../core/config.ts';
import { uid } from '../core/model.ts';
import type { ImageSource } from '../render/render.ts';
import { MemoryImageStore, type ImageStore } from './store.ts';
import { previewSize, printDecodeSize } from './sizing.ts';

let store: ImageStore = new MemoryImageStore();

/** Swap the backing store (the web app passes its IndexedDB store in M5). */
export function useImageStore(s: ImageStore): void {
  store = s;
  cache.clear();
}

type Drawable = ImageBitmap | HTMLCanvasElement;

const cache = new Map<string, ImageSource>(); // id -> preview + original size
const pending = new Map<string, Promise<ImageSource | null>>();
const CACHE_LIMIT = 48;
const listeners = new Set<(id: string) => void>();

export function onPreviewLoaded(fn: (id: string) => void): () => void {
  listeners.add(fn);
  return () => listeners.delete(fn);
}

function remember(id: string, entry: ImageSource): void {
  if (cache.has(id)) cache.delete(id);
  cache.set(id, entry);
  while (cache.size > CACHE_LIMIT) {
    const [oldId, old] = cache.entries().next().value as [string, ImageSource];
    cache.delete(oldId);
    try {
      (old.img as ImageBitmap).close?.();
    } catch {
      // ignore
    }
  }
}

/** Read width/height without a full decode where the browser allows. */
function probeDims(blob: Blob): Promise<{ w: number; h: number; img: HTMLImageElement; url: string }> {
  return new Promise((resolve, reject) => {
    const url = URL.createObjectURL(blob);
    const img = new Image();
    img.onload = () => resolve({ w: img.naturalWidth, h: img.naturalHeight, img, url });
    img.onerror = () => {
      URL.revokeObjectURL(url);
      reject(new Error('decode'));
    };
    img.src = url;
  });
}

/**
 * Decode a blob at (about) targetW x targetH. Tries the browser's
 * downscaling decoder first, then falls back to drawing through a canvas.
 */
export async function decodeScaled(blob: Blob, targetW: number, targetH: number): Promise<Drawable> {
  targetW = Math.max(1, Math.round(targetW));
  targetH = Math.max(1, Math.round(targetH));
  if (typeof createImageBitmap === 'function') {
    try {
      const bmp = await createImageBitmap(blob, { resizeWidth: targetW, resizeHeight: targetH, resizeQuality: 'high' });
      if (bmp.width === targetW && bmp.height === targetH) return bmp;
      bmp.close?.();
    } catch {
      // fall through to the canvas path
    }
  }
  const probe = await probeDims(blob);
  try {
    const c = document.createElement('canvas');
    c.width = targetW;
    c.height = targetH;
    const ctx = c.getContext('2d')!;
    ctx.imageSmoothingQuality = 'high';
    ctx.drawImage(probe.img, 0, 0, targetW, targetH);
    return c;
  } finally {
    URL.revokeObjectURL(probe.url);
  }
}

function canvasToBlob(canvas: HTMLCanvasElement, type: string, quality?: number): Promise<Blob> {
  return new Promise((resolve, reject) => {
    canvas.toBlob((b) => (b ? resolve(b) : reject(new Error('encode'))), type, quality);
  });
}

/** Flatten onto white (transparent PNGs) and encode as JPEG. */
async function encodePreview(source: CanvasImageSource, pw: number, ph: number): Promise<{ blob: Blob; canvas: HTMLCanvasElement }> {
  const c = document.createElement('canvas');
  c.width = pw;
  c.height = ph;
  const ctx = c.getContext('2d')!;
  ctx.fillStyle = '#ffffff';
  ctx.fillRect(0, 0, pw, ph);
  ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(source, 0, 0, pw, ph);
  const blob = await canvasToBlob(c, 'image/jpeg', IMAGES.previewQuality);
  return { blob, canvas: c };
}

/**
 * Import a user photo for a zine. Returns the stored record's id.
 * Throws an Error with a friendly message if the browser can't read it.
 */
export async function importImageFile(file: File | Blob, zineId: string, id = uid('i')): Promise<string> {
  if (!file || (file.type && !file.type.startsWith('image/'))) {
    throw new Error('That file isn’t an image.');
  }
  let dims;
  try {
    dims = await probeDims(file);
    URL.revokeObjectURL(dims.url);
  } catch {
    throw new Error('This browser can’t read that photo. Try a JPEG or PNG (HEIC isn’t supported everywhere).');
  }
  const { w, h } = dims;
  if (!w || !h) throw new Error('That photo looks empty.');
  const { pw, ph } = previewSize(w, h);
  const scaled = await decodeScaled(file, pw, ph);
  const { blob: preview, canvas } = await encodePreview(scaled, pw, ph);
  (scaled as ImageBitmap).close?.();
  await store.putImage({ id, zineId, blob: file, w, h, pw, ph, preview, createdAt: Date.now() });
  remember(id, { img: canvas, w, h });
  return id;
}

export async function removeImage(id: string): Promise<void> {
  cache.delete(id);
  await store.deleteImage(id);
}

/** Synchronous lookup for renderers. Starts a load on a miss. */
export function peekPreview(id: string | null | undefined): ImageSource | null {
  if (!id) return null;
  const hit = cache.get(id);
  if (hit) return hit;
  void loadPreview(id);
  return null;
}

export function loadPreview(id: string | null | undefined): Promise<ImageSource | null> {
  if (!id) return Promise.resolve(null);
  const hit = cache.get(id);
  if (hit) return Promise.resolve(hit);
  const inFlight = pending.get(id);
  if (inFlight) return inFlight;
  const p = (async () => {
    try {
      const rec = await store.getImage(id);
      if (!rec) return null;
      let img: Drawable;
      try {
        img = await createImageBitmap(rec.preview);
      } catch {
        img = await decodeScaled(rec.preview, rec.pw, rec.ph);
      }
      const entry = { img, w: rec.w, h: rec.h };
      remember(id, entry);
      listeners.forEach((fn) => fn(id));
      return entry;
    } catch (e) {
      console.warn('[images] preview load failed', id, e);
      return null;
    } finally {
      pending.delete(id);
    }
  })();
  pending.set(id, p);
  return p;
}

export function preloadPreviews(ids: Array<string | null | undefined>): Promise<Array<ImageSource | null>> {
  return Promise.all(ids.filter(Boolean).map(loadPreview));
}

/** Original dimensions (from cache or store). */
export async function imageInfo(id: string): Promise<{ w: number; h: number } | null> {
  const hit = cache.get(id);
  if (hit) return { w: hit.w, h: hit.h };
  const rec = await store.getImage(id);
  return rec ? { w: rec.w, h: rec.h } : null;
}

/**
 * Full-quality source for export, decoded at no more than the pixels the
 * slot needs (drawW x drawH in device px at print DPI).
 */
export async function loadPrintSource(id: string, drawW: number, drawH: number): Promise<ImageSource | null> {
  const rec = await store.getImage(id);
  if (!rec) return null;
  const size = printDecodeSize(rec.w, rec.h, drawW, drawH);
  try {
    const img = await decodeScaled(rec.blob, size.w, size.h);
    return { img, w: rec.w, h: rec.h };
  } catch {
    // Fall back to the preview rather than failing the whole export.
    return loadPreview(id);
  }
}

/** Store an image made in the app (sample art). Moved here from the demo in M5 (D14a). */
export async function importCanvas(canvas: HTMLCanvasElement, zineId: string, quality = 0.9): Promise<string> {
  const blob = await canvasToBlob(canvas, 'image/jpeg', quality);
  const w = canvas.width;
  const h = canvas.height;
  const { pw, ph } = previewSize(w, h);
  const { blob: preview, canvas: pc } = await encodePreview(canvas, pw, ph);
  const id = uid('i');
  await store.putImage({ id, zineId, blob, w, h, pw, ph, preview, createdAt: Date.now() });
  remember(id, { img: pc, w, h });
  return id;
}

/** Copy an image record to another zine (for Duplicate). */
export async function copyImage(id: string, zineId: string): Promise<string | null> {
  const rec = await store.getImage(id);
  if (!rec) return null;
  const copy = { ...rec, id: uid('i'), zineId, createdAt: Date.now() };
  await store.putImage(copy);
  return copy.id;
}

/** Average colour of a loaded preview, for a zine's spine. */
const colorCache = new Map<string, { r: number; g: number; b: number }>();
export function averageColor(id: string): { r: number; g: number; b: number } | null {
  const known = colorCache.get(id);
  if (known) return known;
  const entry = cache.get(id);
  if (!entry) return null;
  try {
    const c = document.createElement('canvas');
    c.width = 1;
    c.height = 1;
    const ctx = c.getContext('2d', { willReadFrequently: true })!;
    ctx.drawImage(entry.img, 0, 0, 1, 1);
    const [r = 0, g = 0, b = 0] = ctx.getImageData(0, 0, 1, 1).data;
    const col = { r, g, b };
    colorCache.set(id, col);
    return col;
  } catch {
    return null;
  }
}
