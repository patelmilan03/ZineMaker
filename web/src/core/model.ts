// Zine data model. Ported from zinemaker-handoff/app/js/model.js (M1).
// Plain JSON objects so they store in IndexedDB as-is and map to Dart
// classes later.

import { pageSize, readingSpreads, validatePageCount, type Size } from './imposition.ts';
import {
  BACKGROUND,
  FORMATS,
  PAPERS,
  type BackgroundSettings,
  type FormatKey,
  type PaperKey,
  type PatternKey,
  type TextSize,
} from './config.ts';
import type { PageRole, PhotoTransform, PhotoLayout, BoxOptions } from './layout.ts';
import type { TextStyle } from './richtext.ts';
import { slotFrac, LAYOUT_SLOTS, type PageItem, type ItemSlot } from './items.ts';
import type { LookSettings } from './looks.ts';
import type { Sticker, Stroke } from './decor.ts';

export type ZineLayout = 'photo-left' | 'text-left';
export type TextMode = 'caption' | 'full' | 'blank';
export type BackMode = 'blank' | 'text';
export type TitleStyle = 'outline' | 'white' | 'none' | 'label';
/** The colour of a cover title written straight on a full-page photo. */
export type TitleInk = 'white' | 'black';
export type PageBackground = 'inherit' | PatternKey;

export interface Photo extends PhotoTransform, LookSettings {
  imageId: string;
  zoom: number;
  quarter: number;
  fine: number;
  panX: number;
  panY: number;
}

/** What an inner page holds. */
export type PageKind = 'photo' | 'text';

export interface Page {
  photo: Photo | null; // photo + cover pages
  title: string; // cover
  textMode: TextMode;
  caption: string;
  body: string;
  backMode: BackMode; // back cover
  backText: string;
  background: PageBackground; // page override
  textSize?: TextSize; // full-page text size; missing = medium
  textStyle?: TextStyle; // alignment, font, bold/italic/underline; missing = plain
  items?: PageItem[]; // extra text and photos on top of the page (#93)
  bleed?: boolean; // photo runs edge to edge on this page (true) or keeps margins (false); missing = the zine's setting
  kind?: PageKind; // inner page chosen as photo or text; missing = as the layout says
  photoLayout?: PhotoLayout; // several photos on this page, the others as page items; missing = one photo
  stickers?: Sticker[]; // stickers, tape, stamps and letters, on top of the items (#230)
  drawing?: Stroke[]; // finger drawing, on top of everything (#230)
}

export interface Zine {
  id: string;
  name: string;
  nameLinked: boolean; // name follows the cover title until renamed
  format: FormatKey;
  pageCount: number;
  paper: PaperKey;
  layout: ZineLayout;
  background?: Partial<BackgroundSettings>; // missing on zines made before backgrounds existed
  fullBleed?: boolean; // photos run edge to edge, no margins; missing = false
  titleStyle?: TitleStyle; // cover title over a full-bleed photo; missing = outline (zines from before 'label')
  titleInk?: TitleInk; // colour of an outline or solid title; missing = white
  titleInkFixed?: true; // the colour was picked by hand; missing = it follows the cover photo
  swappedSpreads?: number[]; // left page numbers of spreads with photo/text sides flipped
  spanSpreads?: number[]; // left page numbers of spreads where one photo runs across both pages
  pages: Page[];
  createdAt: number;
  updatedAt: number;
  sample?: boolean;
}

/**
 * The clock and id source, injectable so tests and fixtures are
 * deterministic (D11g). Defaults reproduce the demo's behaviour.
 */
export interface ModelDeps {
  now?: () => number;
  newId?: () => string;
}

export function uid(prefix = 'z'): string {
  const rnd = Math.random().toString(36).slice(2, 8);
  return `${prefix}${Date.now().toString(36)}${rnd}`;
}

const nowOf = (deps: ModelDeps) => (deps.now ?? Date.now)();
const idOf = (deps: ModelDeps) => (deps.newId ?? (() => uid('z')))();

export function newPage(): Page {
  return {
    photo: null,
    title: '',
    textMode: 'caption',
    caption: '',
    body: '',
    backMode: 'blank',
    backText: '',
    background: 'inherit',
  };
}

export function newPhoto(imageId: string): Photo {
  return { imageId, mode: 'fill', zoom: 1, quarter: 0, fine: 0, panX: 0, panY: 0 };
}

export interface CreateZineOptions {
  format: FormatKey;
  pageCount: number;
  paper: PaperKey;
  name?: string;
  background?: PatternKey;
}

export function createZine(
  { format, pageCount, paper, name, background = 'none' }: CreateZineOptions,
  deps: ModelDeps = {},
): Zine {
  const now = nowOf(deps);
  const pages: Page[] = [];
  for (let i = 0; i < pageCount; i++) pages.push(newPage());
  const finalName = (name || '').trim() || 'Untitled zine';
  pages[0]!.title = (name || '').trim();
  return {
    id: idOf(deps),
    name: finalName,
    nameLinked: true,
    format,
    pageCount,
    paper,
    layout: 'photo-left',
    titleStyle: 'label',
    background: { ...BACKGROUND.defaults, pattern: background },
    pages,
    createdAt: now,
    updatedAt: now,
  };
}

/** Role of a 1-based page number: 'cover' | 'photo' | 'text' | 'back'. */
export function pageRole(zine: Pick<Zine, 'pageCount' | 'layout' | 'swappedSpreads'> & { pages?: readonly Page[] }, pageNumber: number): PageRole {
  if (pageNumber === 1) return 'cover';
  const own = zine.pages?.[pageNumber - 1]?.kind;
  // The last page is the back cover unless it was made a photo page.
  if (pageNumber === zine.pageCount) return own === 'photo' ? 'photo' : 'back';
  if (own) return own;
  const isLeft = pageNumber % 2 === 0;
  const photoLeft = zine.layout !== 'text-left';
  const flipped = zine.swappedSpreads?.includes(pageNumber - (pageNumber % 2)) ?? false;
  return (isLeft === photoLeft) !== flipped ? 'photo' : 'text';
}

/**
 * Make one inner page a photo or a text page, whatever the layout. Nothing on
 * the page is thrown away, so switching back brings it all back.
 */
export function setPageKind(zine: Zine, pageNumber: number, kind: PageKind): Zine {
  if (pageNumber <= 1 || pageNumber > zine.pageCount) return zine;
  if (pageNumber === zine.pageCount) {
    // The back cover can only become a photo page; anything else puts it back.
    const pages = zine.pages.slice();
    const page: Page = { ...pages[pageNumber - 1]! };
    if (kind === 'photo') page.kind = 'photo';
    else delete page.kind;
    pages[pageNumber - 1] = page;
    return { ...zine, pages };
  }
  const usual = pageRole({ ...zine, pages: undefined }, pageNumber);
  const pages = zine.pages.slice();
  const page: Page = { ...pages[pageNumber - 1]!, kind };
  if (kind === usual) delete page.kind;
  pages[pageNumber - 1] = page;
  return { ...zine, pages };
}

/** The "Full-screen photos" template: every page, both covers included, is an edge-to-edge photo. */
export function photoTemplate(zine: Zine): Zine {
  let next = withFullBleed(zine, true);
  for (let p = 2; p <= next.pageCount; p++) next = setPageKind(next, p, 'photo');
  return next;
}

/** True when the zine's photos run edge to edge. */
export const isFullBleed = (zine: Pick<Zine, 'fullBleed'>): boolean => zine.fullBleed === true;

export const titleStyleOf = (zine: Pick<Zine, 'titleStyle'>): TitleStyle => zine.titleStyle ?? 'outline';

/** True when page [pageNumber]'s photo runs edge to edge: its own choice, else the zine's. */
export const pageFullBleed = (zine: Pick<Zine, 'fullBleed' | 'pages'>, pageNumber: number): boolean =>
  zine.pages?.[pageNumber - 1]?.bleed ?? zine.fullBleed === true;

/** Choose edge to edge or margins for one page, or for both pages under a photo that runs across them. Edge to edge always fills, so Fit goes back to Fill. */
export function setPageBleed(zine: Zine, pageNumber: number, on: boolean): Zine {
  const pages = zine.pages.slice();
  const left = spreadLeft(zine, pageNumber);
  for (const p of isSpanSpread(zine, pageNumber) ? [left, left + 1] : [pageNumber]) {
    const page: Page = { ...pages[p - 1]!, bleed: on };
    if (on && page.photo?.mode === 'fit') page.photo = { ...page.photo, mode: 'fill', panX: 0, panY: 0 };
    pages[p - 1] = page;
  }
  return { ...zine, pages };
}

/** Turn full-bleed on or off for the whole zine (clears every page's own choice). Full-bleed photos always fill the page, so Fit goes back to Fill. */
export function withFullBleed(zine: Zine, on: boolean): Zine {
  const next: Zine = { ...zine, pages: zine.pages.map((p) => ({ ...p })) };
  for (const p of next.pages) delete p.bleed;
  if (on) {
    next.fullBleed = true;
    for (const p of next.pages) if (p.photo?.mode === 'fit') p.photo = { ...p.photo, mode: 'fill', panX: 0, panY: 0 };
  } else {
    delete next.fullBleed;
    // A label is what new zines start with, so it is kept for the next full-page cover.
    if (next.titleStyle !== 'label') delete next.titleStyle;
  }
  return next;
}

export function zinePageSize(zine: Pick<Zine, 'format' | 'paper'>): Size {
  return pageSize(zine.format, zine.paper);
}

export function spreadsOf(zine: Pick<Zine, 'pageCount'>): number[][] {
  return readingSpreads(zine.pageCount);
}

export function formatLabel(zine: Pick<Zine, 'format' | 'paper'> & { pageCount?: number }): string {
  const paper = PAPERS[zine.paper]?.label ?? zine.paper;
  if (zine.format === 'mini') return `${FORMATS.mini.label} · ${paper}`;
  if (zine.format === 'accordion') return `Accordion · ${paper}`;
  if (zine.format === 'poster') return `Poster zine · ${paper}`;
  if (zine.pageCount === 4) return `Single folio · ${paper}`;
  return `Booklet · ${paper}`;
}

export function imageIdsOf(zine: Zine): string[] {
  const ids = new Set<string>();
  for (const p of zine.pages) for (const id of pageImageIds(p)) ids.add(id);
  return [...ids];
}

/** Every photo a page uses: its own and those of added items. */
export function pageImageIds(p: Page | undefined): string[] {
  if (!p) return [];
  const ids: string[] = [];
  if (p.photo?.imageId) ids.push(p.photo.imageId);
  for (const it of p.items ?? []) if (it.photo?.imageId) ids.push(it.photo.imageId);
  return ids;
}

/** True if page [pageNumber] (1-based) holds something that would print. */
export function pageHasContent(zine: Zine, pageNumber: number): boolean {
  const p = zine.pages[pageNumber - 1];
  if (!p) return false;
  if (p.items?.some((it) => !it.parked && (it.kind === 'text' ? Boolean(it.text) : Boolean(it.photo)))) return true;
  if (p.stickers?.length || p.drawing?.length) return true;
  const role = pageRole(zine, pageNumber);
  if (role === 'cover') return Boolean(p.photo || p.title);
  if (role === 'photo') return Boolean(p.photo);
  if (role === 'text') return Boolean((p.textMode === 'caption' && p.caption) || (p.textMode === 'full' && p.body));
  return Boolean(p.backMode === 'text' && p.backText);
}

/** Count of pages that hold something, for the library subtitle. */
export function filledPageCount(zine: Zine): number {
  let n = 0;
  for (let i = 1; i <= zine.pages.length; i++) if (pageHasContent(zine, i)) n++;
  return n;
}

export interface FormatChange {
  zine: Zine;
  /** Old page numbers with content that the new page count has no room for. */
  lostPages: number[];
}

/**
 * Switch a zine to another format or page count. The cover stays the cover,
 * the back cover stays the back cover and inner pages keep their order:
 * growing adds blank pages before the back cover, shrinking drops inner
 * pages from the end. A mini-zine is always 8 pages.
 */
export function changeFormat(zine: Zine, format: FormatKey, pageCount: number): FormatChange {
  const count = format === 'booklet' ? pageCount : 8;
  validatePageCount(format, count);
  const old = zine.pages;
  const innerOld = old.slice(1, -1);
  const innerNew = count - 2;
  const inner = [...innerOld.slice(0, innerNew)];
  while (inner.length < innerNew) inner.push(newPage());
  const lostPages: number[] = [];
  for (let i = innerNew; i < innerOld.length; i++) if (pageHasContent(zine, i + 2)) lostPages.push(i + 2);
  const pages = [old[0]!, ...inner, old[old.length - 1]!].map((p) => JSON.parse(JSON.stringify(p)) as Page);
  const next: Zine = { ...zine, format, pageCount: count, pages };
  const span = zine.spanSpreads?.filter((left) => left < count - 1) ?? [];
  if (span.length) next.spanSpreads = span;
  else delete next.spanSpreads;
  const swapped = zine.swappedSpreads?.filter((left) => left < count - 1) ?? [];
  if (swapped.length) next.swappedSpreads = swapped;
  else delete next.swappedSpreads;
  return { zine: next, lostPages };
}

/** Only a stapled booklet can get more or fewer pages; the other formats, the single folio too, have a fixed number. */
export function canChangePages(zine: Pick<Zine, 'format' | 'pageCount'>): boolean {
  return zine.format === 'booklet' && zine.pageCount > 4;
}

/** Swap photo/text sides: flips the layout and moves page content along. */
export function swapLayout(zine: Zine): Zine {
  const pages = zine.pages.slice();
  for (let p = 2; p < zine.pageCount; p += 2) {
    const a = p - 1;
    const b = p;
    [pages[a], pages[b]] = [pages[b]!, pages[a]!];
  }
  return { ...zine, pages, layout: zine.layout === 'text-left' ? 'photo-left' : 'text-left' };
}

/** The other page of an inner spread (2 and 3, 4 and 5…); covers have none. */
export function partnerPage(zine: Pick<Zine, 'pageCount'>, pageNumber: number): number {
  if (pageNumber <= 1 || pageNumber >= zine.pageCount) return pageNumber;
  return pageNumber % 2 === 0 ? pageNumber + 1 : pageNumber - 1;
}

/** Swap photo/text sides for the one spread holding this page; content moves with its side. */
export function swapSpread(zine: Zine, pageNumber: number): Zine {
  if (pageNumber <= 1 || pageNumber >= zine.pageCount) return zine;
  const left = pageNumber - (pageNumber % 2);
  const pages = zine.pages.slice();
  [pages[left - 1], pages[left]] = [pages[left]!, pages[left - 1]!];
  const old = zine.swappedSpreads ?? [];
  const next = old.includes(left) ? old.filter((n) => n !== left) : [...old, left].sort((a, b) => a - b);
  const out: Zine = { ...zine, pages, swappedSpreads: next };
  if (!next.length) delete out.swappedSpreads;
  return out;
}

/** Deep copy with a new id; imageIdMap renames photo references. */
export function duplicateZine(zine: Zine, imageIdMap: Readonly<Record<string, string>>, deps: ModelDeps = {}): Zine {
  const copy: Zine = JSON.parse(JSON.stringify(zine));
  copy.id = idOf(deps);
  copy.name = `${zine.name} copy`.slice(0, 60);
  copy.nameLinked = false;
  copy.createdAt = nowOf(deps);
  copy.updatedAt = copy.createdAt;
  for (const p of copy.pages) {
    for (const ph of [p.photo, ...(p.items ?? []).map((it) => it.photo)]) {
      if (ph?.imageId && imageIdMap[ph.imageId]) ph.imageId = imageIdMap[ph.imageId]!;
    }
  }
  return copy;
}

/** Change paper size; content is stored relative to the slot so it carries over. */
export function withPaper(zine: Zine, paper: PaperKey): Zine {
  return { ...zine, paper };
}

/** The zine's background settings, filled in for zines made before backgrounds existed. */
export function zineBackground(zine: Pick<Zine, 'background'>): BackgroundSettings {
  return { ...BACKGROUND.defaults, ...(zine.background || {}) };
}

/** Effective background for one page: the zine default unless the page overrides the pattern. */
export function pageBackground(zine: Pick<Zine, 'background' | 'pages'>, pageNumber: number): BackgroundSettings {
  const base = zineBackground(zine);
  const own = zine.pages[pageNumber - 1]?.background;
  const pattern = !own || own === 'inherit' ? base.pattern : own;
  return { ...base, pattern };
}

export function hasPageOverrides(zine: Pick<Zine, 'pages'>): boolean {
  return zine.pages.some((p) => p.background && p.background !== 'inherit');
}

export function backgroundSummary(bg: BackgroundSettings | null | undefined): string {
  if (!bg || bg.pattern === 'none') return 'Plain';
  const name = BACKGROUND.patterns[bg.pattern]?.label ?? bg.pattern;
  const ink = BACKGROUND.colors[bg.color]?.label ?? 'Grey';
  return `${name} · ${bg.spacingMm} mm · ${ink.toLowerCase()}`;
}

// ---------------------------------------------------------------------------
// Several photos on a page, and one photo across two facing pages (free today, planned Pro).
// ---------------------------------------------------------------------------

/** The left page number (even) of the inner spread holding a page; 0 for the covers. */
export function spreadLeft(zine: Pick<Zine, 'pageCount'>, pageNumber: number): number {
  if (pageNumber <= 1 || pageNumber >= zine.pageCount) return 0;
  return pageNumber % 2 === 0 ? pageNumber : pageNumber - 1;
}

export const isSpanSpread = (zine: Pick<Zine, 'pageCount' | 'spanSpreads'>, pageNumber: number): boolean => {
  const left = spreadLeft(zine, pageNumber);
  return left > 0 && Boolean(zine.spanSpreads?.includes(left));
};

/** Box options for a page: its photo layout, or which half of a spread photo it shows. */
export function boxOptsOf(zine: Pick<Zine, 'pageCount' | 'spanSpreads' | 'pages'>, pageNumber: number): BoxOptions {
  const o: BoxOptions = {};
  if (isSpanSpread(zine, pageNumber)) o.span = pageNumber % 2 === 0 ? 'left' : 'right';
  else {
    const layout = zine.pages[pageNumber - 1]?.photoLayout;
    if (layout) o.layout = layout;
  }
  return o;
}

const COMPANION_SLOTS: ReadonlySet<ItemSlot | undefined> = new Set(Object.values(LAYOUT_SLOTS).flat());
const isCompanion = (it: PageItem): boolean => it.kind === 'photo' && (it.parked === true || COMPANION_SLOTS.has(it.slot));

/**
 * Set how many photos an inner page holds. The page's own photo comes first and
 * the others are items in the remaining places. A photo with no place left is
 * parked, so picking a bigger layout again brings it back.
 */
export function setPhotoLayout(zine: Zine, pageNumber: number, layout: PhotoLayout | null): Zine {
  if (pageNumber <= 1 || pageNumber >= zine.pageCount) return zine;
  const pages = zine.pages.slice();
  const page: Page = { ...pages[pageNumber - 1]! };
  if (!layout && !page.photoLayout) return zine;
  const { widthMm: W, heightMm: H } = zinePageSize(zine);
  const all = page.items ?? [];
  const slots = layout ? LAYOUT_SLOTS[layout] : [];
  let companions = all.filter(isCompanion);
  // With fewer places than photos, an empty place must not push a photo out.
  if (companions.length > slots.length) companions = companions.filter((it) => it.photo);
  const placed = slots.map((slot, i): PageItem => {
    const { parked: _parked, unbound: _unbound, ...it } = companions[i] ?? { id: uid('i'), kind: 'photo' as const, photo: null };
    return { ...it, ...slotFrac(slot, W, H), rotation: 0, slot };
  });
  const parked = companions.slice(slots.length).map((it): PageItem => ({ ...it, parked: true }));
  const items = [...placed, ...all.filter((it) => !isCompanion(it)), ...parked]; // added words stay on top of the photos
  if (layout) page.photoLayout = layout;
  else delete page.photoLayout;
  if (items.length) page.items = items;
  else delete page.items;
  pages[pageNumber - 1] = page;
  return { ...zine, pages };
}

/** The ready-made styles for an inner page, in the order the picker shows them. */
export const PAGE_STYLES = ['fullPage', 'framed', 'stacked', 'sideBySide', 'bigSmall', 'four', 'across', 'words'] as const;
export type PageStyle = (typeof PAGE_STYLES)[number];

export function pageStyleOf(zine: Zine, pageNumber: number): PageStyle {
  if (isSpanSpread(zine, pageNumber)) return 'across';
  if (pageRole(zine, pageNumber) === 'text') return 'words';
  return zine.pages[pageNumber - 1]?.photoLayout ?? (pageFullBleed(zine, pageNumber) ? 'fullPage' : 'framed');
}

/** Give an inner page one of the ready-made styles. No photo or word on it is thrown away. */
export function setPageStyle(zine: Zine, pageNumber: number, style: PageStyle): Zine {
  if (!spreadLeft(zine, pageNumber) || pageStyleOf(zine, pageNumber) === style) return zine;
  if (style === 'across') return setSpanSpread(zine, pageNumber, true);
  const next = setPageKind(setSpanSpread(zine, pageNumber, false), pageNumber, style === 'words' ? 'text' : 'photo');
  if (style === 'words') return setPhotoLayout(next, pageNumber, null);
  const layout = style === 'fullPage' || style === 'framed' ? null : style;
  return setPhotoLayout(setPageBleed(next, pageNumber, style === 'fullPage'), pageNumber, layout);
}

/** Copy the spread photo between the two pages of every span spread, from the page being edited. */
export function syncSpanPhotos(zine: Zine, editedPage?: number): Zine {
  if (!zine.spanSpreads?.length) return zine;
  let pages = zine.pages;
  for (const left of zine.spanSpreads) {
    const a = left;
    const b = left + 1;
    const fromRight = editedPage === b;
    const src = pages[(fromRight ? b : a) - 1]?.photo ?? null;
    const dstIdx = (fromRight ? a : b) - 1;
    if (!pages[dstIdx]) continue;
    const same = JSON.stringify(pages[dstIdx]!.photo) === JSON.stringify(src);
    if (same) continue;
    if (pages === zine.pages) pages = pages.slice();
    pages[dstIdx] = { ...pages[dstIdx]!, photo: src ? (JSON.parse(JSON.stringify(src)) as Photo) : null };
  }
  return pages === zine.pages ? zine : { ...zine, pages };
}

/**
 * Give both pages of an edited span spread the same frame, taken from the page
 * being edited: with margins on one side only, the halves are cut at different
 * sizes and miss each other at the fold.
 */
export function syncSpanFrame(zine: Zine, editedPage: number): Zine {
  if (!isSpanSpread(zine, editedPage)) return zine;
  const on = pageFullBleed(zine, editedPage);
  return pageFullBleed(zine, partnerPage(zine, editedPage)) === on ? zine : setPageBleed(zine, editedPage, on);
}

/** Turn "one photo across both pages" on or off for the spread holding a page. */
export function setSpanSpread(zine: Zine, pageNumber: number, on: boolean): Zine {
  const left = spreadLeft(zine, pageNumber);
  if (!left) return zine;
  const had = zine.spanSpreads ?? [];
  if (on === had.includes(left)) return zine;
  let next: Zine = { ...zine };
  if (on) {
    for (const p of [left, left + 1]) {
      next = setPhotoLayout(setPageKind(next, p, 'photo'), p, null);
    }
    next.spanSpreads = [...had, left].sort((x, y) => x - y);
    const lp = next.pages[left - 1]!;
    // Start from whichever side already holds a photo.
    const from = lp.photo ? left : left + 1;
    return syncSpanPhotos(syncSpanFrame(next, from), from);
  }
  const rest = had.filter((n) => n !== left);
  if (rest.length) next.spanSpreads = rest;
  else delete next.spanSpreads;
  return next;
}

/** The zine as its poster side prints: page 1 at the size of the whole sheet. */
export const posterSheetZine = (zine: Zine): Zine => ({ ...zine, format: 'posterSheet' });
