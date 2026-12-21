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
import type { PageRole, PhotoTransform } from './layout.ts';
import type { TextStyle } from './richtext.ts';
import type { PageItem } from './items.ts';

export type ZineLayout = 'photo-left' | 'text-left';
export type TextMode = 'caption' | 'full' | 'blank';
export type BackMode = 'blank' | 'text';
export type TitleStyle = 'outline' | 'white' | 'none';
export type PageBackground = 'inherit' | PatternKey;

export interface Photo extends PhotoTransform {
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
  titleStyle?: TitleStyle; // cover title over a full-bleed photo; missing = outline
  swappedSpreads?: number[]; // left page numbers of spreads with photo/text sides flipped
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

/** Choose edge to edge or margins for one page. Edge to edge always fills, so Fit goes back to Fill. */
export function setPageBleed(zine: Zine, pageNumber: number, on: boolean): Zine {
  const pages = zine.pages.slice();
  const page: Page = { ...pages[pageNumber - 1]!, bleed: on };
  if (on && page.photo?.mode === 'fit') page.photo = { ...page.photo, mode: 'fill', panX: 0, panY: 0 };
  pages[pageNumber - 1] = page;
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
    delete next.titleStyle;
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
  if (p.items?.some((it) => (it.kind === 'text' ? Boolean(it.text) : Boolean(it.photo)))) return true;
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
  const count = format === 'mini' ? 8 : pageCount;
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
  const swapped = zine.swappedSpreads?.filter((left) => left < count - 1) ?? [];
  if (swapped.length) next.swappedSpreads = swapped;
  else delete next.swappedSpreads;
  return { zine: next, lostPages };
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
