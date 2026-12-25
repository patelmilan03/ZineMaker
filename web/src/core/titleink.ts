// Black or white for a cover title written straight on a photo (#249).
// Pure, ported line for line to Dart.
import type { TitleInk } from './model.ts';

const linear = (v: number): number => {
  const s = v / 255;
  return s <= 0.04045 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
};

/** Mean relative luminance of opaque RGBA pixels, 0 (black) to 1 (white). */
export function meanLuminance(rgba: ArrayLike<number>): number {
  let sum = 0;
  for (let i = 0; i + 3 < rgba.length; i += 4) sum += 0.2126 * linear(rgba[i]!) + 0.7152 * linear(rgba[i + 1]!) + 0.0722 * linear(rgba[i + 2]!);
  return rgba.length < 4 ? 0 : sum / Math.floor(rgba.length / 4);
}

/** Whichever of black and white has the higher WCAG contrast with that brightness. */
export function inkOn(luminance: number): TitleInk {
  return (luminance + 0.05) / 0.05 > 1.05 / (luminance + 0.05) ? 'black' : 'white';
}
