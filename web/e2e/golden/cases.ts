// The golden zines for M3 (D14e). The same definitions feed the frozen demo
// and our pipeline, so any difference in the PDFs comes from the code.
import { createZine, newPhoto, setPageBleed, setPageStyle, setSpanSpread, swapLayout, type Page, type Photo, type Zine } from '../../src/core/model.ts';
import { STICKERS, type Sticker } from '../../src/core/decor.ts';
import type { FontId, FormatKey, PaperKey, PatternKey, BackgroundSettings } from '../../src/core/config.ts';

export const TEST_IMAGES = ['portrait.png', 'landscape.png', 'square.png', 'small.png'] as const;
export type TestImage = (typeof TEST_IMAGES)[number];

export interface GoldenCase {
  name: string;
  zine: Zine;
  test: boolean; // fold test sheet instead of content
  /** Not in the frozen demo: the web and the app are checked against shared/goldens. */
  newer?: boolean;
}

const NOW = 1764201600000;
const deps = (id: string) => ({ now: () => NOW, newId: () => id });

// Text from the demo's sample zines, reused across the longer booklets.
const CAPTIONS = [
  'Left the house at eleven. The street was quieter than my head.',
  'Circles are squares that stopped worrying.',
  'The tide came in faster than the plan.',
  'Evening. The hills turn the colour of tea.',
  'Home by one. Shoes off, head clear.',
];
const BODIES = [
  'Some streets only make sense after dark. The bakery shutters are down, the bus stop glows like a small aquarium, and every lit window is a tiny stage. I walk until my thoughts get quiet enough to hear the city hum.',
  'A study in overlapping shapes. Pink over blue makes a colour that has no name yet. Yellow over everything makes it louder.',
  'Morning: fog on the lower field, light like milk. Counted eleven kinds of green before breakfast.',
];
const BACK_LINES = ['Printed on a Tuesday.', 'Made with paper, scissors and patience.'];

// Photo transforms cycled over the photo pages: Fill and Fit, turns, fine
// rotation, zoom and pan, so the photo maths is exercised on paper.
const TRANSFORMS: Array<Partial<Photo>> = [
  {},
  { mode: 'fit' },
  { quarter: 1, fine: 7.5, zoom: 1.4, panX: 0.2, panY: -0.15 },
  { mode: 'fit', quarter: 3, zoom: 1.8, panX: -0.3, panY: 0.1 },
  { fine: -12, zoom: 2.2, panX: -0.4, panY: 0.35 },
];

function photo(i: number, extra: Partial<Photo> = {}): Photo {
  return { ...newPhoto(TEST_IMAGES[i % TEST_IMAGES.length]!), ...TRANSFORMS[i % TRANSFORMS.length], ...extra };
}

function setPage(zine: Zine, pageNumber: number, fields: Partial<Page>): void {
  Object.assign(zine.pages[pageNumber - 1]!, fields);
}

/** A filled zine: photos on photo pages, captions and full text alternating, a back line. */
function filled(
  name: string,
  format: FormatKey,
  pageCount: number,
  paper: PaperKey,
  opts: { background?: PatternKey; bg?: Partial<BackgroundSettings>; photo?: Partial<Photo> } = {},
): Zine {
  const z = createZine({ format, pageCount, paper, name, background: opts.background ?? 'none' }, deps(`z-${name}`));
  if (opts.bg) z.background = { ...z.background, ...opts.bg };
  let photos = 0;
  let texts = 0;
  for (let p = 1; p <= pageCount; p++) {
    if (p === 1) {
      setPage(z, 1, { photo: photo(photos++, opts.photo) });
    } else if (p === pageCount) {
      setPage(z, p, { backMode: 'text', backText: BACK_LINES[pageCount % BACK_LINES.length]! });
    } else if (p % 2 === 0) {
      setPage(z, p, { photo: photo(photos++, opts.photo) });
    } else {
      const t = texts++;
      if (t % 2 === 0) setPage(z, p, { textMode: 'caption', caption: CAPTIONS[t % CAPTIONS.length]! });
      else setPage(z, p, { textMode: 'full', body: BODIES[t % BODIES.length]! });
    }
  }
  return z;
}

export function goldenCases(): GoldenCase[] {
  const cases: GoldenCase[] = [];
  for (const paper of ['a4', 'letter'] as const) {
    cases.push({ name: `mini-${paper}`, zine: filled('Night Walks', 'mini', 8, paper), test: false });
  }
  for (const n of [8, 12, 16, 20]) {
    for (const paper of ['a4', 'letter'] as const) {
      cases.push({ name: `booklet-${n}-${paper}`, zine: filled(`Field Notes ${n}`, 'booklet', n, paper), test: false });
    }
  }
  cases.push({
    name: 'squares-fit-booklet-8-a4',
    zine: filled('Soft Geometry', 'booklet', 8, 'a4', { background: 'squares', photo: { mode: 'fit' } }),
    test: false,
  });
  const dots = filled('Dots and Mats', 'mini', 8, 'letter', {
    background: 'dots',
    bg: { photoMat: 'plain', color: 'blue', spacingMm: 4, opacity: 0.8 },
  });
  setPage(dots, 2, { photo: photo(1, { mode: 'fit' }) });
  setPage(dots, 4, { photo: photo(2, { mode: 'fill', quarter: 1, fine: 20, zoom: 2.5, panX: 0.5, panY: -0.5 }), background: 'squares' });
  setPage(dots, 6, { background: 'none' });
  cases.push({ name: 'dots-plain-mat-mini-letter', zine: dots, test: false });
  const text = swapLayout(filled('A Very Long Road Trip Through Three Countries', 'booklet', 12, 'letter'));
  for (let p = 2; p < 12; p++) {
    if (text.pages[p - 1]!.photo === null) setPage(text, p, { textMode: 'full', body: `${BODIES.join('\n\n')}\n\n${BODIES[0]}` });
  }
  cases.push({ name: 'full-text-text-left-booklet-12-letter', zine: text, test: false });
  cases.push({ name: 'test-sheet-mini-a4', zine: filled('Night Walks', 'mini', 8, 'a4'), test: true });
  cases.push({ name: 'test-sheet-booklet-16-letter', zine: filled('Field Notes 16', 'booklet', 16, 'letter'), test: true });
  // Cover titles on a label: one line, and a long one in another font and size.
  const label = (z: Zine, font?: FontId): Zine => {
    z.pages[0]!.bleed = true;
    if (font) z.pages[0]!.textStyle = { font };
    return z;
  };
  cases.push({ name: 'label-title-mini-a4', zine: label(filled('Night Walks', 'mini', 8, 'a4')), test: false, newer: true });
  cases.push({
    name: 'label-title-booklet-8-letter',
    zine: label(filled('A Very Long Road Trip Through Three Countries', 'booklet', 8, 'letter'), 'condensed'),
    test: false,
    newer: true,
  });
  // One photo across two facing pages: Fit, Fill zoomed and turned, and edge to edge.
  const spanning = (z: Zine): Zine => {
    setPage(z, 2, { photo: photo(1, { mode: 'fit' }) });
    setPage(z, 4, { photo: photo(1, { mode: 'fill', quarter: 2, fine: 6, zoom: 1.5, panX: 0.1, panY: -0.1 }) });
    setPage(z, 6, { photo: photo(0, { mode: 'fill' }) });
    for (const p of [2, 4, 6]) z = setSpanSpread(z, p, true);
    return setPageBleed(z, 7, true);
  };
  cases.push({ name: 'photo-across-mini-a4', zine: spanning(filled('Night Walks', 'mini', 8, 'a4', { background: 'dots', bg: { photoMat: 'plain' } })), test: false, newer: true });
  cases.push({ name: 'photo-across-booklet-8-letter', zine: spanning(filled('Field Notes 8', 'booklet', 8, 'letter')), test: false, newer: true });
  // Every photo look: on the cover, on pages and in an added box.
  const looks = filled('Four Looks', 'booklet', 8, 'letter');
  setPage(looks, 1, { photo: photo(0, { look: 'bw' }) });
  setPage(looks, 2, { photo: photo(1, { look: 'halftone' }) });
  setPage(looks, 4, { photo: photo(0, { look: 'riso', dot: 0.7, inks: 1 }) });
  setPage(looks, 6, { photo: photo(1, { look: 'grain', mode: 'fill' }) });
  setPage(looks, 7, { textMode: 'blank', items: [{ id: 'box', kind: 'photo', x: 0.1, y: 0.2, w: 0.8, h: 0.5, rotation: 0, photo: photo(0, { look: 'riso', dot: 0 }) }] });
  cases.push({ name: 'photo-looks-booklet-8-letter', zine: looks, test: false, newer: true });
  // Every sticker, in its own colour and in another one, and every drawing tool.
  const decor = filled('Cut and Paste', 'mini', 8, 'a4');
  const rows = (kinds: readonly string[], cols: number, w: number, h: number, color?: string): Sticker[] =>
    kinds.map((kind, i) => ({
      id: kind,
      kind,
      x: 0.05 + ((i % cols) * 0.9) / cols,
      y: 0.05 + Math.floor(i / cols) * (h + 0.03),
      w,
      h,
      rotation: (i * 17) % 40,
      ...(color && { color }),
    }));
  const wave = (dy: number) => Array.from({ length: 24 }, (_, i) => (i % 2 ? dy + 0.05 * Math.sin(i / 2) : 0.1 + i * 0.035));
  setPage(decor, 2, { stickers: rows(STICKERS.tape, 2, 0.4, 0.08) });
  setPage(decor, 3, { textMode: 'blank', stickers: rows([...STICKERS.stamps, ...STICKERS.shapes], 3, 0.26, 0.18) });
  setPage(decor, 4, { stickers: rows([...STICKERS.stamps, ...STICKERS.shapes, 'tape-pink'], 4, 0.2, 0.14, '#0b4a3e') });
  setPage(decor, 5, { textMode: 'blank', stickers: rows(STICKERS.letters, 6, 0.12, 0.09) });
  setPage(decor, 6, {
    drawing: [
      { tool: 'marker', color: '#f7e65a', width: 0.05, points: wave(0.3) },
      { tool: 'pen', color: '#b3134f', width: 0.016, points: wave(0.45) },
      { tool: 'pencil', color: '#141614', width: 0.016, points: wave(0.6) },
      { tool: 'pen', color: '#1f4fb8', width: 0.05, points: [0.5, 0.8] },
    ],
  });
  cases.push({ name: 'stickers-drawing-mini-a4', zine: decor, test: false, newer: true });
  // Several photos on a page (#250): each layout, with Fit, turns and an empty place, which prints as paper.
  const layouts = (z: Zine): Zine => {
    (['four', 'bigSmall', 'stacked', 'sideBySide'] as const).forEach((style, i) => {
      const p = i + 2;
      z = setPageStyle(z, p, style);
      setPage(z, p, { photo: photo(i) });
      z.pages[p - 1]!.items = z.pages[p - 1]!.items!.map((it, n) => ({ ...it, id: `i${p}${n}`, photo: n === 2 ? null : photo(i + n + 1) }));
    });
    return z;
  };
  cases.push({ name: 'photo-layouts-mini-a4', zine: layouts(filled('Night Walks', 'mini', 8, 'a4')), test: false, newer: true });
  cases.push({ name: 'photo-layouts-booklet-8-letter', zine: layouts(filled('Field Notes 8', 'booklet', 8, 'letter')), test: false, newer: true });
  // Black lettering straight on a full-page cover photo (#249), hollow and solid.
  const black = (z: Zine, titleStyle?: 'white'): Zine => {
    z.pages[0]!.bleed = true;
    z.titleInk = 'black';
    if (titleStyle) z.titleStyle = titleStyle;
    else delete z.titleStyle;
    return z;
  };
  cases.push({ name: 'black-title-mini-a4', zine: black(filled('Night Walks', 'mini', 8, 'a4'), 'white'), test: false, newer: true });
  cases.push({ name: 'black-title-booklet-8-letter', zine: black(filled('Field Notes 8', 'booklet', 8, 'letter')), test: false, newer: true });
  return cases;
}

export function goldenCase(name: string): GoldenCase {
  const c = goldenCases().find((x) => x.name === name);
  if (!c) throw new Error(`Unknown golden case ${name}`);
  return c;
}
