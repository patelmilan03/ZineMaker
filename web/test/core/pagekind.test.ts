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

  it('leaves the front cover alone, and the choice moves with the content on a swap', () => {
    const z = zine();
    expect(M.setPageKind(z, 1, 'text')).toBe(z);
    const both = M.setPageKind(z, 3, 'photo');
    both.pages[2]!.caption = 'three';
    const swapped = M.swapSpread(both, 2);
    expect(swapped.pages[1]!.caption).toBe('three');
    expect(M.pageRole(swapped, 2)).toBe('photo');
  });
});

describe('photo on the last page', () => {
  it('turns the back cover into a photo page and back', () => {
    const z = M.createZine({ format: 'mini', pageCount: 8, paper: 'a4' });
    expect(M.pageRole(z, 8)).toBe('back');
    const photo = M.setPageKind(z, 8, 'photo');
    expect(M.pageRole(photo, 8)).toBe('photo');
    const back = M.setPageKind(photo, 8, 'text');
    expect(M.pageRole(back, 8)).toBe('back');
    expect(back.pages[7]!.kind).toBeUndefined();
  });
});
