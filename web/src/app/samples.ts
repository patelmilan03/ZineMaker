// Sample zines for a first visit. Their pictures are drawn in code (art.js), no
// people in them, and stored like the visitor's own photos.

import { createZine, newPhoto, type Page, type Zine } from '../core/model.ts';
import type { FormatKey, PaperKey } from '../core/config.ts';
import { importCanvas } from '../images/images.ts';
import * as store from './storage.ts';

// ---------------------------------------------------------------- zines
interface SampleSpec {
  name: string;
  format: FormatKey;
  pageCount: number;
  paper: PaperKey;
  art: [string, string, string, string]; // cover and pages 2, 4 and 6
  text: Record<number, Partial<Page>>;
}

const SAMPLE_SET: SampleSpec[] = [
  {
    name: 'Night Walks',
    format: 'mini',
    pageCount: 8,
    paper: 'a4',
    art: ['night.lamp.3', 'night.windows.8', 'night.lane.2', 'night.moon.6'],
    text: {
      3: { textMode: 'caption', caption: 'Left the house at eleven. The street was quieter than my head.' },
      5: {
        textMode: 'full',
        body:
          'Some streets only make sense after dark. The bakery shutters are down, the bus stop glows like a small aquarium, and every lit window is a tiny stage. I walk until my thoughts get quiet enough to hear the city hum.',
      },
      7: { textMode: 'caption', caption: 'Home by one. Shoes off, head clear.' },
      8: { backMode: 'text', backText: 'Printed on a Tuesday.' },
    },
  },
  {
    name: 'Soft Geometry',
    format: 'booklet',
    pageCount: 8,
    paper: 'a4',
    art: ['soft.0', 'soft.1', 'soft.4', 'soft.6'],
    text: {
      3: { textMode: 'caption', caption: 'Circles are squares that stopped worrying.' },
      5: {
        textMode: 'full',
        body: 'A study in overlapping shapes. Pink over blue makes a colour that has no name yet. Yellow over everything makes it louder.',
      },
      7: { textMode: 'blank' },
      8: { backMode: 'blank' },
    },
  },
  {
    name: 'Field Notes',
    format: 'mini',
    pageCount: 8,
    paper: 'letter',
    art: ['field.0', 'field.1', 'field.2', 'field.4'],
    text: {
      3: {
        textMode: 'full',
        body: 'Morning: fog on the lower field, light like milk. Counted eleven kinds of green before breakfast.',
      },
      5: { textMode: 'caption', caption: 'The tide came in faster than the plan.' },
      7: { textMode: 'caption', caption: 'Evening. The hills turn the colour of tea.' },
      8: { backMode: 'text', backText: 'Made with paper, scissors and patience.' },
    },
  },
];

/** Build the sample zines; returns them in library order. */
export const SAMPLE_NAMES = SAMPLE_SET.map((s) => s.name);

export async function seedSamples(onProgress?: (f: number) => void, only?: readonly string[]): Promise<Zine[]> {
  const { drawArt } = await import('../art/art.js');
  const out: Zine[] = [];
  let step = 0;
  const total = SAMPLE_SET.reduce((n, s) => n + (!only || only.includes(s.name) ? s.art.length : 0), 0);
  for (let si = 0; si < SAMPLE_SET.length; si++) {
    const spec = SAMPLE_SET[si]!;
    if (only && !only.includes(spec.name)) continue;
    const zine = createZine({ format: spec.format, pageCount: spec.pageCount, paper: spec.paper, name: spec.name });
    zine.sample = true;
    zine.createdAt = Date.now() - (SAMPLE_SET.length - si) * 60000;
    zine.updatedAt = zine.createdAt;
    const photoPages = [1, 2, 4, 6];
    for (let i = 0; i < photoPages.length; i++) {
      const canvas = drawArt(spec.art[i]!);
      const id = await importCanvas(canvas, zine.id, 0.9);
      canvas.width = canvas.height = 0;
      zine.pages[photoPages[i]! - 1]!.photo = newPhoto(id);
      step++;
      onProgress?.(step / total);
      await new Promise((r) => setTimeout(r, 0));
    }
    zine.pages[0]!.title = spec.name;
    for (const [p, fields] of Object.entries(spec.text)) Object.assign(zine.pages[Number(p) - 1]!, fields);
    await store.putZine(zine);
    out.push(zine);
  }
  return out;
}
