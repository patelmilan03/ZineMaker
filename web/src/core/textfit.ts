// Text wrapping and auto-fit. Ported from zinemaker-handoff/app/js/textfit.js (M1).
// Pure: the caller passes `measureEm(text)`, which returns the text's advance
// width in em (width at font size 1). Measuring in em keeps line breaks
// identical on screen and at 300 DPI.

import { TYPE } from './config.ts';
import { MM_PER_PT, type Box } from './layout.ts';

export type MeasureEm = (text: string) => number;

export interface TextLayout {
  lines: string[];
  sizePt: number;
  sizeMm: number;
  lineMm: number;
  heightMm: number;
  fits: boolean;
}

/**
 * Courier Prime width: a fixed advance per code point, regular and bold
 * (D11e). Used on both platforms so line breaks never depend on a text
 * engine. Glyphs Courier Prime lacks (emoji, CJK) are an open question for M3.
 */
export const courierMeasureEm: MeasureEm = (text) => {
  let n = 0;
  for (const _ of text) n++;
  return n * TYPE.advanceEm;
};

/** Wrap text into lines no wider than maxEm. Honours explicit newlines. */
export function wrapText(text: string, maxEm: number, measureEm: MeasureEm): string[] {
  const lines: string[] = [];
  const paragraphs = String(text).replace(/\r/g, '').split('\n');
  for (const para of paragraphs) {
    if (para.trim() === '') {
      lines.push('');
      continue;
    }
    const words = para.split(/ +/).filter((w) => w.length > 0);
    let line = '';
    for (const word of words) {
      const candidate = line ? `${line} ${word}` : word;
      if (measureEm(candidate) <= maxEm) {
        line = candidate;
        continue;
      }
      if (line) lines.push(line);
      // A single word longer than the line: break it by characters.
      if (measureEm(word) > maxEm) {
        let chunk = '';
        for (const ch of word) {
          if (measureEm(chunk + ch) > maxEm && chunk) {
            lines.push(chunk);
            chunk = ch;
          } else {
            chunk += ch;
          }
        }
        line = chunk;
      } else {
        line = word;
      }
    }
    lines.push(line);
  }
  // Trailing empty lines add height but no ink: drop them.
  while (lines.length > 1 && lines[lines.length - 1] === '') lines.pop();
  return lines;
}

/** Lay text out at a fixed size inside a box (mm). */
export function layoutAt(text: string, box: Box, sizePt: number, lineHeight: number, measureEm: MeasureEm): TextLayout {
  const sizeMm = sizePt * MM_PER_PT;
  const lines = wrapText(text, box.w / sizeMm, measureEm);
  const lineMm = sizeMm * lineHeight;
  const heightMm = lines.length * lineMm;
  return { lines, sizePt, sizeMm, lineMm, heightMm, fits: heightMm <= box.h + 0.01 };
}

/**
 * Largest size between min and max (step 0.25pt) at which the text fits.
 * If even the minimum overflows, returns the minimum with fits=false.
 */
export function fitText(
  text: string,
  box: Box,
  minPt: number,
  maxPt: number,
  lineHeight: number,
  measureEm: MeasureEm,
  maxLines = Infinity,
): TextLayout {
  const ok = (r: TextLayout) => r.fits && r.lines.length <= maxLines;
  const top = layoutAt(text, box, maxPt, lineHeight, measureEm);
  if (ok(top)) return top;
  const bottom = layoutAt(text, box, minPt, lineHeight, measureEm);
  if (!ok(bottom)) return { ...bottom, fits: false };
  let lo = Math.round(minPt * 4);
  let hi = Math.round(maxPt * 4);
  let best = bottom;
  while (lo <= hi) {
    const mid = (lo + hi) >> 1;
    const r = layoutAt(text, box, mid / 4, lineHeight, measureEm);
    if (ok(r)) {
      best = r;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return best;
}
