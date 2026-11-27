// Ported from zinemaker-handoff/tests/core.test.mjs (text part).
import { describe, expect, it } from 'vitest';
import * as I from '../../src/core/imposition.ts';
import * as L from '../../src/core/layout.ts';
import { courierMeasureEm, fitText, wrapText } from '../../src/core/textfit.ts';

// The demo test's stand-in for a monospaced font: 0.6 em per character.
const mono = (t: string) => t.length * 0.6;

describe('text fit', () => {
  it('wraps words to the line width', () => {
    expect(wrapText('aaa bbb ccc', 4.8, mono)).toEqual(['aaa bbb', 'ccc']);
  });

  it('600 characters fit a mini-zine text page on A4 and Letter', () => {
    const longText = 'word '.repeat(120).trim(); // 599 chars
    for (const paper of ['a4', 'letter'] as const) {
      const ps = I.pageSize('mini', paper);
      const box = L.pageBoxes('text', ps.widthMm, ps.heightMm).full!;
      const rng = L.fullTextRangePt(ps.widthMm);
      const fit = fitText(longText, box, rng.min, rng.max, 1.35, mono);
      expect(fit.fits, `600 chars must fit mini ${paper}: ${fit.sizePt}`).toBe(true);
    }
  });
});

describe('Courier Prime measure (new in M1, D11e)', () => {
  it('is 1228/2048 em per code point', () => {
    expect(courierMeasureEm('abc')).toBe((3 * 1228) / 2048);
    expect(courierMeasureEm('')).toBe(0);
    // A surrogate pair is one code point.
    expect(courierMeasureEm('a\u{1F600}')).toBe((2 * 1228) / 2048);
  });
});
