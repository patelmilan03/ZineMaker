import { describe, expect, it } from 'vitest';
import * as M from '../../src/core/model.ts';

describe('photo or text per inner page', () => {
  const zine = () => M.createZine({ format: 'booklet', pageCount: 8, paper: 'a4', name: 'T' });
  const roles = (z: M.Zine) => [2, 3, 4, 5].map((p) => M.pageRole(z, p));

  it('sets one page either way and keeps what was on it', () => {
    const z = zine();
    z.pages[2]!.caption = 'words';
    const both = M.setPageKind(z, 3, 'photo');
    expect(roles(both)).toEqual(['photo', 'photo', 'photo', 'text']);
    expect(both.pages[2]!.caption).toBe('words');
    const back = M.setPageKind(both, 3, 'text');
    expect(back.pages[2]!.kind).toBeUndefined();
    expect(roles(back)).toEqual(['photo', 'text', 'photo', 'text']);
  });

  it('leaves covers alone, and the choice moves with the content on a swap', () => {
    const z = zine();
    expect(M.setPageKind(z, 1, 'text')).toBe(z);
    expect(M.setPageKind(z, 8, 'photo')).toBe(z);
    const both = M.setPageKind(z, 3, 'photo');
    both.pages[2]!.caption = 'three';
    const swapped = M.swapSpread(both, 2);
    expect(swapped.pages[1]!.caption).toBe('three');
    expect(M.pageRole(swapped, 2)).toBe('photo');
  });
});
