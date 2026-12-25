// Local-only persistence (D5-T1 on the web): IndexedDB when the browser
// allows it, an in-memory store otherwise (private windows, locked-down
// frames). Ported from the demo's storage.js. Nothing here talks to a network.
//
// Stores:
//   zines  { id, ...zine JSON }        (formatVersion added in M5, D16d)
//   images ImageRecord (original blob + 1600 px preview), index zineId
//   meta   { key, value }

import type { Zine } from '../core/model.ts';
import type { ImageRecord, ImageStore } from '../images/store.ts';

const DB_NAME = 'zinemaker';
const DB_VERSION = 1;

/** Stored zine format (D16d). Bump with a migration when the model changes. */
export const ZINE_FORMAT_VERSION = 1;
export type StoredZine = Zine & { formatVersion?: number };

let db: IDBDatabase | null = null;
let mode: 'idb' | 'memory' = 'memory';
const mem = {
  zines: new Map<string, StoredZine>(),
  images: new Map<string, ImageRecord>(),
  meta: new Map<string, unknown>(),
};

export function storageMode(): 'idb' | 'memory' {
  return mode;
}

function openDb(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error('IndexedDB open timed out')), 4000);
    let req: IDBOpenDBRequest;
    try {
      req = indexedDB.open(DB_NAME, DB_VERSION);
    } catch (e) {
      clearTimeout(timer);
      reject(e);
      return;
    }
    req.onupgradeneeded = () => {
      const d = req.result;
      if (!d.objectStoreNames.contains('zines')) d.createObjectStore('zines', { keyPath: 'id' });
      if (!d.objectStoreNames.contains('images')) {
        const s = d.createObjectStore('images', { keyPath: 'id' });
        s.createIndex('zineId', 'zineId', { unique: false });
      }
      if (!d.objectStoreNames.contains('meta')) d.createObjectStore('meta', { keyPath: 'key' });
    };
    req.onsuccess = () => {
      clearTimeout(timer);
      resolve(req.result);
    };
    req.onerror = () => {
      clearTimeout(timer);
      reject(req.error || new Error('IndexedDB open failed'));
    };
    req.onblocked = () => {
      clearTimeout(timer);
      reject(new Error('IndexedDB blocked'));
    };
  });
}

export async function initStorage(): Promise<'idb' | 'memory'> {
  try {
    if (typeof indexedDB === 'undefined') throw new Error('No IndexedDB');
    db = await openDb();
    // A quick round-trip proves writes work (some frames open but refuse writes).
    await run('meta', 'readwrite', (s) => s.put({ key: 'probe', value: Date.now() }));
    mode = 'idb';
  } catch (err) {
    console.warn('[storage] using in-memory store:', (err as Error)?.message || err);
    db = null;
    mode = 'memory';
  }
  return mode;
}

/**
 * Ask the browser not to evict our data under storage pressure. Called once
 * the user has made something worth keeping (first zine or photo), because
 * some browsers show a prompt. Returns whether storage is persistent.
 */
export async function requestPersistence(): Promise<boolean> {
  try {
    if (!navigator.storage?.persist) return false;
    if (await navigator.storage.persisted()) return true;
    return await navigator.storage.persist();
  } catch {
    return false;
  }
}

function run<T>(storeName: string, txMode: IDBTransactionMode, fn: (s: IDBObjectStore) => IDBRequest<T> | void): Promise<T> {
  return new Promise((resolve, reject) => {
    let result: T;
    try {
      const tx = db!.transaction(storeName, txMode);
      const store = tx.objectStore(storeName);
      const req = fn(store);
      if (req) req.onsuccess = () => (result = req.result);
      tx.oncomplete = () => resolve(result);
      tx.onerror = () => reject(tx.error || new Error('Transaction failed'));
      tx.onabort = () => reject(tx.error || new Error('Transaction aborted'));
    } catch (e) {
      reject(e);
    }
  });
}

const clone = <T>(x: T): T => JSON.parse(JSON.stringify(x)) as T;

// ---------------------------------------------------------------- zines
export async function getAllZines(): Promise<StoredZine[]> {
  if (mode === 'memory') return [...mem.zines.values()].map(clone);
  return (await run<StoredZine[]>('zines', 'readonly', (s) => s.getAll())) || [];
}

export async function getZine(id: string): Promise<StoredZine | null> {
  if (mode === 'memory') return mem.zines.has(id) ? clone(mem.zines.get(id)!) : null;
  return (await run<StoredZine | undefined>('zines', 'readonly', (s) => s.get(id))) || null;
}

export async function putZine(zine: Zine): Promise<void> {
  const rec: StoredZine = { ...clone(zine), formatVersion: ZINE_FORMAT_VERSION };
  if (mode === 'memory') {
    mem.zines.set(zine.id, rec);
    return;
  }
  await run('zines', 'readwrite', (s) => s.put(rec));
}

export async function deleteZine(id: string): Promise<void> {
  const imgs = await getImagesForZine(id);
  if (mode === 'memory') {
    mem.zines.delete(id);
    for (const r of imgs) mem.images.delete(r.id);
    return;
  }
  await run('zines', 'readwrite', (s) => s.delete(id));
  for (const r of imgs) await run('images', 'readwrite', (s) => s.delete(r.id));
}

// ---------------------------------------------------------------- images
// Photos are stored as Blobs. Safari's Private Browsing refuses those, so there
// the same bytes are stored in a buffer and turned back into a Blob on reading.
interface Bytes {
  type: string;
  bytes: ArrayBuffer;
}
type StoredImage = Omit<ImageRecord, 'blob' | 'preview'> & { blob: Blob | Bytes; preview: Blob | Bytes };

const toBytes = async (b: Blob): Promise<Bytes> => ({ type: b.type, bytes: await b.arrayBuffer() });
const toBlob = (b: Blob | Bytes): Blob => (b instanceof Blob ? b : new Blob([b.bytes], { type: b.type }));
const readImage = (r: StoredImage): ImageRecord => ({ ...r, blob: toBlob(r.blob), preview: toBlob(r.preview) });

export async function putImage(rec: ImageRecord): Promise<void> {
  if (mode === 'memory') {
    mem.images.set(rec.id, rec);
    return;
  }
  try {
    await run('images', 'readwrite', (s) => s.put(rec));
  } catch {
    // If the disk is full this fails too, and that error is the one to report.
    const plain: StoredImage = { ...rec, blob: await toBytes(rec.blob), preview: await toBytes(rec.preview) };
    await run('images', 'readwrite', (s) => s.put(plain));
  }
}

export async function getImage(id: string): Promise<ImageRecord | null> {
  if (mode === 'memory') return mem.images.get(id) || null;
  const rec = await run<StoredImage | undefined>('images', 'readonly', (s) => s.get(id));
  return rec ? readImage(rec) : null;
}

export async function deleteImage(id: string): Promise<void> {
  if (mode === 'memory') {
    mem.images.delete(id);
    return;
  }
  await run('images', 'readwrite', (s) => s.delete(id));
}

export async function getImagesForZine(zineId: string): Promise<ImageRecord[]> {
  if (mode === 'memory') return [...mem.images.values()].filter((r) => r.zineId === zineId);
  const recs = (await run<StoredImage[]>('images', 'readonly', (s) => s.index('zineId').getAll(zineId))) || [];
  return recs.map(readImage);
}

/** Ids and zine ids of every stored image, without loading the blobs. */
export async function listImageOwners(): Promise<Array<{ id: string; zineId: string }>> {
  if (mode === 'memory') return [...mem.images.values()].map((r) => ({ id: r.id, zineId: r.zineId }));
  return new Promise((resolve, reject) => {
    const out: Array<{ id: string; zineId: string }> = [];
    const tx = db!.transaction('images', 'readonly');
    const req = tx.objectStore('images').index('zineId').openKeyCursor();
    req.onsuccess = () => {
      const c = req.result;
      if (!c) return;
      out.push({ id: String(c.primaryKey), zineId: String(c.key) });
      c.continue();
    };
    tx.oncomplete = () => resolve(out);
    tx.onerror = () => reject(tx.error);
  });
}

/** The store the image pipeline uses (D14b). */
export const imageStore: ImageStore = { getImage, putImage, deleteImage };

// ---------------------------------------------------------------- meta
export async function getMeta<T>(key: string, fallback: T): Promise<T> {
  try {
    if (mode === 'memory') return mem.meta.has(key) ? (mem.meta.get(key) as T) : fallback;
    const row = await run<{ key: string; value: T } | undefined>('meta', 'readonly', (s) => s.get(key));
    return row ? row.value : fallback;
  } catch {
    return fallback;
  }
}

export async function setMeta(key: string, value: unknown): Promise<void> {
  try {
    if (mode === 'memory') {
      mem.meta.set(key, value);
      return;
    }
    await run('meta', 'readwrite', (s) => s.put({ key, value }));
  } catch (e) {
    console.warn('[storage] meta write failed', e);
  }
}
