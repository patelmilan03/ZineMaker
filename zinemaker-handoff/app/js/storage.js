// Local-only persistence. IndexedDB when the browser allows it, an
// in-memory store otherwise (private windows, locked-down frames).
// Nothing here talks to a network.
//
// Stores:
//   zines  { id, ...zine JSON }
//   images { id, zineId, blob (original file), preview (Blob), w, h, pw, ph }
//   meta   { key, value }

const DB_NAME = 'zinemaker';
const DB_VERSION = 1;

let db = null;
let mode = 'memory';
const mem = { zines: new Map(), images: new Map(), meta: new Map() };

export function storageMode() {
  return mode; // 'idb' | 'memory'
}

function openDb() {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error('IndexedDB open timed out')), 4000);
    let req;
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

export async function initStorage() {
  try {
    if (typeof indexedDB === 'undefined') throw new Error('No IndexedDB');
    db = await openDb();
    // A quick round-trip proves writes work (some frames open but refuse writes).
    await run('meta', 'readwrite', (s) => s.put({ key: 'probe', value: Date.now() }));
    mode = 'idb';
  } catch (err) {
    console.warn('[storage] using in-memory store:', err?.message || err);
    db = null;
    mode = 'memory';
  }
  return mode;
}

function run(storeName, txMode, fn) {
  return new Promise((resolve, reject) => {
    let result;
    try {
      const tx = db.transaction(storeName, txMode);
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

// ---------------------------------------------------------------- zines
export async function getAllZines() {
  if (mode === 'memory') return [...mem.zines.values()].map(clone);
  return (await run('zines', 'readonly', (s) => s.getAll())) || [];
}

export async function getZine(id) {
  if (mode === 'memory') return mem.zines.has(id) ? clone(mem.zines.get(id)) : null;
  return (await run('zines', 'readonly', (s) => s.get(id))) || null;
}

export async function putZine(zine) {
  if (mode === 'memory') {
    mem.zines.set(zine.id, clone(zine));
    return;
  }
  await run('zines', 'readwrite', (s) => s.put(zine));
}

export async function deleteZine(id) {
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
export async function putImage(rec) {
  if (mode === 'memory') {
    mem.images.set(rec.id, rec);
    return;
  }
  await run('images', 'readwrite', (s) => s.put(rec));
}

export async function getImage(id) {
  if (mode === 'memory') return mem.images.get(id) || null;
  return (await run('images', 'readonly', (s) => s.get(id))) || null;
}

export async function deleteImage(id) {
  if (mode === 'memory') {
    mem.images.delete(id);
    return;
  }
  await run('images', 'readwrite', (s) => s.delete(id));
}

export async function getImagesForZine(zineId) {
  if (mode === 'memory') return [...mem.images.values()].filter((r) => r.zineId === zineId);
  return (await run('images', 'readonly', (s) => s.index('zineId').getAll(zineId))) || [];
}

// ---------------------------------------------------------------- meta
export async function getMeta(key, fallback = null) {
  try {
    if (mode === 'memory') return mem.meta.has(key) ? mem.meta.get(key) : fallback;
    const row = await run('meta', 'readonly', (s) => s.get(key));
    return row ? row.value : fallback;
  } catch {
    return fallback;
  }
}

export async function setMeta(key, value) {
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

function clone(x) {
  return JSON.parse(JSON.stringify(x));
}
