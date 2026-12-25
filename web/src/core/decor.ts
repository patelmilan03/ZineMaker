// Stickers, tape, stamps, letters and finger drawing on a page (#230). They
// lie on top of everything else on the page: stickers first, then the drawing.
// Ported line for line to Dart; the Android app is where they are made.

import type { FontId } from './config.ts';

/** Boxes are fractions of the page, like added items; `rotation` is any number of degrees. */
export interface Sticker {
  id: string;
  kind: string; // one of STICKERS; an unknown one is kept but not drawn
  x: number;
  y: number;
  w: number;
  h: number;
  rotation: number;
  color?: string; // #rrggbb; missing = the sticker's own colour
}

export type StrokeTool = 'pen' | 'marker' | 'pencil';

export interface Stroke {
  tool: StrokeTool;
  color: string;
  width: number; // fraction of the page width
  points: number[]; // x, y, x, y… as fractions of the page
}

/** Tape: its colour and its stripes. */
export const TAPES: Readonly<Record<string, readonly [string, string]>> = {
  'tape-pink': ['#ff96bb', '#ffc4d8'],
  'tape-lemon': ['#f7e65a', '#fdf6b4'],
  'tape-sky': ['#a6d8f5', '#d5edfa'],
  'tape-green': ['#0b4a3e', '#2c6a5d'],
  'tape-ink': ['#141614', '#3c4843'],
  'tape-orange': ['#ffb35c', '#ffd7a6'],
};
export const STICKERS = {
  tape: Object.keys(TAPES),
  stamps: ['star', 'smile', 'wow', 'heart', 'new', 'postmark'],
  shapes: ['circle', 'square', 'triangle', 'arrow', 'line', 'frame'],
  letters: [...'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789&!?'].map((c) => `letter-${c}`),
} as const;

export const STICKER_INK = '#141614';
/** Backgrounds that need white words. */
const DARK = new Set(['#141614', '#0b4a3e', '#b3134f', '#1f4fb8']);
export const onStickerColor = (bg: string): string => (DARK.has(bg) ? '#ffffff' : STICKER_INK);

/** Height of a capital letter in em, to centre words on a sticker the same way everywhere. */
export const CAP_EM: Readonly<Record<FontId, number>> = { mono: 0.58, sans: 0.7275, serif: 0.7, hand: 0.72, display: 0.708, condensed: 0.81 };

const LETTER_COLORS = ['#f7e65a', '#ff96bb', '#141614', '#ffffff', '#a6d8f5'];
const LETTER_FONTS: readonly FontId[] = ['display', 'condensed', 'serif', 'mono', 'sans'];

/** The words, font and colour of a sticker with words on a block of colour; null for the others. */
export function stickerWords(kind: string): { text: string; font: FontId; color: string } | null {
  if (kind === 'wow') return { text: 'WOW', font: 'condensed', color: '#f7e65a' };
  if (kind === 'new') return { text: 'NEW!', font: 'condensed', color: '#ff96bb' };
  if (!kind.startsWith('letter-') || kind.length !== 8) return null;
  const n = kind.charCodeAt(7) % 5;
  return { text: kind[7]!, font: LETTER_FONTS[n]!, color: LETTER_COLORS[n]! };
}

/** How each tool lays its ink down: line width against the chosen one, and how much shows. */
export const TOOLS: Readonly<Record<StrokeTool, { width: number; alpha: number }>> = {
  pen: { width: 1, alpha: 1 },
  marker: { width: 2.6, alpha: 0.45 },
  pencil: { width: 0.7, alpha: 0.72 },
};
