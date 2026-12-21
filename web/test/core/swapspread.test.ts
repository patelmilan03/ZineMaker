import { describe, expect, it } from 'vitest';
import * as M from '../../src/core/model.ts';

describe('per-spread side swap', () => {
  const zine = () => {
    const z = M.createZine({ format: 'booklet', pageCount: 8, paper: 'a4', name: 'T' });
    z.pages[1]!.caption = 'two';
    z.pages[2]!.caption = 'three';
    return z;
  };

  it('flips one spread only, content following its role', () => {
    const z = M.swapSpread(zine(), 3);
    expect([2, 3, 4, 5].map((p) => M.pageRole(z, p))).toEqual(['text', 'photo', 'photo', 'text']);
    expect(z.pages[1]!.caption).toBe('three');
    expect(M.partnerPage(z, 2)).toBe(3);
    const back = M.swapSpread(z, 2);
    expect(back.swappedSpreads).toBeUndefined();
    expect(back.pages[1]!.caption).toBe('two');
  });

  it('composes with the zine-wide swap, leaves covers alone, and is dropped with its pages', () => {
    const z = M.swapLayout(M.swapSpread(zine(), 2));
    expect([2, 3, 4, 5].map((p) => M.pageRole(z, p))).toEqual(['photo', 'text', 'text', 'photo']);
    expect(M.swapSpread(z, 1)).toBe(z);
    expect(M.partnerPage(z, 8)).toBe(8);
    const long = M.swapSpread(M.createZine({ format: 'booklet', pageCount: 12, paper: 'a4' }), 10);
    expect(M.changeFormat(long, 'mini', 8).zine.swappedSpreads).toBeUndefined();
  });
});
