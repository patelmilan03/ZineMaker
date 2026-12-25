import { describe, expect, it } from 'vitest';
import { createZine, setPhotoLayout, setSpanSpread, setPageBleed, syncSpanFrame, syncSpanPhotos, pageFullBleed, boxOptsOf, newPhoto, type Zine } from '../../src/core/model.ts';
import { pageBoxes } from '../../src/core/layout.ts';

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
