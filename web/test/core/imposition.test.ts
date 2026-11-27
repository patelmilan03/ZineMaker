// Ported from zinemaker-handoff/tests/core.test.mjs (imposition part).
import { describe, expect, it } from 'vitest';
import * as I from '../../src/core/imposition.ts';
import type { Side } from '../../src/core/imposition.ts';

const fmt = (s: Side) => s.cells.map((c) => c.page).join('|');

describe('mini-zine imposition', () => {
  const mini = I.impose('mini', 8, 'a4');
  const side = mini.sides[0]!;

  it('top row is 5,4,3,2 rotated 180°, bottom row is 6,7,8,1 upright', () => {
    const top = side.cells.filter((c) => c.yMm === 0).sort((a, b) => a.xMm - b.xMm);
    const bot = side.cells.filter((c) => c.yMm > 0).sort((a, b) => a.xMm - b.xMm);
    expect(top.map((c) => c.page)).toEqual([5, 4, 3, 2]);
    expect(top.every((c) => c.rotation === 180)).toBe(true);
    expect(bot.map((c) => c.page)).toEqual([6, 7, 8, 1]);
    expect(bot.every((c) => c.rotation === 0)).toBe(true);
  });

  it('cut line runs across the middle two columns on the centre line', () => {
    const cut = side.marks[0]!;
    expect([cut.x1Mm, cut.x2Mm, cut.y1Mm, cut.y2Mm]).toEqual([297 / 4, (297 * 3) / 4, 105, 105]);
  });

  it('A4 mini page is 74.25 × 105 mm', () => {
    expect(mini.pageWidthMm).toBe(74.25);
    expect(mini.pageHeightMm).toBe(105);
  });
});

describe('booklet imposition', () => {
  it('N=8 matches the brief, flip on short edge', () => {
    const b8 = I.impose('booklet', 8, 'a4');
    expect(b8.sides.map(fmt)).toEqual(['8|1', '2|7', '6|3', '4|5']);
    expect(b8.duplex).toBe('short-edge');
  });

  it('every page appears exactly once and leaves line up, N = 4..40', () => {
    for (let n = 4; n <= 40; n += 4) {
      const imp = I.impose('booklet', n, 'letter');
      const pages = imp.sides.flatMap((s) => s.cells.map((c) => c.page)).sort((a, b) => a - b);
      expect(pages, `n=${n}`).toEqual(Array.from({ length: n }, (_, i) => i + 1));
      expect(imp.sides.length).toBe(n / 2);
      // Physical check: back-left is behind front-right, flip on short edge.
      for (let i = 0; i < n / 4; i++) {
        const f = imp.sides[2 * i]!;
        const b = imp.sides[2 * i + 1]!;
        expect(b.cells[0]!.page).toBe(f.cells[1]!.page + 1);
        expect(b.cells[1]!.page).toBe(f.cells[0]!.page - 1);
      }
    }
  });

  it('N=16 sheet order', () => {
    const b16 = I.impose('booklet', 16, 'a4');
    expect(b16.sides.map(fmt)).toEqual(['16|1', '2|15', '14|3', '4|13', '12|5', '6|11', '10|7', '8|9']);
  });

  it('Letter booklet page is 139.7 × 215.9 mm', () => {
    expect(I.pageSize('booklet', 'letter')).toEqual({ widthMm: 139.7, heightMm: 215.9 });
  });
});

describe('imposition helpers', () => {
  it('rejects invalid page counts, formats and papers', () => {
    expect(() => I.impose('booklet', 10, 'a4')).toThrow();
    expect(() => I.impose('mini', 12, 'a4')).toThrow();
    expect(() => I.impose('mini', 8, 'tabloid' as never)).toThrow();
  });

  it('reading spreads and leaves', () => {
    expect(I.readingSpreads(8)).toEqual([[1], [2, 3], [4, 5], [6, 7], [8]]);
    expect(I.leaves(8)).toEqual([
      { front: 1, back: 2 },
      { front: 3, back: 4 },
      { front: 5, back: 6 },
      { front: 7, back: 8 },
    ]);
  });
});
