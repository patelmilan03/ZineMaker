// Zine data model. Ported from zinemaker-handoff/app/js/model.js (M1).
// Plain JSON objects so they store in IndexedDB as-is and map to Dart
// classes later.

import { pageSize, readingSpreads, type Size } from './imposition.ts';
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

export type ZineLayout = 'photo-left' | 'text-left';
export type TextMode = 'caption' | 'full' | 'blank';
export type BackMode = 'blank' | 'text';
export type PageBackground = 'inherit' | PatternKey;

export interface Photo extends PhotoTransform {
  imageId: string;
  zoom: number;
  quarter: number;
  fine: number;
  panX: number;
  panY: number;
}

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
export function pageRole(zine: Pick<Zine, 'pageCount' | 'layout'>, pageNumber: number): PageRole {
  if (pageNumber === 1) return 'cover';
  if (pageNumber === zine.pageCount) return 'back';
  const isLeft = pageNumber % 2 === 0;
  const photoLeft = zine.layout !== 'text-left';
  return isLeft === photoLeft ? 'photo' : 'text';
}

export function zinePageSize(zine: Pick<Zine, 'format' | 'paper'>): Size {
  return pageSize(zine.format, zine.paper);
}

export function spreadsOf(zine: Pick<Zine, 'pageCount'>): number[][] {
  return readingSpreads(zine.pageCount);
}

export function formatLabel(zine: Pick<Zine, 'format' | 'paper'>): string {
  const paper = PAPERS[zine.paper]?.label ?? zine.paper;
  if (zine.format === 'mini') return `${FORMATS.mini.label} · ${paper}`;
  return `Booklet · ${paper}`;
}

export function imageIdsOf(zine: Zine): string[] {
  const ids = new Set<string>();
  for (const p of zine.pages) if (p.photo?.imageId) ids.add(p.photo.imageId);
  return [...ids];
}

/** Count of pages that hold something, for the library subtitle. */
export function filledPageCount(zine: Zine): number {
  let n = 0;
  zine.pages.forEach((p, i) => {
    const role = pageRole(zine, i + 1);
    if (role === 'cover' && (p.photo || p.title)) n++;
    else if (role === 'photo' && p.photo) n++;
    else if (role === 'text' && ((p.textMode === 'caption' && p.caption) || (p.textMode === 'full' && p.body))) n++;
    else if (role === 'back' && p.backMode === 'text' && p.backText) n++;
  });
  return n;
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

/** Deep copy with a new id; imageIdMap renames photo references. */
export function duplicateZine(zine: Zine, imageIdMap: Readonly<Record<string, string>>, deps: ModelDeps = {}): Zine {
  const copy: Zine = JSON.parse(JSON.stringify(zine));
  copy.id = idOf(deps);
  copy.name = `${zine.name} copy`.slice(0, 60);
  copy.nameLinked = false;
  copy.createdAt = nowOf(deps);
  copy.updatedAt = copy.createdAt;
  for (const p of copy.pages) {
    if (p.photo?.imageId && imageIdMap[p.photo.imageId]) p.photo.imageId = imageIdMap[p.photo.imageId]!;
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
