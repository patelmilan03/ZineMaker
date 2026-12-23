// Ready-made zines with drawn pictures: the one folded on the front page, and
// the starters offered on New zine. Their photos are named after the drawing
// (see art.js) until keepArt() stores them like a visitor's own photos.
import { createZine, newPage, newPhoto, uid, type Page, type Zine } from '../core/model.ts';
import type { BlockAlign, FontId, TextSize } from '../core/config.ts';
import type { TextMarks } from '../core/richtext.ts';
import type { PageItem } from '../core/items.ts';
import type { ImageSource } from '../render/render.ts';
import { importCanvas } from '../images/images.ts';
import { drawArt } from './art.js';

const ART = 'art:';
const cache = new Map<string, HTMLCanvasElement>();
const breath = () => new Promise<void>((r) => setTimeout(r, 0));

/** A drawn picture by its photo id, or null while it isn't drawn yet. */
export function artImage(imageId: string): ImageSource | null {
  const img = cache.get(imageId);
  return img ? { img, w: img.width, h: img.height } : null;
}

export function artCanvas(name: string): HTMLCanvasElement {
  let c = cache.get(ART + name);
  if (!c) cache.set(ART + name, (c = drawArt(name)));
  return c;
}

/** Draws the pictures these pages need, one per turn so the screen stays smooth. */
export async function readyArt(pages: readonly Page[]): Promise<void> {
  for (const page of pages) {
    const id = page.photo?.imageId;
    if (!id?.startsWith(ART) || cache.has(id)) continue;
    artCanvas(id.slice(ART.length));
    await breath();
  }
}

/** Lets go of the drawn pictures. */
export function dropArt(): void {
  cache.clear();
}

/** Stores the drawn pictures as photos of this zine, so it can be saved and changed. */
export async function keepArt(zine: Zine): Promise<Zine> {
  const pages: Page[] = [];
  for (const page of zine.pages) {
    const id = page.photo?.imageId;
    if (page.photo && id?.startsWith(ART)) {
      const stored = await importCanvas(artCanvas(id.slice(ART.length)), zine.id);
      pages.push({ ...page, photo: { ...page.photo, imageId: stored } });
    } else pages.push(page);
  }
  return { ...zine, pages };
}

// ---------------------------------------------------------------- pages
const picture = (name: string, more: Partial<Page> = {}): Page => ({ ...newPage(), kind: 'photo', photo: newPhoto(ART + name), ...more });

const words = (body: string, font: FontId, size: TextSize = 'medium', marks?: TextMarks): Page => ({
  ...newPage(),
  kind: 'text',
  textMode: 'full',
  body,
  textSize: size,
  textStyle: marks ? { font, marks } : { font },
});

const label = (text: string, font: FontId, size: TextSize, box: [number, number, number, number], align: BlockAlign = 'left'): PageItem => {
  const [x, y, w, h] = box;
  return { id: uid('t'), kind: 'text', x, y, w, h, rotation: 0, text, font, size, align };
};

const last = (text: string, font: FontId): Page => ({ ...newPage(), backMode: 'text', backText: text, textStyle: { font } });

const cover = (name: string, font: FontId, bleed = true): Page => ({ ...newPage(), photo: newPhoto(ART + name), textStyle: { font }, ...(bleed ? { bleed: true } : {}) });

/** Puts these pages into a zine: the first is the cover, the last the back cover. */
function fill(zine: Zine, pages: Page[]): Zine {
  const next = pages.map((p, i) => (i === 0 ? { ...p, title: zine.pages[0]!.title } : p));
  return { ...zine, pages: next };
}

// ---------------------------------------------------------------- the front page's zine
export function heroZine(): Zine {
  const zine = createZine({ format: 'mini', pageCount: 8, paper: 'a4', name: 'Small things on my street' });
  const at: [number, number, number, number] = [0.08, 0.05, 0.84, 0.2];
  const street = (name: string, text: string, font: FontId) => picture(`street.${name}`, { items: [label(text, font, 'large', at)] });
  const front: Page = { ...cover('street.auto.pink', 'display'), items: [label('Small things on my street', 'display', 'large', [0.07, 0.03, 0.86, 0.3])] };
  const pages = [
    front,
    street('chai.lemon', '4:10 pm, first chai.', 'mono'),
    street('crow.sky', 'He owns this wire.', 'hand'),
    street('umbrella.tang', 'JULY, ALL OF IT', 'condensed'),
    street('chappal.pink', 'Outside the temple. Whose?', 'mono'),
    street('kite.sky', 'Lost, 14 January.', 'serif'),
    street('cat.lemon', 'Not her cushion.', 'hand'),
    picture('street.none.tang', { items: [label('Your turn.', 'display', 'large', [0.08, 0.4, 0.84, 0.2], 'center')] }),
  ];
  return { ...zine, fullBleed: true, pages };
}

// ---------------------------------------------------------------- starters
export type StarterId = 'travel' | 'photo' | 'poetry';

export interface Starter {
  id: StarterId;
  name: string;
  about: string;
  /** The title used when the visitor leaves theirs empty. */
  title: string;
  /** Photos fill every page, so the page style is Full-screen photos. */
  photos: boolean;
  pages: () => Page[];
}

const bold = (end: number): TextMarks => ({ body: [{ start: 0, end, bold: true }] });

export const STARTERS: readonly Starter[] = [
  {
    id: 'travel',
    name: 'Travel journal',
    about: 'One stop per page, a photo and a line.',
    title: 'Three Days Away',
    photos: false,
    pages: () => [
      cover('field.3', 'hand'),
      words('Day one. Where I got off, and the first thing I noticed.', 'hand', 'medium', bold(8)),
      picture('night.road.5'),
      picture('field.2'),
      words('Day two. What I ate, who I met, what it cost.', 'hand', 'medium', bold(8)),
      picture('night.lane.2'),
      words('Day three. What I would go back for.', 'hand', 'medium', bold(10)),
      last('Ticket stub goes here.', 'hand'),
    ],
  },
  {
    id: 'photo',
    name: 'Photo essay',
    about: 'Full pages, hardly any words.',
    title: 'After Dark',
    photos: true,
    pages: () => [
      cover('night.moon.6', 'condensed'),
      ...['windows.8', 'lamp.3', 'road.14', 'shutter.4', 'lane.2', 'windows.21', 'road.5'].map((n) => picture(`night.${n}`)),
    ],
  },
  {
    id: 'poetry',
    name: 'Poetry zine',
    about: 'One poem per page, plenty of room.',
    title: 'Small Hours',
    photos: false,
    pages: () => [
      cover('soft.7', 'serif'),
      words('First poem\n\nWrite the short one here.\nLet it end early.', 'serif', 'medium', bold(10)),
      words('Second poem\n\nLeave a line empty\n\nwhen you want a breath.', 'serif', 'medium', bold(11)),
      picture('soft.3', { bleed: true }),
      words('Third poem\n\nThis page faces a picture.\nIt can be quieter.', 'serif', 'medium', bold(10)),
      words('Last poem\n\nThe one you would read aloud.', 'serif', 'medium', bold(9)),
      picture('soft.5'),
      last('Read it to someone.', 'serif'),
    ],
  },
];

/**
 * Fills a new zine from a starter. Longer zines get empty pages before the
 * back cover; a four-page folio keeps the cover, two pages and the back.
 */
export function startWith(zine: Zine, starter: Starter): Zine {
  const pages = starter.pages();
  const inner = pages.slice(1, -1).slice(0, zine.pageCount - 2);
  while (inner.length < zine.pageCount - 2) inner.push(newPage());
  const filled = fill(zine, [pages[0]!, ...inner, pages[pages.length - 1]!]);
  return starter.photos ? { ...filled, fullBleed: true } : filled;
}
