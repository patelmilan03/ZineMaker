import { describe, expect, it } from 'vitest';
import { createZine, imageIdsOf, pageHasContent, pageStyleOf, PAGE_STYLES, setPageStyle, setPhotoLayout, setSpanSpread, setPageBleed, syncSpanFrame, syncSpanPhotos, pageFullBleed, boxOptsOf, newPhoto, type Zine } from '../../src/core/model.ts';
import { pageBoxes } from '../../src/core/layout.ts';
import { itemAt, itemBox } from '../../src/core/items.ts';

const make = (): Zine => createZine({ format: 'booklet', pageCount: 8, paper: 'a4' }, { now: () => 1, newId: () => 'z1' });

describe('two photos on a page', () => {
  it('side by side adds an empty second slot and halves the main box', () => {
    const z = setPhotoLayout(make(), 2, 'sideBySide');
    expect(z.pages[1]!.photoLayout).toBe('sideBySide');
    expect(z.pages[1]!.items).toHaveLength(1);
    expect(z.pages[1]!.items![0]!.slot).toBe('right');
    const full = pageBoxes('photo', 100, 140).photo!;
    const half = pageBoxes('photo', 100, 140, false, boxOptsOf(z, 2)).photo!;
    expect(half.w).toBeLessThan(full.w / 2);
    expect(half.h).toBe(full.h);
  });
  it('stacked uses the bottom slot, and back to one removes an empty companion', () => {
    let z = setPhotoLayout(make(), 3, 'stacked');
    expect(z.pages[2]!.items![0]!.slot).toBe('bottom');
    z = setPhotoLayout(z, 3, null);
    expect(z.pages[2]!.photoLayout).toBeUndefined();
    expect(z.pages[2]!.items).toBeUndefined();
  });
  it('keeps a filled second photo when the layout is cleared', () => {
    let z = setPhotoLayout(make(), 2, 'sideBySide');
    const it = z.pages[1]!.items![0]!;
    it.photo = { imageId: 'i1', mode: 'fill', zoom: 1, quarter: 0, fine: 0, panX: 0, panY: 0 };
    z = setPhotoLayout(z, 2, null);
    expect(z.pages[1]!.items).toHaveLength(1);
  });
  it('ignores the covers', () => {
    const z = make();
    expect(setPhotoLayout(z, 1, 'stacked')).toBe(z);
    expect(setPhotoLayout(z, 8, 'stacked')).toBe(z);
  });
});

describe('one photo across two pages', () => {
  it('the two halves of the box line up', () => {
    const left = pageBoxes('photo', 100, 140, false, { span: 'left' }).photo!;
    const right = pageBoxes('photo', 100, 140, false, { span: 'right' }).photo!;
    expect(left.w).toBe(right.w);
    expect(left.x + 100).toBe(right.x + 200);
    expect(left.w).toBeGreaterThan(100);
  });
  it('turning it on makes both pages photo pages and copies the photo across', () => {
    let z = make();
    z.pages[1]!.photo = newPhoto('i9');
    z = setSpanSpread(z, 3, true);
    expect(z.spanSpreads).toEqual([2]);
    expect(z.pages[2]!.photo?.imageId).toBe('i9');
    expect(boxOptsOf(z, 2).span).toBe('left');
    expect(boxOptsOf(z, 3).span).toBe('right');
    z.pages[2]!.photo!.zoom = 2;
    z = syncSpanPhotos(z, 3);
    expect(z.pages[1]!.photo?.zoom).toBe(2);
    z = setSpanSpread(z, 2, false);
    expect(z.spanSpreads).toBeUndefined();
  });
  it('is not offered on the covers', () => {
    const z = make();
    expect(setSpanSpread(z, 1, true)).toBe(z);
    expect(setSpanSpread(z, 8, true)).toBe(z);
  });
  it('full page or margins go to both pages, so the halves stay the same size', () => {
    let z = make();
    z.pages[1]!.photo = { ...newPhoto('i9'), mode: 'fit' };
    z = setPageBleed(setSpanSpread(z, 2, true), 3, true);
    expect([2, 3].map((p) => pageFullBleed(z, p))).toEqual([true, true]);
    expect([1, 2].map((i) => z.pages[i]!.photo!.mode)).toEqual(['fill', 'fill']);
    z = setPageBleed(z, 2, false);
    expect([2, 3].map((p) => pageFullBleed(z, p))).toEqual([false, false]);
    // A page of its own still changes alone.
    expect([4, 5].map((p) => pageFullBleed(setPageBleed(z, 4, true), p))).toEqual([true, false]);
  });
  it('turning it on takes the frame of the page whose photo is kept', () => {
    const z = make();
    z.pages[2]!.photo = newPhoto('i9');
    const on = setSpanSpread(setPageBleed(z, 3, true), 2, true);
    expect([2, 3].map((p) => pageFullBleed(on, p))).toEqual([true, true]);
  });
  it('an older spread with two different frames is evened out only when it is edited', () => {
    const z = setSpanSpread(make(), 2, true);
    z.pages[1]!.bleed = true;
    expect(syncSpanFrame(z, 4)).toBe(z);
    expect(syncSpanPhotos(z)).toBe(z);
    expect([2, 3].map((p) => pageFullBleed(syncSpanFrame(z, 3), p))).toEqual([false, false]);
    expect([2, 3].map((p) => pageFullBleed(syncSpanFrame(z, 2), p))).toEqual([true, true]);
  });
});

describe('ready-made page styles (#250)', () => {
  const shown = (z: Zine, p: number) => (z.pages[p - 1]!.items ?? []).filter((it) => !it.parked);
  /** Four photos named a (the page's own), b, c, d on page 2. */
  const four = (): Zine => {
    const z = setPageStyle(make(), 2, 'four');
    z.pages[1]!.photo = newPhoto('a');
    z.pages[1]!.items!.forEach((it, i) => (it.photo = newPhoto('bcd'[i]!)));
    return z;
  };

  it('every style can be set on a photo page and on a text page, and is read back', () => {
    for (const p of [2, 3]) for (const s of PAGE_STYLES) expect(pageStyleOf(setPageStyle(make(), p, s), p)).toBe(s);
  });
  it('from any style to any other', () => {
    for (const a of PAGE_STYLES) for (const b of PAGE_STYLES) expect(pageStyleOf(setPageStyle(setPageStyle(make(), 2, a), 2, b), 2)).toBe(b);
  });
  it('the places fill the page between the margins without overlapping', () => {
    for (const s of ['stacked', 'sideBySide', 'bigSmall', 'four'] as const) {
      const z = setPageStyle(make(), 2, s);
      const [W, H] = [148.5, 210]; // the booklet's page, half an A4 sheet
      const page = pageBoxes('photo', W, H).photo!;
      const all = [pageBoxes('photo', W, H, false, boxOptsOf(z, 2)).photo!, ...shown(z, 2).map((it) => itemBox(it, W, H))];
      expect(Math.max(...all.map((b) => b.x + b.w))).toBeCloseTo(page.x + page.w, 6);
      expect(Math.max(...all.map((b) => b.y + b.h))).toBeCloseTo(page.y + page.h, 6);
      all.forEach((a, i) => all.slice(i + 1).forEach((b) => expect(a.x + a.w < b.x || b.x + b.w < a.x || a.y + a.h < b.y || b.y + b.h < a.y).toBe(true)));
    }
  });
  it('photos without a place are kept out of sight and come back', () => {
    let z = setPageStyle(four(), 2, 'stacked');
    expect(shown(z, 2).map((it) => it.photo!.imageId)).toEqual(['b']);
    expect(imageIdsOf(z).sort()).toEqual(['a', 'b', 'c', 'd']);
    z = setPageStyle(z, 2, 'framed');
    expect(shown(z, 2)).toEqual([]);
    expect(itemAt(z.pages[1]!.items, 0.75, 0.75)).toBeNull();
    z = setPageStyle(z, 2, 'words');
    expect(pageHasContent(z, 2)).toBe(false);
    z = setPageStyle(z, 2, 'four');
    expect(z.pages[1]!.photo!.imageId).toBe('a');
    expect(shown(z, 2).map((it) => it.photo!.imageId)).toEqual(['b', 'c', 'd']);
  });
  it('an empty place never pushes a photo out', () => {
    const z = four();
    z.pages[1]!.items![0]!.photo = null;
    expect(shown(setPageStyle(z, 2, 'sideBySide'), 2).map((it) => it.photo?.imageId)).toEqual(['c']);
  });
  it('added words stay, on top of the photos', () => {
    const z = make();
    z.pages[1]!.items = [{ id: 't', kind: 'text', x: 0.1, y: 0.1, w: 0.5, h: 0.2, rotation: 0, text: 'Hi' }];
    expect(setPageStyle(z, 2, 'four').pages[1]!.items!.at(-1)!.id).toBe('t');
    expect(setPageStyle(setPageStyle(z, 2, 'four'), 2, 'framed').pages[1]!.items!.map((it) => it.id)).toEqual(['t']);
  });
  it('leaves the covers and fields it does not know alone', () => {
    const z = make();
    expect(setPageStyle(z, 1, 'four')).toBe(z);
    expect(setPageStyle(z, 8, 'four')).toBe(z);
    Object.assign(z.pages[1]!, { drawing: [1] });
    expect(setPageStyle(z, 2, 'four').pages[1]).toHaveProperty('drawing', [1]);
  });
});
