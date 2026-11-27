// Zine data model. Plain JSON objects so they store in IndexedDB as-is
// and map to Dart classes later.
//
// Zine {
//   id, name, nameLinked (name follows the cover title until renamed),
//   format: 'mini' | 'booklet', pageCount, paper,
//   layout: 'photo-left' | 'text-left',
//   background: { pattern: 'none'|'squares'|'dots', spacingMm, color, opacity, photoMat: 'grid'|'plain' },
//   pages: Page[pageCount], createdAt, updatedAt
// }
// Page {
//   photo: Photo | null,           // photo + cover pages
//   title: string,                 // cover
//   textMode: 'caption' | 'full' | 'blank', caption: string, body: string,
//   backMode: 'blank' | 'text', backText: string,  // back cover
//   background: 'inherit' | 'none' | 'squares' | 'dots' // page override
// }
// Photo { imageId, mode: 'fill' | 'fit', zoom, quarter, fine, panX, panY }

import { pageSize, readingSpreads } from './imposition.js';
import { FORMATS, PAPERS, BACKGROUND } from './config.js';

export function uid(prefix = 'z') {
  const rnd = Math.random().toString(36).slice(2, 8);
  return `${prefix}${Date.now().toString(36)}${rnd}`;
}

export function newPage() {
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

export function newPhoto(imageId) {
  return { imageId, mode: 'fill', zoom: 1, quarter: 0, fine: 0, panX: 0, panY: 0 };
}

export function createZine({ format, pageCount, paper, name, background = 'none' }) {
  const now = Date.now();
  const pages = [];
  for (let i = 0; i < pageCount; i++) pages.push(newPage());
  const finalName = (name || '').trim() || 'Untitled zine';
  pages[0].title = (name || '').trim();
  return {
    id: uid('z'),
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
export function pageRole(zine, pageNumber) {
  if (pageNumber === 1) return 'cover';
  if (pageNumber === zine.pageCount) return 'back';
  const isLeft = pageNumber % 2 === 0;
  const photoLeft = zine.layout !== 'text-left';
  return isLeft === photoLeft ? 'photo' : 'text';
}

export function zinePageSize(zine) {
  return pageSize(zine.format, zine.paper);
}

export function spreadsOf(zine) {
  return readingSpreads(zine.pageCount);
}

export function formatLabel(zine) {
  const paper = PAPERS[zine.paper]?.label ?? zine.paper;
  if (zine.format === 'mini') return `${FORMATS.mini.label} · ${paper}`;
  return `Booklet · ${paper}`;
}

export function imageIdsOf(zine) {
  const ids = new Set();
  for (const p of zine.pages) if (p.photo?.imageId) ids.add(p.photo.imageId);
  return [...ids];
}

/** Count of pages that hold something, for the library subtitle. */
export function filledPageCount(zine) {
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
export function swapLayout(zine) {
  const pages = zine.pages.slice();
  for (let p = 2; p < zine.pageCount; p += 2) {
    const a = p - 1;
    const b = p;
    [pages[a], pages[b]] = [pages[b], pages[a]];
  }
  return { ...zine, pages, layout: zine.layout === 'text-left' ? 'photo-left' : 'text-left' };
}

/** Deep copy with a new id; imageIdMap renames photo references. */
export function duplicateZine(zine, imageIdMap) {
  const copy = JSON.parse(JSON.stringify(zine));
  copy.id = uid('z');
  copy.name = `${zine.name} copy`.slice(0, 60);
  copy.nameLinked = false;
  copy.createdAt = Date.now();
  copy.updatedAt = copy.createdAt;
  for (const p of copy.pages) {
    if (p.photo?.imageId && imageIdMap[p.photo.imageId]) p.photo.imageId = imageIdMap[p.photo.imageId];
  }
  return copy;
}

/** Change paper size; content is stored relative to the slot so it carries over. */
export function withPaper(zine, paper) {
  return { ...zine, paper };
}

/** The zine's background settings, filled in for zines made before backgrounds existed. */
export function zineBackground(zine) {
  return { ...BACKGROUND.defaults, ...(zine.background || {}) };
}

/** Effective background for one page: the zine default unless the page overrides the pattern. */
export function pageBackground(zine, pageNumber) {
  const base = zineBackground(zine);
  const own = zine.pages[pageNumber - 1]?.background;
  const pattern = !own || own === 'inherit' ? base.pattern : own;
  return { ...base, pattern };
}

export function hasPageOverrides(zine) {
  return zine.pages.some((p) => p.background && p.background !== 'inherit');
}

export function backgroundSummary(bg) {
  if (!bg || bg.pattern === 'none') return 'Plain';
  const name = BACKGROUND.patterns[bg.pattern]?.label ?? bg.pattern;
  const ink = BACKGROUND.colors[bg.color]?.label ?? 'Grey';
  return `${name} · ${bg.spacingMm} mm · ${ink.toLowerCase()}`;
}
