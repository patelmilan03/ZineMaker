// Helpers shared by the two harness pages (dev server only, never built).
import { TEST_IMAGES, type TestImage } from '../golden/cases.ts';

declare const __ZM_REPO__: string;

/** URL of a file in the repo, served by Vite's /@fs/ (server.fs.allow covers the repo). */
export function repoUrl(relPath: string): string {
  return encodeURI(`/@fs/${__ZM_REPO__}/${relPath}`);
}

export interface LoadedImage {
  id: TestImage;
  blob: Blob;
  w: number;
  h: number;
}

/** The synthetic test photos from shared/test-images/ (D14d). */
export async function loadTestImages(): Promise<LoadedImage[]> {
  return Promise.all(
    TEST_IMAGES.map(async (id) => {
      const res = await fetch(repoUrl(`shared/test-images/${id}`));
      if (!res.ok) throw new Error(`Test image ${id}: HTTP ${res.status}`);
      const blob = await res.blob();
      const bmp = await createImageBitmap(blob);
      const out = { id, blob, w: bmp.width, h: bmp.height };
      bmp.close();
      return out;
    }),
  );
}

export function toBase64(bytes: Uint8Array): string {
  let s = '';
  const step = 0x8000;
  for (let i = 0; i < bytes.length; i += step) s += String.fromCharCode(...bytes.subarray(i, i + step));
  return btoa(s);
}

export function fromBase64(b64: string): Uint8Array {
  const s = atob(b64);
  const out = new Uint8Array(s.length);
  for (let i = 0; i < s.length; i++) out[i] = s.charCodeAt(i);
  return out;
}
