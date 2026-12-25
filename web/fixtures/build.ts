// Builds every shared fixture from the TypeScript core (D2b, D11).
// Pure: returns file contents; scripts/fixtures.ts writes or checks them.
// Paths are relative to shared/fixtures/. See shared/fixtures/README.md.

import * as THREE from 'three';
import * as C from '../src/core/config.ts';
import type { FormatKey, PaperKey } from '../src/core/config.ts';
import * as I from '../src/core/imposition.ts';
import * as L from '../src/core/layout.ts';
import type { Box, PageRole, PhotoTransform } from '../src/core/layout.ts';
import * as T from '../src/core/textfit.ts';
import * as R from '../src/core/richtext.ts';
import * as M from '../src/core/model.ts';
import type { Zine } from '../src/core/model.ts';
import * as TP from '../src/core/template.ts';
import type { Template } from '../src/core/template.ts';
import * as K from '../src/core/looks.ts';
import { createFoldMotion } from '../src/core/foldmotion.ts';
import { serialize } from './serialize.ts';

export const SCHEMA_VERSION = 1;

export interface FixtureCase {
  name: string;
  fn: string;
  input: unknown;
  expected: unknown;
}

export interface FixtureFile {
  path: string;
  content: string;
}

const PAPERS: PaperKey[] = ['a4', 'letter', 'a3', 'a5'];
const FORMATS: FormatKey[] = ['mini', 'booklet'];
const BOOKLET_COUNTS = Array.from({ length: 10 }, (_, i) => 4 * (i + 1)); // 4..40
const ROLES: PageRole[] = ['cover', 'photo', 'text', 'back'];

/** Runs fn; a thrown error becomes { error } so "must throw" cases are data too. */
function capture(fn: () => unknown): unknown {
  try {
    return fn();
  } catch (e) {
    return { error: (e as Error).message };
  }
}

function file(path: string, module: string, description: string, cases: FixtureCase[]): FixtureFile {
  return {
    path,
    content: serialize({ schemaVersion: SCHEMA_VERSION, module, description, generatedBy: 'web/scripts/fixtures.ts', cases }),
  };
}

// ---------------------------------------------------------------- config
function configCases(): FixtureCase[] {
  const constants: Record<string, unknown> = {
    APP: C.APP,
    TIERS: C.TIERS,
    FREE_ZINE_LIMIT: C.FREE_ZINE_LIMIT,
    FREE_EXPORTS_PER_MONTH: C.FREE_EXPORTS_PER_MONTH,
    FORMATS: C.FORMATS,
    PAPERS: C.PAPERS,
    DEFAULT_PAPER: C.DEFAULT_PAPER,
    TEXT_LIMITS: C.TEXT_LIMITS,
    TYPE: C.TYPE,
    PRINT: C.PRINT,
    IMAGES: C.IMAGES,
    PHOTO: C.PHOTO,
    PAPER_COLOR: C.PAPER_COLOR,
    INK_COLOR: C.INK_COLOR,
    AUTOSAVE_MS: C.AUTOSAVE_MS,
    BACKGROUND: C.BACKGROUND,
  };
  const cases: FixtureCase[] = Object.entries(constants).map(([name, value]) => ({
    name,
    fn: 'constant',
    input: { name },
    expected: value,
  }));
  for (const key of [...Object.keys(C.TIERS), 'no.such.feature']) {
    for (const pro of [false, true]) {
      cases.push({ name: `isAllowed ${key} pro=${pro}`, fn: 'isAllowed', input: { featureKey: key, proUnlocked: pro }, expected: C.isAllowed(key, pro) });
    }
    cases.push({ name: `isProFeature ${key}`, fn: 'isProFeature', input: { featureKey: key }, expected: C.isProFeature(key) });
  }
  return cases;
}

// ---------------------------------------------------------------- imposition
function impositionCases(): FixtureCase[] {
  const cases: FixtureCase[] = [];
  for (const paper of PAPERS) {
    cases.push({ name: `sheetSize ${paper}`, fn: 'sheetSize', input: { paper }, expected: I.sheetSize(paper) });
    for (const format of FORMATS) {
      cases.push({ name: `pageSize ${format} ${paper}`, fn: 'pageSize', input: { format, paper }, expected: I.pageSize(format, paper) });
    }
  }
  for (const paper of PAPERS) {
    cases.push({ name: `impose mini 8 ${paper}`, fn: 'impose', input: { format: 'mini', pageCount: 8, paper }, expected: I.impose('mini', 8, paper) });
    for (const n of BOOKLET_COUNTS) {
      cases.push({ name: `impose booklet ${n} ${paper}`, fn: 'impose', input: { format: 'booklet', pageCount: n, paper }, expected: I.impose('booklet', n, paper) });
    }
  }
  const invalid: Array<[string, number, string]> = [
    ['mini', 12, 'a4'],
    ['mini', 4, 'a4'],
    ['booklet', 10, 'a4'],
    ['booklet', 0, 'a4'],
    ['booklet', 8.5, 'a4'],
    ['mini', 8, 'tabloid'],
    ['zigzag', 8, 'a4'],
  ];
  for (const [format, pageCount, paper] of invalid) {
    cases.push({
      name: `impose rejects ${format} ${pageCount} ${paper}`,
      fn: 'impose',
      input: { format, pageCount, paper },
      expected: capture(() => I.impose(format as FormatKey, pageCount, paper as PaperKey)),
    });
  }
  cases.push({ name: 'sheetCount mini 8', fn: 'sheetCount', input: { format: 'mini', pageCount: 8 }, expected: I.sheetCount('mini', 8) });
  for (const n of BOOKLET_COUNTS) {
    cases.push({ name: `sheetCount booklet ${n}`, fn: 'sheetCount', input: { format: 'booklet', pageCount: n }, expected: I.sheetCount('booklet', n) });
  }
  for (const n of BOOKLET_COUNTS) {
    cases.push({ name: `readingSpreads ${n}`, fn: 'readingSpreads', input: { pageCount: n }, expected: I.readingSpreads(n) });
    cases.push({ name: `leaves ${n}`, fn: 'leaves', input: { pageCount: n }, expected: I.leaves(n) });
  }
  for (const format of FORMATS) {
    cases.push({ name: `printInstructions ${format}`, fn: 'printInstructions', input: { format }, expected: I.printInstructions(format) });
  }
  return cases;
}

// ---------------------------------------------------------------- looks
/** A small colour ramp with a dark and a light corner. */
function lookCases(): FixtureCase[] {
  const w = 24;
  const h = 16;
  const pixels: number[] = [];
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) pixels.push(20 + x * 9, 30 + y * 13, (x * y * 5) % 230, 255);
  }
  const looks: K.LookSettings[] = [
    { look: 'bw' },
    { look: 'grain' },
    { look: 'halftone' },
    { look: 'halftone', dot: 1 },
    { look: 'riso' },
    { look: 'riso', dot: 0.8, inks: 2 },
  ];
  return [
    ...looks.map((settings) => {
      const out = Uint8ClampedArray.from(pixels);
      K.applyLook(out, w, h, settings);
      return { name: `applyLook ${K.lookKey(settings)}`, fn: 'applyLook', input: { settings, w, h, pixels }, expected: [...out] };
    }),
    ...looks.map((settings) => ({ name: `lookKey ${JSON.stringify(settings)}`, fn: 'lookKey', input: { settings }, expected: K.lookKey(settings) })),
  ];
}

// ---------------------------------------------------------------- layout
function pageSizes(): Array<{ label: string; widthMm: number; heightMm: number }> {
  const out: Array<{ label: string; widthMm: number; heightMm: number }> = [];
  for (const format of FORMATS) {
    for (const paper of PAPERS) out.push({ label: `${format} ${paper}`, ...I.pageSize(format, paper) });
  }
  return out;
}

function layoutCases(): FixtureCase[] {
  const cases: FixtureCase[] = [
    { name: 'MM_PER_PT', fn: 'constant', input: { name: 'MM_PER_PT' }, expected: L.MM_PER_PT },
    { name: 'PT_PER_MM', fn: 'constant', input: { name: 'PT_PER_MM' }, expected: L.PT_PER_MM },
  ];
  // Widths around both clamp edges (4 mm at 57.14 mm, 10 mm at 142.86 mm) plus every real page width.
  const widths = [30, 50, 57, 58, 100, 142, 143, 250, ...pageSizes().map((s) => s.widthMm)];
  for (const w of widths) {
    cases.push({ name: `pageMargin ${w}`, fn: 'pageMargin', input: { pageWmm: w }, expected: L.pageMargin(w) });
    cases.push({ name: `captionSizePt ${w}`, fn: 'captionSizePt', input: { pageWmm: w }, expected: L.captionSizePt(w) });
    cases.push({ name: `fullTextRangePt ${w}`, fn: 'fullTextRangePt', input: { pageWmm: w }, expected: L.fullTextRangePt(w) });
    for (const size of ['small', 'large'] as const) {
      cases.push({ name: `fullTextRangePt ${w} ${size}`, fn: 'fullTextRangePt', input: { pageWmm: w, size }, expected: L.fullTextRangePt(w, size) });
    }
    cases.push({ name: `titleRangePt ${w}`, fn: 'titleRangePt', input: { pageWmm: w }, expected: L.titleRangePt(w) });
    cases.push({ name: `backSizePt ${w}`, fn: 'backSizePt', input: { pageWmm: w }, expected: L.backSizePt(w) });
  }
  for (const s of pageSizes()) {
    for (const role of ROLES) {
      cases.push({
        name: `pageBoxes ${role} ${s.label}`,
        fn: 'pageBoxes',
        input: { role, pageWmm: s.widthMm, pageHmm: s.heightMm },
        expected: L.pageBoxes(role, s.widthMm, s.heightMm),
      });
    }
  }
  const slot = { x: 3, y: 4, w: 60, h: 90 };
  cases.push({ name: 'fitInnerBox', fn: 'fitInnerBox', input: { slot }, expected: L.fitInnerBox(slot) });
  return cases;
}

// ---------------------------------------------------------------- photo maths
function photoCases(): FixtureCase[] {
  const cases: FixtureCase[] = [];
  const combos: Array<{ label: string; slot: Box; imgW: number; imgH: number }> = [
    { label: 'portrait slot, portrait photo', slot: { x: 0, y: 0, w: 100, h: 150 }, imgW: 3000, imgH: 4000 },
    { label: 'portrait slot, landscape photo', slot: { x: 0, y: 0, w: 100, h: 150 }, imgW: 4000, imgH: 3000 },
    { label: 'mini photo slot, small photo', slot: L.pageBoxes('photo', 74.25, 105).photo!, imgW: 800, imgH: 600 },
    { label: 'landscape slot, square photo', slot: { x: 10, y: 20, w: 150, h: 100 }, imgW: 2048, imgH: 2048 },
  ];
  const pans: Array<[number, number]> = [
    [0, 0],
    [1, -1],
    [0.3, 0.2],
  ];
  for (const c of combos) {
    for (const mode of ['fill', 'fit'] as const) {
      for (const quarter of [0, 1, 3]) {
        for (const fine of [-45, 0, 17.5]) {
          for (const zoom of [1, 2.5]) {
            for (const [panX, panY] of pans) {
              const photo: PhotoTransform = { mode, zoom, quarter, fine, panX, panY };
              cases.push({
                name: `resolvePhoto ${c.label} ${mode} q${quarter} f${fine} z${zoom} pan${panX},${panY}`,
                fn: 'resolvePhoto',
                input: { slot: c.slot, photo, imgW: c.imgW, imgH: c.imgH },
                expected: L.resolvePhoto(c.slot, photo, c.imgW, c.imgH),
              });
            }
          }
        }
      }
    }
  }
  // Missing fields fall back to defaults; zoom is clamped to 1..5.
  const slot = combos[0]!.slot;
  const edge: Array<[string, PhotoTransform]> = [
    ['defaults only', { mode: 'fill' }],
    ['zoom below min', { mode: 'fill', zoom: 0.5 }],
    ['zoom above max', { mode: 'fit', zoom: 7, panX: 0.4, panY: -0.4 }],
  ];
  for (const [label, photo] of edge) {
    cases.push({ name: `resolvePhoto ${label}`, fn: 'resolvePhoto', input: { slot, photo, imgW: 3000, imgH: 4000 }, expected: L.resolvePhoto(slot, photo, 3000, 4000) });
  }
  for (const dpi of [0, 100, 149.9, 150, 200, 293.9, 294, 300, 1000]) {
    cases.push({ name: `dpiStatus ${dpi}`, fn: 'dpiStatus', input: { dpi }, expected: L.dpiStatus(dpi) });
  }
  return cases;
}

// ---------------------------------------------------------------- text fit
const LOREM =
  'We drove out before dawn with a thermos and the radio on. By noon the road was dust and the map was wrong, ' +
  'so we stopped asking it. Somebody found a lake. Somebody else found the cake we forgot we packed.';

function textfitCases(): FixtureCase[] {
  const cases: FixtureCase[] = [];
  const measure = 'courierPrime';
  const em = T.courierMeasureEm;
  for (const text of ['', 'a', 'abc', 'a\u{1F600}b', '日本語', 'tab\there']) {
    cases.push({ name: `courierMeasureEm ${JSON.stringify(text)}`, fn: 'courierMeasureEm', input: { text }, expected: em(text) });
  }
  const wraps: Array<[string, number]> = [
    ['aaa bbb ccc', 4.8],
    ['aaa bbb ccc', 4.2],
    ['two  spaces   here', 6],
    ['line one\nline two\n\nafter blank', 12],
    ['windows\r\nline endings', 12],
    ['trailing newlines\n\n\n', 20],
    ['\n\n', 10],
    ['', 10],
    ['supercalifragilisticexpialidocious word', 6],
    ['x \u{1F600}\u{1F600}\u{1F600}\u{1F600}\u{1F600}\u{1F600}', 2.5],
    ['日本語のテキストは空白がありません', 5],
    [LOREM, 20],
  ];
  for (const [text, maxEm] of wraps) {
    cases.push({ name: `wrapText ${JSON.stringify(text.slice(0, 24))} @${maxEm}`, fn: 'wrapText', input: { text, maxEm, measure }, expected: T.wrapText(text, maxEm, em) });
  }
  const long600 = 'word '.repeat(120).trim();
  for (const s of pageSizes()) {
    const W = s.widthMm;
    const text = L.pageBoxes('text', W, s.heightMm);
    const back = L.pageBoxes('back', W, s.heightMm).back!;
    const cover = L.pageBoxes('cover', W, s.heightMm).title!;
    const lh = C.TYPE.lineHeight;
    const caption = LOREM.slice(0, C.TEXT_LIMITS.caption);
    cases.push({ name: `layoutAt caption ${s.label}`, fn: 'layoutAt', input: { text: caption, box: text.caption!, sizePt: L.captionSizePt(W), lineHeight: lh, measure }, expected: T.layoutAt(caption, text.caption!, L.captionSizePt(W), lh, em) });
    const backText = 'Printed at home, folded by hand.';
    cases.push({ name: `layoutAt back ${s.label}`, fn: 'layoutAt', input: { text: backText, box: back, sizePt: L.backSizePt(W), lineHeight: lh, measure }, expected: T.layoutAt(backText, back, L.backSizePt(W), lh, em) });
    const r = L.fullTextRangePt(W);
    for (const [label, body] of [
      ['600 chars', long600],
      ['lorem x3', `${LOREM}\n\n${LOREM}\n${LOREM}`],
      ['overflow', `${long600} ${long600} ${long600}`],
    ] as const) {
      cases.push({ name: `fitText full ${label} ${s.label}`, fn: 'fitText', input: { text: body, box: text.full!, minPt: r.min, maxPt: r.max, lineHeight: lh, measure, maxLines: null }, expected: T.fitText(body, text.full!, r.min, r.max, lh, em) });
    }
    const tr = L.titleRangePt(W);
    for (const title of ['Summer', 'A Very Long Road Trip Through Three Countries']) {
      cases.push({ name: `fitText title ${JSON.stringify(title)} ${s.label}`, fn: 'fitText', input: { text: title, box: cover, minPt: tr.min, maxPt: tr.max, lineHeight: 1.12, measure, maxLines: C.TYPE.title.maxLines }, expected: T.fitText(title, cover, tr.min, tr.max, 1.12, em, C.TYPE.title.maxLines) });
    }
  }
  return cases;
}

// ---------------------------------------------------------------- rich text
// measure input: { font, baseBold, marks } -> R.styledCharEm(font, baseBold, marks).
function richtextCases(): FixtureCase[] {
  const cases: FixtureCase[] = [];
  const sample = 'Aa Ww iI .,!? 0123 \u00e9\u00df\u0141\u20ac\u2014\u201c\u2026 \u65e5\u{1F600}';
  for (const font of C.FONT_IDS) {
    for (const bold of [false, true]) {
      const cps = [...sample].map((ch) => ch.codePointAt(0)!);
      cases.push({ name: `fontCharEm ${font} ${bold ? 'bold' : 'regular'}`, fn: 'fontCharEmList', input: { font, bold, codePoints: cps }, expected: cps.map((cp) => R.fontCharEm(font, bold, cp)) });
    }
  }
  const marks: R.Mark[] = [
    { start: 0, end: 7, bold: true },
    { start: 12, end: 30, italic: true, underline: true },
    { start: 40, end: 60, bold: true, underline: true },
  ];
  const texts = ['aaa bbb ccc', 'two  spaces   here', 'line one\nline two\n\nafter blank', 'windows\r\nline endings', 'supercalifragilisticexpialidocious word', 'x \u{1F600}\u{1F600}\u{1F600}', LOREM];
  for (const font of C.FONT_IDS) {
    for (const [mk, m] of [['plain', []], ['marked', marks]] as const) {
      const measure = { font, baseBold: false, marks: m };
      const em = R.styledCharEm(font, false, m);
      for (const text of texts) {
        for (const maxEm of [4.5, 12, 30]) {
          cases.push({ name: `wrapRich ${font} ${mk} ${JSON.stringify(text.slice(0, 16))} @${maxEm}`, fn: 'wrapRich', input: { text, maxEm, measure }, expected: T.wrapRich(text, maxEm, em) });
        }
      }
    }
  }
  const s = pageSizes()[0]!;
  const W = s.widthMm;
  const boxes = L.pageBoxes('text', W, s.heightMm);
  const r = L.fullTextRangePt(W);
  const body = `${LOREM}\n\n${LOREM}`;
  for (const font of C.FONT_IDS) {
    const measure = { font, baseBold: false, marks };
    const em = R.styledCharEm(font, false, marks);
    cases.push({ name: `fitRichText full ${font} ${s.label}`, fn: 'fitRichText', input: { text: body, box: boxes.full!, minPt: r.min, maxPt: r.max, lineHeight: C.TYPE.lineHeight, measure, maxLines: null }, expected: T.fitRichText(body, boxes.full!, r.min, r.max, C.TYPE.lineHeight, em) });
    const caption = LOREM.slice(0, C.TEXT_LIMITS.caption);
    const lay = T.layoutRichAt(caption, boxes.caption!, L.captionSizePt(W), C.TYPE.lineHeight, em);
    cases.push({ name: `layoutRichAt caption ${font} ${s.label}`, fn: 'layoutRichAt', input: { text: caption, box: boxes.caption!, sizePt: L.captionSizePt(W), lineHeight: C.TYPE.lineHeight, measure }, expected: lay });
    for (const align of C.BLOCK_ALIGNS) {
      const line = lay.rich[0]!;
      const o = { align, x: boxes.caption!.x, w: boxes.caption!.w, sizeMm: lay.sizeMm, baseBold: false };
      cases.push({ name: `lineRuns ${font} ${align}`, fn: 'lineRuns', input: { text: caption, line, ...o, measure }, expected: T.lineRuns(caption, line, { ...o, charEm: em, marks }) });
    }
  }
  // Courier Prime with no marks must give exactly wrapText's lines.
  for (const text of texts) {
    for (const maxEm of [4.5, 12, 30]) {
      cases.push({ name: `wrapRich equals wrapText ${JSON.stringify(text.slice(0, 16))} @${maxEm}`, fn: 'wrapRichLines', input: { text, maxEm, measure: { font: 'mono', baseBold: false, marks: [] } }, expected: T.wrapText(text, maxEm, T.courierMeasureEm) });
    }
  }
  const t = 'Hello brave new world';
  for (const [name, start, end, flag, m] of [
    ['caret in word', 7, 7, 'bold', []],
    ['selection', 2, 13, 'italic', []],
    ['toggle off', 6, 11, 'bold', [{ start: 6, end: 11, bold: true }]],
    ['partly on turns on', 0, 11, 'bold', [{ start: 6, end: 11, bold: true }]],
    ['caret on space', 5, 5, 'underline', []],
    ['merge flags', 0, 5, 'underline', [{ start: 0, end: 11, bold: true }]],
  ] as const) {
    cases.push({ name: `toggleMark ${name}`, fn: 'toggleMark', input: { text: t, marks: m, start, end, flag }, expected: R.toggleMark(t, m as unknown as R.Mark[], start, end, flag) });
  }
  const base: R.Mark[] = [{ start: 6, end: 11, bold: true }, { start: 16, end: 21, italic: true }];
  for (const [name, after] of [
    ['typing inside', 'Hello braaave new world'],
    ['typing after mark', 'Hello brave! new world'],
    ['delete marked', 'Hello new world'],
    ['replace all', 'Bye'],
    ['prepend', '>> Hello brave new world'],
    ['unchanged', t],
  ] as const) {
    cases.push({ name: `rebaseMarks ${name}`, fn: 'rebaseMarks', input: { before: t, after, marks: base }, expected: R.rebaseMarks(t, after, base) });
  }
  const messy: R.Mark[] = [{ start: 4, end: 99, bold: true }, { start: 0, end: 5, italic: true }, { start: 2, end: 2, underline: true }];
  cases.push({ name: 'normalizeMarks overlap and clip', fn: 'normalizeMarks', input: { text: 'abcdef', marks: messy }, expected: R.normalizeMarks('abcdef', messy) });
  for (const [name, st] of [
    ['empty', {}],
    ['default font dropped', { font: 'mono' }],
    ['empty marks dropped', { align: 'right', marks: { body: [], title: [{ start: 0, end: 1, bold: true }] } }],
    ['font kept', { font: 'serif', align: 'justify' }],
  ] as const) {
    cases.push({ name: `cleanTextStyle ${name}`, fn: 'cleanTextStyle', input: { style: st }, expected: R.cleanTextStyle(st as unknown as R.TextStyle) ?? null });
  }
  return cases;
}

// ---------------------------------------------------------------- model
const NOW = 1764201600000; // 2025-11-27T00:00:00Z, fixed so fixtures are byte-identical
const fixedDeps = (id: string) => ({ now: () => NOW, newId: () => id });

function filledZine(): Zine {
  const z = M.createZine({ format: 'booklet', pageCount: 12, paper: 'letter', name: 'Road Trip', background: 'squares' }, fixedDeps('zfilled'));
  z.pages[0]!.photo = M.newPhoto('img-cover');
  z.pages[1]!.photo = { ...M.newPhoto('img-a'), mode: 'fit', zoom: 1.5, quarter: 1, fine: -3, panX: 0.1, panY: -0.2 };
  z.pages[2]!.caption = 'The first morning.';
  z.pages[3]!.photo = M.newPhoto('img-a'); // same image twice
  z.pages[4]!.textMode = 'full';
  z.pages[4]!.body = 'A whole page of words.';
  z.pages[6]!.textMode = 'blank';
  z.pages[6]!.caption = 'hidden while blank';
  z.pages[8]!.textMode = 'full'; // full with no body: empty
  z.pages[9]!.photo = M.newPhoto('img-b');
  z.pages[9]!.background = 'dots';
  z.pages[10]!.background = 'none';
  z.pages[11]!.backMode = 'text';
  z.pages[11]!.backText = 'Made at home.';
  return z;
}

function modelCases(): FixtureCase[] {
  const cases: FixtureCase[] = [
    { name: 'newPage', fn: 'newPage', input: {}, expected: M.newPage() },
    { name: 'newPhoto', fn: 'newPhoto', input: { imageId: 'img-1' }, expected: M.newPhoto('img-1') },
  ];
  const creates: M.CreateZineOptions[] = [
    { format: 'mini', pageCount: 8, paper: 'a4', name: 'Summer' },
    { format: 'booklet', pageCount: 8, paper: 'letter', name: '  Spaced name  ' },
    { format: 'booklet', pageCount: 20, paper: 'a3', name: '' },
    { format: 'mini', pageCount: 8, paper: 'a5', background: 'squares' },
  ];
  for (const opts of creates) {
    cases.push({
      name: `createZine ${opts.format} ${opts.pageCount} ${opts.paper} ${JSON.stringify(opts.name ?? null)}`,
      fn: 'createZine',
      input: { options: opts, now: NOW, id: 'zfixture' },
      expected: M.createZine(opts, fixedDeps('zfixture')),
    });
  }
  for (const pageCount of [8, 12, 20]) {
    for (const layout of ['photo-left', 'text-left'] as const) {
      const zine = { pageCount, layout };
      cases.push({
        name: `pageRole ${pageCount} ${layout}`,
        fn: 'pageRole',
        input: { zine, pageNumbers: Array.from({ length: pageCount }, (_, i) => i + 1) },
        expected: Array.from({ length: pageCount }, (_, i) => M.pageRole(zine, i + 1)),
      });
    }
  }
  const z = filledZine();
  cases.push({ name: 'swapLayout filled zine', fn: 'swapLayout', input: { zine: z }, expected: M.swapLayout(z) });
  cases.push({ name: 'swapLayout twice restores', fn: 'swapLayout', input: { zine: M.swapLayout(z) }, expected: M.swapLayout(M.swapLayout(z)) });
  const idMap = { 'img-a': 'img-a2', 'img-cover': 'img-cover2' };
  cases.push({ name: 'duplicateZine renames images', fn: 'duplicateZine', input: { zine: z, imageIdMap: idMap, now: NOW + 1, id: 'zcopy' }, expected: M.duplicateZine(z, idMap, { now: () => NOW + 1, newId: () => 'zcopy' }) });
  // The 60-character cut counts UTF-16 units, so it can split an emoji pair; Dart must match.
  const longName = { ...z, name: `${'n'.repeat(59)}\u{1F600}trip` }; // cut lands inside the emoji
  cases.push({ name: 'duplicateZine long name is cut at 60 UTF-16 units', fn: 'duplicateZine', input: { zine: longName, imageIdMap: {}, now: NOW + 2, id: 'zcopy2' }, expected: M.duplicateZine(longName, {}, { now: () => NOW + 2, newId: () => 'zcopy2' }) });
  cases.push({ name: 'filledPageCount filled zine', fn: 'filledPageCount', input: { zine: z }, expected: M.filledPageCount(z) });
  cases.push({ name: 'filledPageCount swapped zine', fn: 'filledPageCount', input: { zine: M.swapLayout(z) }, expected: M.filledPageCount(M.swapLayout(z)) });
  cases.push({ name: 'imageIdsOf filled zine', fn: 'imageIdsOf', input: { zine: z }, expected: M.imageIdsOf(z) });
  cases.push({ name: 'withPaper', fn: 'withPaper', input: { zine: z, paper: 'a5' }, expected: M.withPaper(z, 'a5') });
  for (const [format, pageCount] of [['booklet', 8], ['booklet', 12], ['booklet', 20], ['mini', 8]] as const) {
    cases.push({ name: `changeFormat filled zine to ${format} ${pageCount}`, fn: 'changeFormat', input: { zine: z, format, pageCount }, expected: M.changeFormat(z, format, pageCount) });
  }
  const swapped = M.swapLayout(z);
  cases.push({ name: 'changeFormat swapped zine to mini', fn: 'changeFormat', input: { zine: swapped, format: 'mini', pageCount: 8 }, expected: M.changeFormat(swapped, 'mini', 8) });
  for (let p = 1; p <= z.pageCount; p++) {
    cases.push({ name: `pageHasContent filled zine page ${p}`, fn: 'pageHasContent', input: { zine: z, pageNumber: p }, expected: M.pageHasContent(z, p) });
  }
  cases.push({ name: 'pageBackground every page', fn: 'pageBackground', input: { zine: z, pageNumbers: z.pages.map((_, i) => i + 1) }, expected: z.pages.map((_, i) => M.pageBackground(z, i + 1)) });
  const old: Zine = { ...z, background: undefined };
  cases.push({ name: 'pageBackground zine without background', fn: 'pageBackground', input: { zine: old, pageNumbers: [1, 10, 11] }, expected: [1, 10, 11].map((p) => M.pageBackground(old, p)) });
  const partial: Zine = { ...z, background: { pattern: 'dots', color: 'pink' } };
  cases.push({ name: 'zineBackground partial settings', fn: 'zineBackground', input: { zine: partial }, expected: M.zineBackground(partial) });
  cases.push({ name: 'hasPageOverrides filled zine', fn: 'hasPageOverrides', input: { zine: z }, expected: M.hasPageOverrides(z) });
  const plain = M.createZine({ format: 'mini', pageCount: 8, paper: 'a4' }, fixedDeps('zplain'));
  cases.push({ name: 'hasPageOverrides plain zine', fn: 'hasPageOverrides', input: { zine: plain }, expected: M.hasPageOverrides(plain) });
  for (const format of FORMATS) {
    for (const paper of PAPERS) {
      cases.push({ name: `formatLabel ${format} ${paper}`, fn: 'formatLabel', input: { zine: { format, paper } }, expected: M.formatLabel({ format, paper }) });
    }
  }
  const summaries: Array<C.BackgroundSettings | null> = [
    null,
    { ...C.BACKGROUND.defaults },
    { ...C.BACKGROUND.defaults, pattern: 'squares' },
    { ...C.BACKGROUND.defaults, pattern: 'dots', spacingMm: 8, color: 'sepia' },
  ];
  for (const bg of summaries) {
    cases.push({ name: `backgroundSummary ${bg ? `${bg.pattern} ${bg.spacingMm} ${bg.color}` : 'null'}`, fn: 'backgroundSummary', input: { bg }, expected: M.backgroundSummary(bg) });
  }
  return cases;
}

// ---------------------------------------------------------------- fold motion (web-only)
function foldCases(): FixtureCase[] {
  const dims = { pw: 7.425, ph: 10.5, t: 0.04 };
  const m = createFoldMotion(THREE, dims);
  const cases: FixtureCase[] = [
    {
      name: 'timeline',
      fn: 'timeline',
      input: dims,
      expected: { pages: m.pages, total: m.total, steps: m.steps.map((s) => ({ key: s.key, start: s.start, end: s.end })) },
    },
  ];
  for (const st of m.steps) {
    for (const u of [0, 0.25, 0.5, 0.75, 1]) {
      const time = st.start + u * st.dur;
      const pose = m.poseAt(time);
      const world: Record<string, number[]> = {};
      for (const p of m.pages) world[String(p)] = [...pose.world[p]!.elements];
      const sc = pose.scissors;
      cases.push({
        name: `poseAt ${st.key} u=${u}`,
        fn: 'poseAt',
        input: { ...dims, time },
        expected: {
          step: pose.step,
          u: pose.u,
          cut: pose.cut,
          scissors: { visible: sc.visible, open: sc.open, matrix: sc.matrix ? [...sc.matrix.elements] : undefined },
          world,
        },
      });
    }
  }
  return cases;
}


// ---------------------------------------------------------------- template (M8)
const tDeps = (id: string) => ({ now: () => NOW, newId: () => id });

/** A filled zine with alignment, fonts and bold/italic/underline marks. */
function styledZine(): Zine {
  const z = filledZine();
  z.pages[0]!.textStyle = { font: 'display', marks: { title: [{ start: 0, end: 3, italic: true }] } };
  z.pages[2]!.textStyle = { align: 'justify', font: 'serif', marks: { caption: [{ start: 4, end: 9, bold: true, underline: true }] } };
  z.pages[z.pages.length - 1]!.textStyle = { align: 'right' };
  return z;
}

function templateSources(): { label: string; zine: Zine; opts: TP.TemplateOptions; id: string }[] {
  const mini = M.createZine({ format: 'mini', pageCount: 8, paper: 'a5', name: 'Tiny', background: 'dots' }, fixedDeps('zmini'));
  mini.pages[3]!.photo = { ...M.newPhoto('img-x'), mode: 'fit' };
  const old: Zine = { ...M.createZine({ format: 'booklet', pageCount: 8, paper: 'a4', name: 'Old' }, fixedDeps('zold')), background: undefined };
  return [
    { label: 'filled booklet, text removed', zine: filledZine(), opts: {}, id: 't_fixture01' },
    { label: 'filled booklet, keep my text, named', zine: filledZine(), opts: { keepText: true, name: 'Summer look' }, id: 't_fixture02' },
    { label: 'mini with a Fit slot, blank name', zine: mini, opts: { name: '   ' }, id: 't_fixture03' },
    { label: 'zine saved before backgrounds', zine: old, opts: {}, id: 't_fixture04' },
    { label: 'styled text, keep my text', zine: styledZine(), opts: { keepText: true }, id: 't_fixture05' },
    { label: 'styled text, text removed', zine: styledZine(), opts: {}, id: 't_fixture06' },
  ];
}

function templateCases(): FixtureCase[] {
  const cases: FixtureCase[] = [];
  for (const s of templateSources()) {
    const t = TP.templateFromZine(s.zine, s.opts, tDeps(s.id));
    cases.push({ name: `templateFromZine ${s.label}`, fn: 'templateFromZine', input: { zine: s.zine, options: s.opts, id: s.id }, expected: t });
    cases.push({ name: `zineFromTemplate ${s.label}`, fn: 'zineFromTemplate', input: { template: t, now: NOW, id: 'zfromtpl' }, expected: TP.zineFromTemplate(t, tDeps('zfromtpl')) });
  }
  return cases;
}

/** Whole template documents every validator (web, Dart, backend) must accept or reject. */
function templateDocs(): FixtureFile[] {
  const [a, b, c, , e, f] = templateSources().map((s) => TP.templateFromZine(s.zine, s.opts, tDeps(s.id)));
  const valid: Record<string, Template> = { 'booklet-no-text': a!, 'booklet-keep-text': b!, 'mini-fit-slot': c!, 'styled-keep-text': e!, 'styled-no-text': f! };
  const bad = (f: (t: any) => void) => { const t = JSON.parse(JSON.stringify(a)); f(t); return t; };
  const invalid: Record<string, Template> = {
    'wrong-kind': bad((t) => { t.kind = 'zinemaker.zine'; }),
    'future-format-version': bad((t) => { t.formatVersion = 2; }),
    'bad-id': bad((t) => { t.id = 'zine-123'; }),
    'empty-name': bad((t) => { t.name = ''; }),
    'name-too-long': bad((t) => { t.name = 'x'.repeat(61); }),
    'extra-field': bad((t) => { t.zine.thumbnail = 'data:image/png;base64,AAAA'; }),
    'photo-with-image': bad((t) => { t.zine.pages[0].photo = { mode: 'fill', imageId: 'img-cover' }; }),
    'hex-colour': bad((t) => { t.zine.background.color = '#8a8a8a'; }),
    'opacity-too-low': bad((t) => { t.zine.background.opacity = 0.05; }),
    'mini-with-12-pages': bad((t) => { t.zine.format = 'mini'; t.zine.pageCount = 12; }),
    'page-count-mismatch': bad((t) => { t.zine.pageCount = 16; }),
    'text-without-keep-text': bad((t) => { t.zine.pages[2].caption = 'The first morning.'; }),
    'missing-page-field': bad((t) => { delete t.zine.pages[1].textMode; }),
    'unknown-font': bad((t) => { t.zine.pages[2].textStyle = { font: 'comic-sans' }; }),
    'marks-without-keep-text': bad((t) => { t.zine.pages[2].textStyle = { marks: { caption: [{ start: 0, end: 2, bold: true }] } }; }),
    'mark-without-style': bad((t) => { t.keepText = true; t.zine.pages[2].textStyle = { marks: { caption: [{ start: 0, end: 2 }] } }; }),
  };
  return [
    ...Object.entries(valid).map(([n, t]) => ({ path: `templates/valid/${n}.json`, content: serialize(t) })),
    ...Object.entries(invalid).map(([n, t]) => ({ path: `templates/invalid/${n}.json`, content: serialize(t) })),
  ];
}

/** Every fixture file, in a fixed order. */
export function buildFixtures(): FixtureFile[] {
  return [
    file('config.json', 'config', 'Constants, the TIERS map and isAllowed / isProFeature truth tables.', configCases()),
    file('imposition.json', 'imposition', 'Sheet and page sizes, impose() for mini and booklets 4-40 on every paper, invalid inputs, helpers.', impositionCases()),
    file('layout.json', 'layout', 'Safe margins, page boxes per role and page size, font sizes.', layoutCases()),
    file('looks.json', 'looks', 'applyLook for every photo look, pixel by pixel; lookKey.', lookCases()),
    file('photo.json', 'layout', 'resolvePhoto over modes, turns, angles, zooms, pans and image shapes; dpiStatus.', photoCases()),
    file('textfit.json', 'textfit', 'Courier Prime measure, wrapText, layoutAt and fitText on real page boxes. measure "courierPrime" = courierMeasureEm.', textfitCases()),
    file('richtext.json', 'richtext', 'Font advance tables, rich wrapping/fitting per font with bold marks, line runs per alignment, mark editing. measure = styledCharEm(font, baseBold, marks).', richtextCases()),
    file('model.json', 'model', 'createZine, roles, swap, duplicate, filled count, format changes, backgrounds, labels. Clock and ids are fixed.', modelCases()),
    file('template.json', 'template', 'templateFromZine and zineFromTemplate (M8). Clock and ids are fixed.', templateCases()),
    ...templateDocs(),
    file('web-only/foldmotion.json', 'foldmotion', 'Web-only (D4c, D11a): fold poses at 5 points of every step. Matrices are three.js column-major elements.', foldCases()),
  ];
}
