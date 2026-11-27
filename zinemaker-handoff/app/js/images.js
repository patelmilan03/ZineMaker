// Image pipeline. Originals are stored untouched on the device; editing
// uses a downscaled preview; export decodes the original at the size the
// slot needs, so huge photos never sit in memory at full resolution.

import { IMAGES } from './config.js';
import * as store from './storage.js';
import { uid } from './model.js';

const cache = new Map(); // id -> { img, w, h } (img: ImageBitmap | canvas)
const pending = new Map(); // id -> Promise
const CACHE_LIMIT = 48;
const listeners = new Set();

export function onPreviewLoaded(fn) {
  listeners.add(fn);
  return () => listeners.delete(fn);
}

function remember(id, entry) {
  if (cache.has(id)) cache.delete(id);
  cache.set(id, entry);
  while (cache.size > CACHE_LIMIT) {
    const [oldId, old] = cache.entries().next().value;
    cache.delete(oldId);
    try {
      old.img.close?.();
    } catch {}
  }
}

/** Read width/height without a full decode where the browser allows. */
function probeDims(blob) {
  return new Promise((resolve, reject) => {
    const url = URL.createObjectURL(blob);
    const img = new Image();
    img.onload = () => {
      const out = { w: img.naturalWidth, h: img.naturalHeight, img, url };
      resolve(out);
    };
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
export async function decodeScaled(blob, targetW, targetH) {
  targetW = Math.max(1, Math.round(targetW));
  targetH = Math.max(1, Math.round(targetH));
  if (typeof createImageBitmap === 'function') {
    try {
      const bmp = await createImageBitmap(blob, {
        resizeWidth: targetW,
        resizeHeight: targetH,
        resizeQuality: 'high',
      });
      if (bmp.width === targetW && bmp.height === targetH) return bmp;
      bmp.close?.();
    } catch {}
  }
  const probe = await probeDims(blob);
  try {
    const c = document.createElement('canvas');
    c.width = targetW;
    c.height = targetH;
    const ctx = c.getContext('2d');
    ctx.imageSmoothingQuality = 'high';
    ctx.drawImage(probe.img, 0, 0, targetW, targetH);
    return c;
  } finally {
    URL.revokeObjectURL(probe.url);
  }
}

function canvasToBlob(canvas, type, quality) {
  return new Promise((resolve, reject) => {
    canvas.toBlob((b) => (b ? resolve(b) : reject(new Error('encode'))), type, quality);
  });
}

function previewSize(w, h) {
  const k = Math.min(1, IMAGES.previewMaxEdge / Math.max(w, h));
  return { pw: Math.max(1, Math.round(w * k)), ph: Math.max(1, Math.round(h * k)) };
}

/** Flatten onto white (transparent PNGs) and encode as JPEG. */
async function encodePreview(source, pw, ph) {
  const c = document.createElement('canvas');
  c.width = pw;
  c.height = ph;
  const ctx = c.getContext('2d');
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
export async function importImageFile(file, zineId) {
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
  scaled.close?.();
  const rec = { id: uid('i'), zineId, blob: file, w, h, pw, ph, createdAt: Date.now() };
  rec.preview = preview;
  await store.putImage(rec);
  remember(rec.id, { img: canvas, w, h });
  return rec.id;
}

/** Store an image made in the app (sample art). */
export async function importCanvas(canvas, zineId, quality = 0.9) {
  const blob = await canvasToBlob(canvas, 'image/jpeg', quality);
  const w = canvas.width;
  const h = canvas.height;
  const { pw, ph } = previewSize(w, h);
  const { blob: preview, canvas: pc } = await encodePreview(canvas, pw, ph);
  const rec = { id: uid('i'), zineId, blob, w, h, pw, ph, preview, createdAt: Date.now() };
  await store.putImage(rec);
  remember(rec.id, { img: pc, w, h });
  return rec.id;
}

/** Copy an image record to another zine (for Duplicate). */
export async function copyImage(id, zineId) {
  const rec = await store.getImage(id);
  if (!rec) return null;
  const copy = { ...rec, id: uid('i'), zineId, createdAt: Date.now() };
  await store.putImage(copy);
  return copy.id;
}

export async function removeImage(id) {
  cache.delete(id);
  await store.deleteImage(id);
}

/** Synchronous lookup for renderers. Starts a load on a miss. */
export function peekPreview(id) {
  if (!id) return null;
  const hit = cache.get(id);
  if (hit) return hit;
  loadPreview(id);
  return null;
}

export function loadPreview(id) {
  if (!id) return Promise.resolve(null);
  if (cache.has(id)) return Promise.resolve(cache.get(id));
  if (pending.has(id)) return pending.get(id);
  const p = (async () => {
    try {
      const rec = await store.getImage(id);
      if (!rec) return null;
      let img;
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

export function preloadPreviews(ids) {
  return Promise.all(ids.filter(Boolean).map(loadPreview));
}

/** Original dimensions (from cache or store). */
export async function imageInfo(id) {
  const hit = cache.get(id);
  if (hit) return { w: hit.w, h: hit.h };
  const rec = await store.getImage(id);
  return rec ? { w: rec.w, h: rec.h } : null;
}

/**
 * Full-quality source for export, decoded at no more than the pixels the
 * slot needs (drawW x drawH in device px at print DPI).
 */
export async function loadPrintSource(id, drawW, drawH) {
  const rec = await store.getImage(id);
  if (!rec) return null;
  const k = Math.min(1, Math.max(drawW / rec.w, drawH / rec.h) * 1.05);
  const tw = Math.max(1, Math.round(rec.w * k));
  const th = Math.max(1, Math.round(rec.h * k));
  try {
    const img = await decodeScaled(rec.blob, tw, th);
    return { img, w: rec.w, h: rec.h };
  } catch {
    // Fall back to the preview rather than failing the whole export.
    const prev = await loadPreview(id);
    return prev;
  }
}

/** Average colour of a preview, for a zine's spine. */
const colorCache = new Map();
export function averageColor(id) {
  if (colorCache.has(id)) return colorCache.get(id);
  const entry = cache.get(id);
  if (!entry) return null;
  try {
    const c = document.createElement('canvas');
    c.width = 1;
    c.height = 1;
    const ctx = c.getContext('2d', { willReadFrequently: true });
    ctx.drawImage(entry.img, 0, 0, 1, 1);
    const [r, g, b] = ctx.getImageData(0, 0, 1, 1).data;
    const col = { r, g, b };
    colorCache.set(id, col);
    return col;
  } catch {
    return null;
  }
}
