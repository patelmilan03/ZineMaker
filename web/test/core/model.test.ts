// Ported from zinemaker-handoff/tests/core.test.mjs (model + backgrounds part).
import { describe, expect, it } from 'vitest';
import { BACKGROUND } from '../../src/core/config.ts';
import * as M from '../../src/core/model.ts';

describe('model', () => {
  it('page roles and swap layout', () => {
    const z = M.createZine({ format: 'booklet', pageCount: 8, paper: 'a4', name: 'Test' });
    expect([1, 2, 3, 4, 5, 6, 7, 8].map((p) => M.pageRole(z, p))).toEqual([
      'cover',
      'photo',
      'text',
      'photo',
      'text',
      'photo',
      'text',
      'back',
    ]);
    z.pages[1]!.caption = 'left';
    z.pages[2]!.caption = 'right';
    const sw = M.swapLayout(z);
    expect([2, 3].map((p) => M.pageRole(sw, p))).toEqual(['text', 'photo']);
    expect(sw.pages[1]!.caption).toBe('right');
  });

  it('clock and id can be injected (D11g)', () => {
    const deps = { now: () => 1000, newId: () => 'zfixed' };
    const z = M.createZine({ format: 'mini', pageCount: 8, paper: 'a4', name: 'X' }, deps);
    expect([z.id, z.createdAt, z.updatedAt]).toEqual(['zfixed', 1000, 1000]);
    const d = M.duplicateZine(z, {}, { now: () => 2000, newId: () => 'zcopy' });
    expect([d.id, d.createdAt, d.name, d.nameLinked]).toEqual(['zcopy', 2000, 'X copy', false]);
  });
});

describe('backgrounds: zine default + page override', () => {
  it('resolves the page pattern from the zine default or the page override', () => {
    const z = M.createZine({ format: 'mini', pageCount: 8, paper: 'a4', name: 'BG', background: 'squares' });
    expect(M.pageBackground(z, 3).pattern).toBe('squares');
    z.pages[2]!.background = 'dots';
    expect(M.pageBackground(z, 3).pattern).toBe('dots');
    z.pages[3]!.background = 'none';
    expect(M.pageBackground(z, 4).pattern).toBe('none');
    expect(M.pageBackground(z, 5).spacingMm).toBe(BACKGROUND.defaults.spacingMm);
    expect(M.hasPageOverrides(z)).toBe(true);
    const old = { ...z, background: undefined }; // zine saved before backgrounds existed
    expect(M.pageBackground(old, 1).pattern).toBe('none');
  });
});
