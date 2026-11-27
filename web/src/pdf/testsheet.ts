// The fold test sheet's 5 cm check line (free-vs-pro log; placement D14g).
// Drawn on every test-sheet side: a 50.00 mm horizontal line with end
// ticks, centred, 12 mm above the bottom edge, with a caption above it.
// Millimetres, top-left origin, like the imposition.

export const CHECK_LINE_MM = 50;
const LINE_FROM_BOTTOM_MM = 12;
const TICK_MM = 3;
const CAPTION_GAP_MM = 2.5;

export interface MmLine {
  x1Mm: number;
  y1Mm: number;
  x2Mm: number;
  y2Mm: number;
}

export interface CheckLine {
  line: MmLine;
  ticks: MmLine[];
  caption: string;
  /** Caption baseline, centred on the line. */
  captionXMm: number;
  captionYMm: number;
}

export function checkLine(sheetWidthMm: number, sheetHeightMm: number): CheckLine {
  const x1 = (sheetWidthMm - CHECK_LINE_MM) / 2;
  const x2 = x1 + CHECK_LINE_MM;
  const y = sheetHeightMm - LINE_FROM_BOTTOM_MM;
  const tick = (x: number): MmLine => ({ x1Mm: x, y1Mm: y - TICK_MM / 2, x2Mm: x, y2Mm: y + TICK_MM / 2 });
  return {
    line: { x1Mm: x1, y1Mm: y, x2Mm: x2, y2Mm: y },
    ticks: [tick(x1), tick(x2)],
    caption: '5 cm: if this measures 5 cm, you printed at 100%',
    captionXMm: sheetWidthMm / 2,
    captionYMm: y - TICK_MM / 2 - CAPTION_GAP_MM,
  };
}
