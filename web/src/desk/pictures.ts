// The pictures of the desk that open the front page. They were taken of the
// scene with its green mat; for the other eight mats the green is swapped for
// the visitor's colour here, keeping the light, the shadows and the printed lines.

/** The mat in the 3D scene and in its pictures. Without `fill` it stays the green one. */
export interface MatLook {
  fill?: string; // "#rrggbb"
  ink?: string; // its printed lines, as "r,g,b"
}

export type Layer = '' | '-stapler' | '-mug' | '-blank';

export const pictureUrl = (small: boolean, layer: Layer, night: boolean): string => `/lay/${small ? 'phone' : 'desk'}${layer}${night ? '-night' : '-day'}.webp`;

/** Starts the first picture's download before the page that shows it is ready. */
export function preloadPicture(night: boolean): void {
  new Image().src = pictureUrl(window.innerWidth < 861, '', night);
}

type Rgb = [number, number, number];
const linear = (v: number): number => (v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4);
const TO_LINEAR = Float32Array.from({ length: 256 }, (_, i) => linear(i / 255));
const STEPS = 4095;
const TO_BYTE = Uint8ClampedArray.from({ length: STEPS + 1 }, (_, i) => {
  const v = i / STEPS;
  return 255 * (v <= 0.0031308 ? v * 12.92 : 1.055 * v ** (1 / 2.4) - 0.055);
});
const byte = (v: number): number => TO_BYTE[v >= 1 ? STEPS : v <= 0 ? 0 : (v * STEPS) | 0]!;
const smooth = (a: number, b: number, v: number): number => {
  const t = Math.min(1, Math.max(0, (v - a) / (b - a)));
  return t * t * (3 - 2 * t);
};

// The scene's tone curve (three.js "neutral") takes a little grey out of dark
// colours. The light is worked out before that, and it is put back at the end.
const greyAdded = (low: number): number => (low < 0.04 ? Math.sqrt(low / 6.25) : low + 0.04) - low;
const greyTaken = (low: number): number => (low < 0.08 ? low - 6.25 * low * low : 0.04);

// The green mat in linear light: how much its print and its lines give back,
// with the soft shine every mat has added to each.
const SHINE = 0.02;
const GREEN_FILL: Rgb = [0.0037 + SHINE, 0.0823 + SHINE, 0.0545 + SHINE];
const GREEN_INK: Rgb = [0.617 + SHINE, 0.905 + SHINE, 0.76 + SHINE];

/** Red light for a given share of blue: from the warm window to the cool room behind it. */
const redLight = (blue: number): number => Math.min(1.9, Math.max(0.5, 1.65 - 1.35 * (blue - 0.54)));

/** Swaps the green of the mat in place. Everything that isn't mat stays as it was. */
export function recolour(px: Uint8ClampedArray, fill: Rgb, ink: Rgb): void {
  const F = fill.map((v) => TO_LINEAR[v]! + SHINE) as Rgb;
  const I = ink.map((v) => TO_LINEAR[v]! + SHINE) as Rgb;
  const [fr, fg, fb] = GREEN_FILL;
  const [ir, ig, ib] = GREEN_INK;
  for (let i = 0; i < px.length; i += 4) {
    let r = TO_LINEAR[px[i]!]!;
    let g = TO_LINEAR[px[i + 1]!]!;
    let b = TO_LINEAR[px[i + 2]!]!;
    const mat = (1 - smooth(0.62, 0.8, r / (g + 1e-4))) * (1 - smooth(0.92, 1.1, b / (g + 1e-4)));
    if (mat <= 0) continue;
    const grey = greyAdded(Math.min(r, g, b));
    r += grey;
    g += grey;
    b += grey;
    // How much of the pixel is printed line, what colour the light on it is, and how strong.
    const red = r / g / redLight((b / g) * (fg / fb));
    const over = Math.max(0, red * fg - fr);
    const line = Math.min(1, over / (over + Math.max(0.001, ir - red * ig)));
    const green = fg * (1 - line) + ig * line;
    const blueLight = ((b / g) * green) / (fb * (1 - line) + ib * line);
    const light = [redLight(blueLight), 1, blueLight];
    const next = light.map((v, k) => (g / green) * v * (F[k]! * (1 - line) + I[k]! * line));
    const taken = greyTaken(Math.min(...next));
    for (let k = 0; k < 3; k++) px[i + k] = px[i + k]! + (byte(next[k]! - taken) - px[i + k]!) * mat;
  }
}

const hex = (c: string): Rgb => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16)) as Rgb;

async function repaint(url: string, mat: Required<MatLook>): Promise<string> {
  const img = new Image();
  img.src = url;
  await img.decode();
  const canvas = document.createElement('canvas');
  canvas.width = img.naturalWidth;
  canvas.height = img.naturalHeight;
  const ctx = canvas.getContext('2d', { willReadFrequently: true })!;
  ctx.drawImage(img, 0, 0);
  const ink = mat.ink.split(',').map(Number) as Rgb;
  // A band at a time, so the page stays smooth while it happens.
  for (let y = 0; y < canvas.height; y += 160) {
    const band = ctx.getImageData(0, y, canvas.width, Math.min(160, canvas.height - y));
    recolour(band.data, hex(mat.fill), ink);
    ctx.putImageData(band, 0, y);
    await new Promise((r) => setTimeout(r, 0));
  }
  const blob = await new Promise<Blob | null>((r) => canvas.toBlob(r, 'image/jpeg', 0.92));
  if (!blob) throw new Error('no picture');
  return URL.createObjectURL(blob);
}

/** The address of a picture with the visitor's mat in it. Free the ones that start with "blob:". */
export async function matPicture(small: boolean, layer: Layer, night: boolean, mat: MatLook): Promise<string> {
  const url = pictureUrl(small, layer, night);
  if (!mat.fill || !mat.ink) return url;
  try {
    return await repaint(url, { fill: mat.fill, ink: mat.ink });
  } catch (e) {
    console.warn('[desk picture]', e);
    return url; // green rather than nothing
  }
}
