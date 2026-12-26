import { describe, expect, it } from 'vitest';
import { bookShift, dragEnd, dragRange, leafAngle, leafGrid, NX, NY, openness } from '../../src/ui/pagebend.ts';

describe('a drag in the flip-through', () => {
  it('from rest turns one leaf at most, and not past the covers', () => {
    expect(dragRange(2, 4)).toEqual([1, 3]);
    expect(dragRange(0, 4)).toEqual([0, 1]);
    expect(dragRange(4, 4)).toEqual([3, 4]);
    expect(dragRange(1.4, 4)).toEqual([1, 2]); // caught mid-turn
  });
  it('falls back after a short slow drag, turns after a longer one or a flick', () => {
    expect(dragEnd(1, 1.2, 0, -5, 4)).toBe(1);
    expect(dragEnd(1, 1.4, 0, -5, 4)).toBe(2);
    expect(dragEnd(2, 1.6, 0, 5, 4)).toBe(1);
    expect(dragEnd(1, 1.1, 2, -5, 4)).toBe(2);
    expect(dragEnd(1, 1.4, -2, 5, 4)).toBe(1); // flicked back
  });
  it('a page caught mid-turn goes the way it was last moved', () => {
    expect(dragEnd(1.5, 1.6, 0, -1, 4)).toBe(2);
    expect(dragEnd(1.5, 1.6, 0, 1, 4)).toBe(1);
  });
});

describe('the bend', () => {
  it('lies flat at both ends of a turn, outside the fold', () => {
    expect(leafAngle(1, 1, 1, 1, 0.5)).toBeCloseTo(0, 2);
    expect(leafAngle(1, 2, 1, 1, 0.5)).toBeCloseTo(Math.PI, 2);
  });
  it('keeps a leaf one page wide while it bends', () => {
    const g = new Float32Array((NX + 1) * (NY + 1) * 5);
    leafGrid(1, 1.5, 4, 0.7, g);
    let length = 0;
    for (let k = 1; k <= NX; k++) length += Math.hypot(g[k * 5]! - g[k * 5 - 5]!, g[k * 5 + 2]! - g[k * 5 - 3]!);
    expect(length).toBeCloseTo(1, 4);
  });
  it('centres a closed book on its cover and an open one on its fold', () => {
    expect([bookShift(0, 4), bookShift(2, 4), bookShift(4, 4)]).toEqual([-0.5, 0, 0.5]);
    expect([openness(0, 4), openness(1, 4), openness(4, 4)]).toEqual([0, 1, 0]);
  });
});
