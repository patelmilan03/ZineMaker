import { describe, expect, it } from 'vitest';
import { inkOn, meanLuminance } from '../../src/core/titleink.ts';

const grey = (...values: number[]) => values.flatMap((v) => [v, v, v, 255]);

describe('title colour from the photo (#249)', () => {
  it('measures brightness from black to white', () => {
    expect(meanLuminance(grey(0))).toBe(0);
    expect(meanLuminance(grey(255))).toBeCloseTo(1, 9);
    expect(meanLuminance(grey(0, 255))).toBeCloseTo(0.5, 9);
    expect(meanLuminance([0, 255, 0, 255])).toBeGreaterThan(meanLuminance([0, 0, 255, 255]));
    expect(meanLuminance([])).toBe(0);
  });
  it('black on light, white on dark, whichever is easier to read in between', () => {
    expect(inkOn(1)).toBe('black');
    expect(inkOn(0)).toBe('white');
    expect(inkOn(meanLuminance(grey(100)))).toBe('white');
    expect(inkOn(meanLuminance(grey(140)))).toBe('black');
  });
});
