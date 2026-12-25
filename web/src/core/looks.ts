// Photo looks (#230): black and white, halftone, two-ink riso and film grain.
// Works on raw RGBA pixels, so Dart gives the same picture byte for byte
// (shared/fixtures/looks.json). Dots and grain are sized by the photo, not by
// its pixels, so a small preview and the 300 DPI print show the same pattern.

export type PhotoLook = 'bw' | 'halftone' | 'riso' | 'grain';
export const PHOTO_LOOKS: readonly PhotoLook[] = ['bw', 'halftone', 'riso', 'grain'];

/** The part of a photo that sets its look. */
export interface LookSettings {
  look?: PhotoLook; // missing = as it was taken
  dot?: number; // dot size of halftone and riso, 0..1; missing = DEFAULT_DOT
  inks?: number; // which pair of INKS riso prints with; missing = 0
}

export const DEFAULT_DOT = 0.35;
/** Riso ink pairs: the light ink, then the dark one. */
export const INKS: ReadonlyArray<readonly [string, string]> = [
  ['#ff6096', '#1c3c96'],
  ['#f7be28', '#0b4a3e'],
  ['#ff8a3d', '#1b1464'],
  ['#3fb8a8', '#b3134f'],
];
/** Dots and grain need pixels to be drawn with: smaller photos are enlarged to this long edge first. */
export const LOOK_MIN_EDGE = 1600;
/** Grains along the photo's long edge. */
const GRAINS = 1000;
/** Uncoated paper, seen between the dots. */
const STOCK = [251, 250, 246] as const;
const TONER = [18, 22, 20] as const;

const clamp = (v: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, v));
const byte = (v: number) => Math.floor(clamp(v, 0, 255) + 0.5);
const rgb = (hex: string): [number, number, number] => [parseInt(hex.slice(1, 3), 16), parseInt(hex.slice(3, 5), 16), parseInt(hex.slice(5, 7), 16)];

const usesDots = (look: PhotoLook) => look === 'halftone' || look === 'riso';

/** The same for two photos exactly when their finished pictures are the same. */
export function lookKey(s: LookSettings): string {
  if (!s.look) return '';
  const parts: Array<string | number> = [s.look];
  if (usesDots(s.look)) parts.push(s.dot ?? DEFAULT_DOT);
  if (s.look === 'riso') parts.push(s.inks ?? 0);
  return parts.join(':');
}

/** Just the look of a photo, to put on another one. */
export function lookOf(s: LookSettings | null | undefined): LookSettings {
  if (!s?.look) return {};
  return { look: s.look, ...(s.dot !== undefined && { dot: s.dot }), ...(s.inks !== undefined && { inks: s.inks }) };
}

/** Pixel size to work at for a picture of this size. */
export function lookSize(look: PhotoLook, w: number, h: number): { w: number; h: number } {
  const edge = Math.max(w, h);
  if (look === 'bw' || edge >= LOOK_MIN_EDGE) return { w, h };
  const s = LOOK_MIN_EDGE / edge;
  return { w: Math.max(1, Math.round(w * s)), h: Math.max(1, Math.round(h * s)) };
}

/** Even noise in -0.5..0.5 for one grain. */
function noise(x: number, y: number): number {
  let h = (x * 374761393 + y * 668265263) >>> 0;
  h = Math.imul(h ^ (h >>> 13), 1274126177) >>> 0;
  return ((h ^ (h >>> 16)) & 255) / 255 - 0.5;
}

/** Ink cover (0..1) at a pixel for one screen of round dots. */
function screen(x: number, y: number, cos: number, sin: number, soft: number, light: number): number {
  const u = x * cos + y * sin;
  const v = y * cos - x * sin;
  const du = u - Math.floor(u + 0.5);
  const dv = v - Math.floor(v + 0.5);
  const r = Math.sqrt((1 - Math.min(255, light) / 255) / Math.PI) * 1.08;
  return clamp((r - Math.sqrt(du * du + dv * dv)) * soft + 0.5, 0, 1);
}

/** Changes `px` (RGBA, w x h) in place. */
export function applyLook(px: Uint8Array | Uint8ClampedArray, w: number, h: number, s: LookSettings): void {
  const look = s.look;
  if (!look) return;
  const n = w * h * 4;
  // Stretch the tones first: the darkest and lightest 1% become black and white.
  const hist = new Uint32Array(256);
  const grey = (i: number) => 0.299 * px[i]! + 0.587 * px[i + 1]! + 0.114 * px[i + 2]!;
  for (let i = 0; i < n; i += 4) hist[Math.floor(grey(i))]!++;
  const few = w * h * 0.01;
  let lo = 0;
  let hi = 255;
  for (let sum = hist[0]!; lo < 120 && sum < few; sum += hist[lo]!) lo++;
  for (let sum = hist[255]!; hi > 135 && sum < few; sum += hist[hi]!) hi--;
  const stretch = 255 / (hi - lo);

  if (look === 'bw') {
    for (let i = 0; i < n; i += 4) px[i] = px[i + 1] = px[i + 2] = byte((grey(i) - lo) * stretch);
    return;
  }
  if (look === 'grain') {
    const per = GRAINS / Math.max(w, h);
    for (let y = 0, i = 0; y < h; y++) {
      const gy = Math.floor(y * per);
      for (let x = 0; x < w; x++, i += 4) {
        const e = noise(Math.floor(x * per), gy) * 62;
        px[i] = byte((px[i]! - lo) * stretch * 0.98 + 16 + e);
        px[i + 1] = byte((px[i + 1]! - lo) * stretch * 0.92 + 16 + e);
        px[i + 2] = byte((px[i + 2]! - lo) * stretch * 0.8 + 18 + e);
      }
    }
    return;
  }
  const cell = Math.max(3, w * (0.006 + 0.018 * clamp(s.dot ?? DEFAULT_DOT, 0, 1)));
  const soft = cell * 0.9;
  const turn = (deg: number) => [Math.cos((deg * Math.PI) / 180) / cell, Math.sin((deg * Math.PI) / 180) / cell] as const;
  if (look === 'halftone') {
    const [cos, sin] = turn(45);
    for (let y = 0, i = 0; y < h; y++) {
      for (let x = 0; x < w; x++, i += 4) {
        const m = screen(x, y, cos, sin, soft, clamp((grey(i) - lo) * stretch, 0, 255));
        for (let q = 0; q < 3; q++) px[i + q] = byte(STOCK[q]! + (TONER[q]! - STOCK[q]!) * m);
      }
    }
    return;
  }
  const pair = INKS[s.inks ?? 0] ?? INKS[0]!;
  const light = rgb(pair[0]);
  const dark = rgb(pair[1]);
  const [cos1, sin1] = turn(15);
  const [cos2, sin2] = turn(75);
  for (let y = 0, i = 0; y < h; y++) {
    for (let x = 0; x < w; x++, i += 4) {
      const g = clamp((grey(i) - lo) * stretch, 0, 255);
      const a = screen(x, y, cos1, sin1, soft, g * 1.15);
      const b = screen(x, y, cos2, sin2, soft, g * 1.7);
      // Two see-through inks on top of each other.
      for (let q = 0; q < 3; q++) px[i + q] = byte(STOCK[q]! * (1 - a + (a * light[q]!) / 255) * (1 - b + (b * dark[q]!) / 255));
    }
  }
}
