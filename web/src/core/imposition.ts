// Imposition: where each zine page goes on the printed sheet.
// Ported from zinemaker-handoff/app/js/imposition.js (M1).
//
// Pure functions only: no DOM, no canvas, no globals. Inputs are
// (format, pageCount, paper); output is plain data in millimetres with a
// top-left origin. Written to port line-for-line to Dart.
//
// Page numbers are 1-based reading order: 1 = front cover, N = back cover.

import type { FormatKey, PaperKey } from './config.ts';

export interface Size {
  widthMm: number;
  heightMm: number;
}

export interface Cell {
  page: number;
  xMm: number;
  yMm: number;
  widthMm: number;
  heightMm: number;
  rotation: 0 | 180;
}

export interface CutMark {
  kind: 'cut';
  x1Mm: number;
  y1Mm: number;
  x2Mm: number;
  y2Mm: number;
}

export interface Side {
  sheetIndex: number;
  side: 'front' | 'back';
  cells: Cell[];
  marks: CutMark[];
}

export type Duplex = 'single-sided' | 'short-edge';

export interface Imposition {
  format: FormatKey;
  pageCount: number;
  paper: PaperKey;
  sheetWidthMm: number;
  sheetHeightMm: number;
  pageWidthMm: number;
  pageHeightMm: number;
  duplex: Duplex;
  sides: Side[];
}

/** Sheet sizes in millimetres, already landscape (width > height). */
export const PAPER_SIZES_MM: Readonly<Record<PaperKey, Size>> = {
  a4: { widthMm: 297, heightMm: 210 },
  letter: { widthMm: 279.4, heightMm: 215.9 }, // 11 x 8.5 in
  a3: { widthMm: 420, heightMm: 297 },
  a5: { widthMm: 210, heightMm: 148 },
};

export const FORMAT_MINI = 'mini';
export const FORMAT_BOOKLET = 'booklet';

export function sheetSize(paper: PaperKey): Size {
  const size = PAPER_SIZES_MM[paper];
  if (!size) throw new Error(`Unknown paper size: ${paper}`);
  return { widthMm: size.widthMm, heightMm: size.heightMm };
}

/** Size of one finished zine page (portrait) for a format on a paper. */
export function pageSize(format: FormatKey, paper: PaperKey): Size {
  const sheet = sheetSize(paper);
  if (format === FORMAT_MINI) {
    // 4 columns x 2 rows on one side of the sheet.
    return { widthMm: sheet.widthMm / 4, heightMm: sheet.heightMm / 2 };
  }
  if (format === FORMAT_BOOKLET) {
    // Each sheet side holds two pages; folded in half along the short axis.
    return { widthMm: sheet.widthMm / 2, heightMm: sheet.heightMm };
  }
  throw new Error(`Unknown format: ${format}`);
}

export function validatePageCount(format: FormatKey, pageCount: number): void {
  if (!Number.isInteger(pageCount)) throw new Error('Page count must be a whole number');
  if (format === FORMAT_MINI) {
    if (pageCount !== 8) throw new Error('A mini-zine always has 8 pages');
    return;
  }
  if (format === FORMAT_BOOKLET) {
    if (pageCount < 4 || pageCount % 4 !== 0) {
      throw new Error('A booklet needs a page count that is a multiple of 4');
    }
    return;
  }
  throw new Error(`Unknown format: ${format}`);
}

/**
 * Mini-zine: one landscape sheet, single-sided, 2 rows x 4 columns.
 *   Top row (rotated 180°), left to right: 5, 4, 3, 2
 *   Bottom row, left to right:             6, 7, 8, 1
 * Cut: horizontal centre line across the middle two columns only.
 */
export function imposeMini(paper: PaperKey): Imposition {
  const sheet = sheetSize(paper);
  const page = pageSize(FORMAT_MINI, paper);
  const topRow = [5, 4, 3, 2];
  const bottomRow = [6, 7, 8, 1];
  const cells: Cell[] = [];
  for (let col = 0; col < 4; col++) {
    cells.push({
      page: topRow[col]!,
      xMm: col * page.widthMm,
      yMm: 0,
      widthMm: page.widthMm,
      heightMm: page.heightMm,
      rotation: 180,
    });
  }
  for (let col = 0; col < 4; col++) {
    cells.push({
      page: bottomRow[col]!,
      xMm: col * page.widthMm,
      yMm: page.heightMm,
      widthMm: page.widthMm,
      heightMm: page.heightMm,
      rotation: 0,
    });
  }
  const cut: CutMark = {
    kind: 'cut',
    x1Mm: page.widthMm,
    y1Mm: sheet.heightMm / 2,
    x2Mm: page.widthMm * 3,
    y2Mm: sheet.heightMm / 2,
  };
  return {
    format: FORMAT_MINI,
    pageCount: 8,
    paper,
    sheetWidthMm: sheet.widthMm,
    sheetHeightMm: sheet.heightMm,
    pageWidthMm: page.widthMm,
    pageHeightMm: page.heightMm,
    duplex: 'single-sided',
    sides: [{ sheetIndex: 0, side: 'front', cells, marks: [cut] }],
  };
}

/**
 * Saddle-stitched booklet: N pages (multiple of 4) on N/4 landscape sheets,
 * two pages per side. For sheet i (from 0):
 *   front: left = N - 2i,  right = 1 + 2i
 *   back:  left = 2 + 2i,  right = N - 1 - 2i
 * Sides are returned in print order: s0 front, s0 back, s1 front, ...
 * Print double-sided, flip on short edge.
 */
export function imposeBooklet(pageCount: number, paper: PaperKey): Imposition {
  validatePageCount(FORMAT_BOOKLET, pageCount);
  const sheet = sheetSize(paper);
  const page = pageSize(FORMAT_BOOKLET, paper);
  const sheets = pageCount / 4;
  const sides: Side[] = [];
  const cell = (pageNumber: number, col: number): Cell => ({
    page: pageNumber,
    xMm: col * page.widthMm,
    yMm: 0,
    widthMm: page.widthMm,
    heightMm: page.heightMm,
    rotation: 0,
  });
  for (let i = 0; i < sheets; i++) {
    sides.push({
      sheetIndex: i,
      side: 'front',
      cells: [cell(pageCount - 2 * i, 0), cell(1 + 2 * i, 1)],
      marks: [],
    });
    sides.push({
      sheetIndex: i,
      side: 'back',
      cells: [cell(2 + 2 * i, 0), cell(pageCount - 1 - 2 * i, 1)],
      marks: [],
    });
  }
  return {
    format: FORMAT_BOOKLET,
    pageCount,
    paper,
    sheetWidthMm: sheet.widthMm,
    sheetHeightMm: sheet.heightMm,
    pageWidthMm: page.widthMm,
    pageHeightMm: page.heightMm,
    duplex: 'short-edge',
    sides,
  };
}

/** Entry point: format + page count + paper in, sheet positions out. */
export function impose(format: FormatKey, pageCount: number, paper: PaperKey): Imposition {
  validatePageCount(format, pageCount);
  if (format === FORMAT_MINI) return imposeMini(paper);
  return imposeBooklet(pageCount, paper);
}

/** Number of physical sheets needed. */
export function sheetCount(format: FormatKey, pageCount: number): number {
  validatePageCount(format, pageCount);
  return format === FORMAT_MINI ? 1 : pageCount / 4;
}

/**
 * Reading spreads for the editor strip: [[1], [2,3], [4,5], ..., [N]].
 * Same for both formats (a folded mini-zine reads like a tiny booklet).
 */
export function readingSpreads(pageCount: number): number[][] {
  const spreads: number[][] = [[1]];
  for (let p = 2; p < pageCount; p += 2) spreads.push([p, p + 1]);
  spreads.push([pageCount]);
  return spreads;
}

/**
 * Leaves of the folded zine for the 3D preview: leaf k has page 2k+1 on its
 * front and 2k+2 on its back. Leaf 0 front = cover, last leaf back = back cover.
 */
export function leaves(pageCount: number): Array<{ front: number; back: number }> {
  const out: Array<{ front: number; back: number }> = [];
  for (let k = 0; k < pageCount / 2; k++) out.push({ front: 2 * k + 1, back: 2 * k + 2 });
  return out;
}

/** Plain-language print settings for a format. */
/** Optional "what you'll need" list for putting a printed zine together. */
export function suppliesFor(format: FormatKey): string[] {
  const common = ['A printer and paper', 'A ruler, to crease the folds'];
  if (format === FORMAT_MINI) return [...common, 'Scissors, for the one cut', 'A glue stick, if a corner needs sticking down'];
  return [...common, 'A stapler (a long-reach one is easiest)', 'Scissors or a paper trimmer, to tidy the edges', 'A glue stick, if a page needs sticking down'];
}

export function printInstructions(format: FormatKey): { duplex: Duplex; steps: string[] } {
  if (format === FORMAT_MINI) {
    return {
      duplex: 'single-sided',
      steps: [
        'Print on one side only, landscape.',
        'Scale: 100% / Actual size (turn off "Fit to page").',
      ],
    };
  }
  return {
    duplex: 'short-edge',
    steps: [
      'Print double-sided, "flip on short edge", landscape.',
      'Scale: 100% / Actual size (turn off "Fit to page").',
      'Keep the sheets in the order they print.',
    ],
  };
}
