import { describe, expect, it } from 'vitest';
import { impose, pageSize, sheetCount, sheetsOfPlan, validatePageCount, POSTER_PAGE } from '../../src/core/imposition.ts';

describe('accordion', () => {
  it('is 8 tall panels on two single-sided sheets', () => {
    const plan = impose('accordion', 8, 'a4');
    expect(plan.duplex).toBe('single-sided');
    expect(plan.sides.map((s) => s.cells.map((c) => c.page))).toEqual([[1, 2, 3, 4], [5, 6, 7, 8]]);
    expect(sheetsOfPlan(plan)).toBe(2);
    expect(sheetCount('accordion', 8)).toBe(2);
    const p = pageSize('accordion', 'a4');
    expect(p.widthMm).toBeCloseTo(74.25);
    expect(p.heightMm).toBe(210);
    expect(() => validatePageCount('accordion', 12)).toThrow();
  });
});

describe('poster zine', () => {
  it('has the mini pages on the front and the poster on the back of one sheet', () => {
    const plan = impose('poster', 8, 'a4');
    expect(plan.duplex).toBe('short-edge');
    expect(sheetsOfPlan(plan)).toBe(1);
    expect(plan.sides[0]!.cells.map((c) => c.page).sort()).toEqual([1, 2, 3, 4, 5, 6, 7, 8]);
    const back = plan.sides[1]!.cells;
    expect(back).toHaveLength(1);
    expect(back[0]!.page).toBe(POSTER_PAGE);
    expect(back[0]!.widthMm).toBe(plan.sheetWidthMm);
    expect(pageSize('poster', 'a4')).toEqual(pageSize('mini', 'a4'));
    expect(pageSize('posterSheet', 'a4').widthMm).toBe(297);
  });
});

describe('single folio', () => {
  it('is a 4-page booklet on one sheet', () => {
    const plan = impose('booklet', 4, 'a4');
    expect(sheetsOfPlan(plan)).toBe(1);
    expect(plan.sides[0]!.cells.map((c) => c.page)).toEqual([4, 1]);
    expect(plan.sides[1]!.cells.map((c) => c.page)).toEqual([2, 3]);
  });
});
