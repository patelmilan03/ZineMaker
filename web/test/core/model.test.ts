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

describe('changeFormat: switch format or page count after creating', () => {
  const filled = (format: 'mini' | 'booklet', pageCount: number) => {
    const z = M.createZine({ format, pageCount, paper: 'a4', name: 'Cover' });
    z.pages.forEach((p, i) => {
      const n = i + 1;
      const role = M.pageRole(z, n);
      if (role === 'photo') p.photo = M.newPhoto(`img${n}`);
      if (role === 'text') p.caption = `caption ${n}`;
      if (role === 'back') {
        p.backMode = 'text';
        p.backText = 'the end';
      }
    });
    return z;
  };

  it('mini to booklet of 8 keeps every page as it was', () => {
    const z = filled('mini', 8);
    const r = M.changeFormat(z, 'booklet', 8);
    expect(r.zine.format).toBe('booklet');
    expect(r.zine.pageCount).toBe(8);
    expect(r.zine.pages).toEqual(z.pages);
    expect(r.lostPages).toEqual([]);
  });

  it('growing adds blank pages before the back cover', () => {
    const z = filled('booklet', 8);
    const r = M.changeFormat(z, 'booklet', 12);
    expect(r.zine.pages).toHaveLength(12);
    expect(r.zine.pages.slice(0, 7)).toEqual(z.pages.slice(0, 7));
    expect(r.zine.pages.slice(7, 11)).toEqual([M.newPage(), M.newPage(), M.newPage(), M.newPage()]);
    expect(r.zine.pages[11]).toEqual(z.pages[7]);
    expect(r.lostPages).toEqual([]);
  });

  it('shrinking drops inner pages from the end and names the ones with content', () => {
    const z = filled('booklet', 16);
    z.pages[12]!.caption = ''; // page 13 (a text page) is empty
    const r = M.changeFormat(z, 'mini', 99); // a mini is always 8 pages
    expect(r.zine.format).toBe('mini');
    expect(r.zine.pageCount).toBe(8);
    expect(r.zine.pages.slice(0, 7)).toEqual(z.pages.slice(0, 7));
    expect(r.zine.pages[7]).toEqual(z.pages[15]);
    expect(r.lostPages).toEqual([8, 9, 10, 11, 12, 14, 15]);
  });

  it('keeps everything else and the input untouched', () => {
    const z = filled('booklet', 12);
    const before = JSON.stringify(z);
    const r = M.changeFormat(z, 'booklet', 8);
    expect(JSON.stringify(z)).toBe(before);
    expect([r.zine.id, r.zine.name, r.zine.paper, r.zine.layout, r.zine.updatedAt]).toEqual([z.id, z.name, z.paper, z.layout, z.updatedAt]);
  });

  it('refuses page counts the format does not have', () => {
    expect(() => M.changeFormat(filled('mini', 8), 'booklet', 10)).toThrow();
  });
});
