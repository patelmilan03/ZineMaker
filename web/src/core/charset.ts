// Characters a zine can print (D13f): exactly the code points Courier Prime
// maps in both shipped weights (latin + latin-ext, D14c). Read with fontTools
// from app/assets/fonts/CourierPrime-{Regular,Bold}.ttf, which M4 merged from
// the same @fontsource 5.3.0 files the web bundles (D15c). Every one of them
// advances 1228/2048 em, so line breaks stay exact on both platforms.
// Pure: no DOM, so it ports line for line to Dart (M6).

/** Inclusive code point ranges. */
export const PRINTABLE_RANGES: ReadonlyArray<readonly [number, number]> = [
  [0x20, 0x7e],
  [0xa0, 0x137],
  [0x139, 0x148],
  [0x14a, 0x17e],
  [0x192, 0x192],
  [0x218, 0x21b],
  [0x237, 0x237],
  [0x2c6, 0x2c7],
  [0x2da, 0x2da],
  [0x2dc, 0x2dd],
  [0x1e80, 0x1e85],
  [0x1ef2, 0x1ef3],
  [0x2013, 0x2014],
  [0x2018, 0x201a],
  [0x201c, 0x201e],
  [0x2020, 0x2020],
  [0x2022, 0x2022],
  [0x2026, 0x2026],
  [0x2032, 0x2033],
  [0x2039, 0x203a],
  [0x2044, 0x2044],
  [0x20a3, 0x20a3],
  [0x20a9, 0x20a9],
  [0x20ac, 0x20ac],
  [0x2122, 0x2122],
  [0x2212, 0x2212],
  [0x2215, 0x2215],
];

// The font also maps U+000D (carriage return); it's counted here but the
// editor stores line breaks as "\n" (see printableOnly).
export const PRINTABLE_COUNT = PRINTABLE_RANGES.reduce((n, [a, b]) => n + b - a + 1, 0) + 1;

export function isPrintable(ch: string): boolean {
  if (ch === '\n') return true;
  const cp = ch.codePointAt(0);
  if (cp === undefined || ch.length > (cp > 0xffff ? 2 : 1)) return false;
  for (const [a, b] of PRINTABLE_RANGES) if (cp >= a && cp <= b) return true;
  return false;
}

/**
 * Keep only what the font can print. Tabs become a space and Windows line
 * breaks become "\n"; anything else the font lacks is dropped.
 */
export function printableOnly(text: string): { text: string; removed: boolean } {
  const norm = text.replace(/\r\n?/g, '\n').replace(/\t/g, ' ');
  let out = '';
  let removed = false;
  for (const ch of norm) {
    if (isPrintable(ch)) out += ch;
    else removed = true;
  }
  return { text: out, removed };
}
