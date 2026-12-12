// Rich text for text blocks: alignment and font per block, bold / italic /
// underline per character range ("marks"). The words themselves stay plain
// strings, so the character limits, old zines and every reader that ignores
// styling keep working; marks are UTF-16 offsets into that string.
// Pure: ports line for line to Dart (rich_text.dart).

import { FONTS, DEFAULT_FONT, type BlockAlign, type FontId } from './config.ts';
import { PRINTABLE_RANGES } from './charset.ts';
import { FONT_ADVANCES } from './fontmetrics.ts';

export type TextField = 'title' | 'caption' | 'body' | 'backText';
export const TEXT_FIELDS: readonly TextField[] = ['title', 'caption', 'body', 'backText'];

export type MarkFlag = 'bold' | 'italic' | 'underline';
export const MARK_FLAGS: readonly MarkFlag[] = ['bold', 'italic', 'underline'];

/** Characters [start, end) carry every flag that is present (always true). */
export interface Mark {
  start: number;
  end: number;
  bold?: true;
  italic?: true;
  underline?: true;
}

export type TextMarks = Partial<Record<TextField, Mark[]>>;

/** Stored on a page only when something differs from the default. */
export interface TextStyle {
  align?: BlockAlign; // missing = the block's usual alignment
  font?: FontId; // missing = DEFAULT_FONT
  marks?: TextMarks; // missing = plain text
}

export interface CharStyle {
  bold: boolean;
  italic: boolean;
  underline: boolean;
}

const PLAIN: CharStyle = { bold: false, italic: false, underline: false };

/** Bit flags per UTF-16 unit: 1 bold, 2 italic, 4 underline. */
const BIT: Record<MarkFlag, number> = { bold: 1, italic: 2, underline: 4 };

function flagsOf(length: number, marks: readonly Mark[] | undefined): number[] {
  const f = new Array<number>(length).fill(0);
  for (const m of marks ?? []) {
    let bits = 0;
    if (m.bold) bits |= 1;
    if (m.italic) bits |= 2;
    if (m.underline) bits |= 4;
    const end = Math.min(m.end, length);
    for (let i = Math.max(0, m.start); i < end; i++) f[i]! |= bits;
  }
  return f;
}

/** Sorted, non-overlapping, merged marks; never a mark without flags. */
function marksOf(flags: readonly number[]): Mark[] {
  const out: Mark[] = [];
  let i = 0;
  while (i < flags.length) {
    const bits = flags[i]!;
    let j = i + 1;
    while (j < flags.length && flags[j] === bits) j++;
    if (bits !== 0) {
      const m: Mark = { start: i, end: j };
      if (bits & 1) m.bold = true;
      if (bits & 2) m.italic = true;
      if (bits & 4) m.underline = true;
      out.push(m);
    }
    i = j;
  }
  return out;
}

/** Marks clipped to the text and normalised. */
export function normalizeMarks(text: string, marks: readonly Mark[] | undefined): Mark[] {
  return marksOf(flagsOf(text.length, marks));
}

/** Style of the UTF-16 unit at [index]. */
export function styleAt(marks: readonly Mark[] | undefined, index: number): CharStyle {
  for (const m of marks ?? []) {
    if (index >= m.start && index < m.end) {
      return { bold: Boolean(m.bold), italic: Boolean(m.italic), underline: Boolean(m.underline) };
    }
  }
  return PLAIN;
}

const isWordChar = (c: string) => c !== ' ' && c !== '\n' && c !== '\r' && c !== '\t';

/** The word around a caret (start == end) or the selection itself. */
export function wordRange(text: string, start: number, end: number): [number, number] {
  if (start !== end) return [Math.min(start, end), Math.max(start, end)];
  let a = start;
  let b = start;
  while (a > 0 && isWordChar(text[a - 1]!)) a--;
  while (b < text.length && isWordChar(text[b]!)) b++;
  return [a, b];
}

/** True if every character in [start, end) (or the caret's word) has [flag]. */
export function hasMark(text: string, marks: readonly Mark[] | undefined, start: number, end: number, flag: MarkFlag): boolean {
  const [a, b] = wordRange(text, start, end);
  if (a >= b) return false;
  const f = flagsOf(text.length, marks);
  for (let i = a; i < b; i++) if (!(f[i]! & BIT[flag])) return false;
  return true;
}

/**
 * Turn [flag] on for the selection (or the caret's word), or off when every
 * character there already has it.
 */
export function toggleMark(text: string, marks: readonly Mark[] | undefined, start: number, end: number, flag: MarkFlag): Mark[] {
  const [a, b] = wordRange(text, start, end);
  const f = flagsOf(text.length, marks);
  if (a >= b) return marksOf(f);
  const on = !hasMark(text, marks, a, b, flag);
  for (let i = a; i < b; i++) f[i] = on ? f[i]! | BIT[flag] : f[i]! & ~BIT[flag];
  return marksOf(f);
}

/**
 * Carry marks across an edit from [before] to [after]: the unchanged start
 * and end keep their styles, typed characters take the style of the
 * character just before them.
 */
export function rebaseMarks(before: string, after: string, marks: readonly Mark[] | undefined): Mark[] {
  if (!marks || marks.length === 0) return [];
  const old = flagsOf(before.length, marks);
  let p = 0;
  const max = Math.min(before.length, after.length);
  while (p < max && before[p] === after[p]) p++;
  let s = 0;
  while (s < max - p && before[before.length - 1 - s] === after[after.length - 1 - s]) s++;
  const inserted = after.length - p - s;
  const carry = p > 0 ? old[p - 1]! : 0;
  const next: number[] = [];
  for (let i = 0; i < p; i++) next.push(old[i]!);
  for (let i = 0; i < inserted; i++) next.push(carry);
  for (let i = before.length - s; i < before.length; i++) next.push(old[i]!);
  return marksOf(next);
}

// ---------------------------------------------------------------- page style helpers

/** A style with empty parts dropped; undefined when nothing is left. */
export function cleanTextStyle(style: TextStyle | undefined): TextStyle | undefined {
  if (!style) return undefined;
  const out: TextStyle = {};
  if (style.align) out.align = style.align;
  if (style.font && style.font !== DEFAULT_FONT) out.font = style.font;
  const marks: TextMarks = {};
  let any = false;
  for (const k of TEXT_FIELDS) {
    const m = style.marks?.[k];
    if (m && m.length > 0) {
      marks[k] = m;
      any = true;
    }
  }
  if (any) out.marks = marks;
  return out.align || out.font || out.marks ? out : undefined;
}

/** Replace one field's marks, dropping empties. */
export function withMarks(style: TextStyle | undefined, field: TextField, marks: Mark[]): TextStyle | undefined {
  return cleanTextStyle({ ...style, marks: { ...style?.marks, [field]: marks } });
}

export function fontOf(style: TextStyle | undefined): FontId {
  const f = style?.font;
  return f && FONTS[f] ? f : DEFAULT_FONT;
}

// ---------------------------------------------------------------- measuring

const INDEX = new Map<number, number>();
{
  let n = 0;
  for (const [a, b] of PRINTABLE_RANGES) for (let c = a; c <= b; c++) INDEX.set(c, n++);
}
const QUESTION = INDEX.get(0x3f)!;

/**
 * Advance of one code point in em, from the font's own advance table.
 * Characters outside the printable set measure like "?".
 */
export function fontCharEm(font: FontId, bold: boolean, codePoint: number): number {
  const a = FONT_ADVANCES[font] ?? FONT_ADVANCES[DEFAULT_FONT]!;
  const i = INDEX.get(codePoint) ?? QUESTION;
  return (bold ? a.bold : a.regular)[i]! / a.upm;
}

/** Measures a code point at a UTF-16 offset of the block's text (em). */
export type CharEm = (codePoint: number, index: number) => number;

/** Measure for a block: its font, its base weight (titles are bold) and its marks. A bold mark flips the base weight, so it can lighten a title. */
export function styledCharEm(font: FontId, baseBold: boolean, marks: readonly Mark[] | undefined): CharEm {
  const f = marks && marks.length > 0 ? null : baseBold;
  if (f !== null) return (cp) => fontCharEm(font, f, cp);
  return (cp, i) => fontCharEm(font, baseBold !== styleAt(marks, i).bold, cp);
}
