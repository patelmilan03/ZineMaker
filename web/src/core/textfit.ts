// Text wrapping and auto-fit. Ported from zinemaker-handoff/app/js/textfit.js (M1).
// Pure: the caller passes `measureEm(text)`, which returns the text's advance
// width in em (width at font size 1). Measuring in em keeps line breaks
// identical on screen and at 300 DPI.

import { TYPE } from './config.ts';
import { MM_PER_PT, type Box } from './layout.ts';
import { styleAt, type CharEm, type Mark } from './richtext.ts';
import type { BlockAlign } from './config.ts';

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

// ---------------------------------------------------------------- rich text
// The same wrapping rules as wrapText, but every character is measured on
// its own (font advance tables, bold per character), and each line keeps the
// UTF-16 offsets of its words so styles can be drawn and lines justified.
// A line's width is the sum of its words plus one space between each, which
// equals measuring the joined string, so with Courier Prime the lines are
// exactly wrapText's.

/** One word of a line: UTF-16 offsets [start, end) into the block's text. */
export type RichWord = [number, number];

export interface RichLine {
  text: string; // the words joined by single spaces (what wrapText returns)
  words: RichWord[];
  /** Offset of the space measured before each word (-1 for the first). */
  spaces: number[];
  paraEnd: boolean; // last line of a paragraph: never justified
}

export interface RichTextLayout extends TextLayout {
  rich: RichLine[];
}

interface Cp {
  cp: number;
  i: number; // UTF-16 offset
  n: number; // UTF-16 length
}

export function codePointsOf(text: string, from: number, to: number): Cp[] {
  const out: Cp[] = [];
  let i = from;
  while (i < to) {
    const cp = text.codePointAt(i)!;
    const n = cp > 0xffff ? 2 : 1;
    out.push({ cp, i, n });
    i += n;
  }
  return out;
}

export function wrapRich(text: string, maxEm: number, charEm: CharEm): RichLine[] {
  const lines: RichLine[] = [];
  const str = String(text);
  const width = (c: Cp) => (c.cp === 13 ? 0 : charEm(c.cp, c.i));
  const textOf = (words: RichWord[]) => words.map(([a, b]) => str.slice(a, b).replace(/\r/g, '')).join(' ');
  let paraStart = 0;
  while (paraStart <= str.length) {
    let paraEnd = str.indexOf('\n', paraStart);
    if (paraEnd < 0) paraEnd = str.length;
    const para = str.slice(paraStart, paraEnd).replace(/\r/g, '');
    if (para.trim() === '') {
      lines.push({ text: '', words: [], spaces: [], paraEnd: true });
    } else {
      // Words: runs of anything but ' ', with the space before each.
      const words: { cps: Cp[]; space: number }[] = [];
      let cur: Cp[] = [];
      let space = -1;
      let pendingSpace = -1;
      for (const c of codePointsOf(str, paraStart, paraEnd)) {
        if (c.cp === 32) {
          if (cur.length) {
            words.push({ cps: cur, space });
            cur = [];
          }
          if (pendingSpace < 0) pendingSpace = c.i;
          continue;
        }
        if (cur.length === 0) {
          space = words.length === 0 ? -1 : pendingSpace;
          pendingSpace = -1;
        }
        cur.push(c);
      }
      if (cur.length) words.push({ cps: cur, space });
      // A word is never only "\r"s here only if the paragraph had text.
      let line: RichWord[] = [];
      let spaces: number[] = [];
      let lineW = 0;
      const push = () => {
        lines.push({ text: textOf(line), words: line, spaces, paraEnd: false });
      };
      for (const w of words) {
        let wordW = 0;
        for (const c of w.cps) wordW += width(c);
        const start = w.cps[0]!.i;
        const last = w.cps[w.cps.length - 1]!;
        const end = last.i + last.n;
        if (line.length) {
          const spaceW = charEm(32, w.space);
          const candidate = lineW + spaceW + wordW;
          if (candidate <= maxEm) {
            line.push([start, end]);
            spaces.push(w.space);
            lineW = candidate;
            continue;
          }
          push();
        } else if (wordW <= maxEm) {
          line = [[start, end]];
          spaces = [-1];
          lineW = wordW;
          continue;
        }
        line = [];
        spaces = [];
        lineW = 0;
        if (wordW > maxEm) {
          // A single word longer than the line: break it by characters.
          let a = start;
          let chunkW = 0;
          let chunkEnd = start;
          for (const c of w.cps) {
            const cw = width(c);
            if (chunkW + cw > maxEm && chunkEnd > a) {
              lines.push({ text: textOf([[a, chunkEnd]]), words: [[a, chunkEnd]], spaces: [-1], paraEnd: false });
              a = c.i;
              chunkW = cw;
            } else {
              chunkW += cw;
            }
            chunkEnd = c.i + c.n;
          }
          line = [[a, chunkEnd]];
          spaces = [-1];
          lineW = chunkW;
        } else {
          line = [[start, end]];
          spaces = [-1];
          lineW = wordW;
        }
      }
      lines.push({ text: textOf(line), words: line, spaces, paraEnd: true });
    }
    paraStart = paraEnd + 1;
  }
  while (lines.length > 1 && lines[lines.length - 1]!.text === '') lines.pop();
  return lines;
}

/** Width of a rich line in em (words plus the spaces between them). */
export function richLineEm(text: string, line: RichLine, charEm: CharEm): number {
  let w = 0;
  line.words.forEach(([a, b], k) => {
    if (k > 0) w += charEm(32, line.spaces[k]!);
    for (const c of codePointsOf(text, a, b)) w += c.cp === 13 ? 0 : charEm(c.cp, c.i);
  });
  return w;
}

export function layoutRichAt(text: string, box: Box, sizePt: number, lineHeight: number, charEm: CharEm): RichTextLayout {
  const sizeMm = sizePt * MM_PER_PT;
  const rich = wrapRich(text, box.w / sizeMm, charEm);
  const lineMm = sizeMm * lineHeight;
  const heightMm = rich.length * lineMm;
  return { lines: rich.map((l) => l.text), rich, sizePt, sizeMm, lineMm, heightMm, fits: heightMm <= box.h + 0.01 };
}

/** fitText for rich text: same search, same results with Courier Prime. */
export function fitRichText(
  text: string,
  box: Box,
  minPt: number,
  maxPt: number,
  lineHeight: number,
  charEm: CharEm,
  maxLines = Infinity,
): RichTextLayout {
  const ok = (r: RichTextLayout) => r.fits && r.lines.length <= maxLines;
  const top = layoutRichAt(text, box, maxPt, lineHeight, charEm);
  if (ok(top)) return top;
  const bottom = layoutRichAt(text, box, minPt, lineHeight, charEm);
  if (!ok(bottom)) return { ...bottom, fits: false };
  let lo = Math.round(minPt * 4);
  let hi = Math.round(maxPt * 4);
  let best = bottom;
  while (lo <= hi) {
    const mid = (lo + hi) >> 1;
    const r = layoutRichAt(text, box, mid / 4, lineHeight, charEm);
    if (ok(r)) {
      best = r;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return best;
}

/** A piece of a line drawn in one style, positioned in mm. */
export interface TextRun {
  text: string;
  x: number; // left edge, mm
  w: number; // advance width, mm
  bold: boolean;
  italic: boolean;
  underline: boolean;
}

export interface RunOptions {
  align: BlockAlign;
  x: number; // box left, mm
  w: number; // box width, mm
  sizeMm: number;
  charEm: CharEm;
  marks: readonly Mark[];
  baseBold: boolean;
}

/**
 * Splits a laid-out line into style runs and places them: left, centre or
 * right inside the box, or justified (extra width shared between the
 * spaces; the last line of a paragraph stays left). Both platforms draw
 * exactly these runs, so print matches the screen.
 */
export function lineRuns(text: string, line: RichLine, o: RunOptions): TextRun[] {
  const em = richLineEm(text, line, o.charEm);
  const free = o.w - em * o.sizeMm;
  let x = o.x;
  let gapExtra = 0;
  if (o.align === 'center') x += free / 2;
  else if (o.align === 'right') x += free;
  else if (o.align === 'justify' && !line.paraEnd && line.words.length > 1 && free > 0) gapExtra = free / (line.words.length - 1);
  const runs: TextRun[] = [];
  line.words.forEach(([a, b], k) => {
    if (k > 0) {
      const si = line.spaces[k]!;
      const w = o.charEm(32, si) * o.sizeMm + gapExtra;
      const st = styleAt(o.marks, si);
      if (st.underline && styleAt(o.marks, a).underline) {
        runs.push({ text: ' ', x, w, bold: o.baseBold !== st.bold, italic: st.italic, underline: true });
      }
      x += w;
    }
    let run: TextRun | null = null;
    for (const c of codePointsOf(text, a, b)) {
      if (c.cp === 13) continue;
      const st = styleAt(o.marks, c.i);
      const bold = o.baseBold !== st.bold;
      const w = o.charEm(c.cp, c.i) * o.sizeMm;
      const ch = String.fromCodePoint(c.cp);
      if (run && run.bold === bold && run.italic === st.italic && run.underline === st.underline) {
        run.text += ch;
        run.w += w;
      } else {
        run = { text: ch, x, w, bold, italic: st.italic, underline: st.underline };
        runs.push(run);
      }
      x += w;
    }
  });
  return runs;
}
