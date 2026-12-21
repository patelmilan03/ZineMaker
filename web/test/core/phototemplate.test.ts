import { describe, expect, it } from 'vitest';
import * as M from '../../src/core/model.ts';

describe('full-screen photos template', () => {
  it('makes every page a full-bleed photo, both covers included', () => {
    for (const [format, pageCount] of [['mini', 8], ['booklet', 12]] as const) {
      const z = M.photoTemplate(M.createZine({ format, pageCount, paper: 'a4' }));
      expect(M.isFullBleed(z)).toBe(true);
      const roles = z.pages.map((_, i) => M.pageRole(z, i + 1));
      expect(roles).toEqual(['cover', ...Array(pageCount - 1).fill('photo')]);
    }
  });
});
