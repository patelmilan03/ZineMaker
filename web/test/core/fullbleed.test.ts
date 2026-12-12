import { describe, expect, it } from 'vitest';
import { pageBoxes, pageMargin, pixelsFor } from '../../src/core/layout.ts';
import * as M from '../../src/core/model.ts';

describe('full-bleed photos', () => {
  it('pixels needed for an A5 page at 300 and 200 DPI', () => {
    expect(pixelsFor(148.5, 210, 300)).toEqual({ w: 1754, h: 2481 });
    expect(pixelsFor(25.4, 50.8, 200)).toEqual({ w: 200, h: 400 });
  });

  it('photo and cover boxes cover the whole page, text pages keep their margins', () => {
    const W = 105;
    const H = 148;
    expect(pageBoxes('photo', W, H, true).photo).toEqual({ x: 0, y: 0, w: W, h: H });
    const cover = pageBoxes('cover', W, H, true);
    expect(cover.photo).toEqual({ x: 0, y: 0, w: W, h: H });
    const m = pageMargin(W);
    expect(cover.title!.x).toBe(m);
    expect(cover.title!.y + cover.title!.h).toBeCloseTo(H - m);
    expect(pageBoxes('text', W, H, true)).toEqual(pageBoxes('text', W, H));
    expect(pageBoxes('back', W, H, true)).toEqual(pageBoxes('back', W, H));
    expect(pageBoxes('photo', W, H).photo!.x).toBeGreaterThan(0);
  });

  it('turning full-bleed on resets Fit photos to Fill, and off clears the title style', () => {
    const z = M.createZine({ format: 'booklet', pageCount: 8, paper: 'a4', name: 'T' });
    z.pages[1]!.photo = { ...M.newPhoto('a'), mode: 'fit', panX: 0.2 };
    const on = M.withFullBleed(z, true);
    expect(M.isFullBleed(on)).toBe(true);
    expect(on.pages[1]!.photo!.mode).toBe('fill');
    expect(on.pages[1]!.photo!.panX).toBe(0);
    expect(z.pages[1]!.photo!.mode).toBe('fit'); // original untouched
    on.titleStyle = 'white';
    const off = M.withFullBleed(on, false);
    expect(M.isFullBleed(off)).toBe(false);
    expect(off.titleStyle).toBeUndefined();
    expect(M.titleStyleOf(off)).toBe('outline');
  });
});

describe('per-page full page', () => {
  it('overrides the zine setting for one page only', async () => {
    const M = await import('../../src/core/model.ts');
    const z = M.createZine({ format: 'booklet', pageCount: 8, paper: 'a4' });
    const one = M.setPageBleed(z, 2, true);
    expect(M.pageFullBleed(one, 2)).toBe(true);
    expect(M.pageFullBleed(one, 4)).toBe(false);
    expect(M.pageFullBleed(M.withFullBleed(one, false), 2)).toBe(false);
  });
});
