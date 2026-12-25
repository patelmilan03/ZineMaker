// Sample zines for a first visit. Their pictures are drawn in code (art.js), no
// people in them, and stored like the visitor's own photos. The Android app has
// the same three (app/lib/data/services/sample_zines.dart).

import { createZine, newPhoto, uid, type Page, type Zine } from '../core/model.ts';
import type { BackgroundSettings, FontId, FormatKey, TextSize } from '../core/config.ts';
import type { ItemColor } from '../core/items.ts';
import type { Mark } from '../core/richtext.ts';
import { drawArt } from '../art/art.js';
import { importCanvas } from '../images/images.ts';
import * as store from './storage.ts';

// ---------------------------------------------------------------- pages
type Draft = Partial<Page> & { art?: string };

const cover = (art: string, font: FontId, bleed: boolean): Draft => ({ art, textStyle: { font }, ...(bleed ? { bleed: true } : {}) });

/** A drawing with a line of words over its upper edge, or edge to edge without. */
const photo = (art: string, line = '', font: FontId = 'mono'): Draft =>
  line
    ? {
        kind: 'photo',
        art,
        items: [{ id: uid('t'), kind: 'text', x: 0.12, y: 0.07, w: 0.76, h: 0.07, rotation: 0, text: line, font, align: 'left', color: 'white' as ItemColor }],
      }
    : { kind: 'photo', art, bleed: true };

/** [styled] parts of the words are bold, italic or underlined. */
const words = (body: string, font: FontId, textSize: TextSize, styled: Record<string, Omit<Mark, 'start' | 'end'>> = {}): Draft => ({
  kind: 'text',
  textMode: 'full',
  body,
  textSize,
  textStyle: {
    font,
    marks: { body: Object.entries(styled).map(([part, style]) => ({ start: body.indexOf(part), end: body.indexOf(part) + part.length, ...style })) },
  },
});

const last = (backText: string, font: FontId): Draft => ({ backMode: 'text', backText, textStyle: { font } });

interface SampleSpec {
  name: string;
  format: FormatKey;
  background?: Partial<BackgroundSettings>;
  /** Photos fill every page. */
  photos?: boolean;
  pages: Draft[];
}

const SAMPLE_SET: SampleSpec[] = [
  {
    name: 'Night Walks',
    format: 'booklet',
    pages: [
      cover('night.lamp.3', 'condensed', true),
      words(
        'After eleven the street belongs to dogs, watchmen and whoever cannot sleep.\n\nI took the long way home for twelve nights and photographed what was still lit.',
        'mono',
        'small',
        { 'whoever cannot sleep': { italic: true } },
      ),
      photo('night.windows.8', 'Block C, 11:20 pm'),
      photo('night.road.5'),
      words('Rain at ten.\nEverything doubled.', 'mono', 'large', { 'Rain at ten.': { bold: true } }),
      photo('night.lane.2'),
      photo('night.shutter.4', 'The key shop, shut since nine'),
      photo('night.moon.6'),
      words('A power cut, four minutes long. Someone on a roof started singing and nobody told them to stop.', 'mono', 'medium'),
      photo('night.windows.21', 'Block C, 1:05 am'),
      photo('night.road.14'),
      last('Walk home slowly.', 'mono'),
    ],
  },
  {
    name: 'Soft Geometry',
    format: 'mini',
    photos: true,
    pages: [cover('soft.0', 'serif', false), ...[1, 2, 3, 4, 5, 6, 7].map((n): Draft => ({ kind: 'photo', art: `soft.${n}` }))],
  },
  {
    name: 'Field Notes',
    format: 'mini',
    background: { pattern: 'dots', spacingMm: 4, color: 'blue', opacity: 0.35 },
    pages: [
      cover('field.0', 'hand', false),
      words('Monday. Fern, from behind the water tank. Pressed it in a phone bill overnight.', 'hand', 'medium', { 'Monday.': { bold: true } }),
      photo('field.1', 'Curry leaf, terrace pot', 'hand'),
      photo('field.2', 'Wild carrot, railway side', 'hand'),
      words('Leave the leaf in the sun for eleven minutes. Ten is pale. Twelve is mud.', 'hand', 'medium', { 'eleven minutes': { underline: true } }),
      photo('field.3', 'Grass, no name yet', 'hand'),
      photo('field.4', 'Sunflower, borrowed', 'hand'),
      last('Rinse in cold water. Dry flat.', 'hand'),
    ],
  },
];

/** Booklet pages are twice as wide, so their pictures need more pixels to print at 300 DPI. */
function enlarged(art: HTMLCanvasElement, by: number): HTMLCanvasElement {
  if (by === 1) return art;
  const c = document.createElement('canvas');
  c.width = Math.round(art.width * by);
  c.height = Math.round(art.height * by);
  const ctx = c.getContext('2d')!;
  ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(art, 0, 0, c.width, c.height);
  return c;
}

/** Build the sample zines; returns them in library order. */
export const SAMPLE_NAMES = SAMPLE_SET.map((s) => s.name);

export async function seedSamples(onProgress?: (f: number) => void, only?: readonly string[]): Promise<Zine[]> {
  const out: Zine[] = [];
  let step = 0;
  const wanted = SAMPLE_SET.filter((s) => !only || only.includes(s.name));
  const total = wanted.reduce((n, s) => n + s.pages.filter((p) => p.art).length, 0);
  for (const spec of wanted) {
    const zine = createZine({ format: spec.format, pageCount: spec.pages.length, paper: 'a4', name: spec.name });
    zine.sample = true;
    zine.createdAt = Date.now() - (SAMPLE_SET.length - SAMPLE_SET.indexOf(spec)) * 60000;
    zine.updatedAt = zine.createdAt;
    if (spec.photos) zine.fullBleed = true;
    zine.background = { ...zine.background, ...spec.background };
    for (const [i, { art, ...fields }] of spec.pages.entries()) {
      const page = zine.pages[i]!;
      Object.assign(page, fields);
      if (!art) continue;
      const canvas = enlarged(drawArt(art), spec.format === 'booklet' ? 1.8 : 1);
      page.photo = newPhoto(await importCanvas(canvas, zine.id, 0.9));
      canvas.width = canvas.height = 0;
      step++;
      onProgress?.(step / total);
      await new Promise((r) => setTimeout(r, 0));
    }
    await store.putZine(zine);
    out.push(zine);
  }
  return out;
}
