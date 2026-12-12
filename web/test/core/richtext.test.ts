import { describe, expect, it } from 'vitest';
import { wrapRich, wrapText, courierMeasureEm, fitRichText, fitText } from '../../src/core/textfit.ts';
import { styledCharEm, fontCharEm, toggleMark, rebaseMarks, cleanTextStyle } from '../../src/core/richtext.ts';
import { TYPE, FONT_IDS, FONTS, isAllowed } from '../../src/core/config.ts';
import { pageBoxes, fullTextRangePt } from '../../src/core/layout.ts';

const LOREM = 'We drove out before dawn with a thermos and the radio on. By noon the road was dust and the map was wrong, so we stopped asking it.';

describe('rich text', () => {
  it('Courier Prime measures exactly like courierMeasureEm', () => {
    for (const ch of 'aZ09 .,é€—') expect(fontCharEm('mono', false, ch.codePointAt(0)!)).toBe(TYPE.advanceEm);
    expect(fontCharEm('mono', true, 0x1f600)).toBe(TYPE.advanceEm);
  });

  it('plain Courier wraps and fits exactly like the original', () => {
    const em = styledCharEm('mono', false, []);
    for (const text of [LOREM, 'two  spaces   here', 'a\n\nb\r\nc\n\n', 'supercalifragilisticexpialidocious x', '']) {
      for (const max of [3, 7.5, 20, 60]) expect(wrapRich(text, max, em).map((l) => l.text)).toEqual(wrapText(text, max, courierMeasureEm));
    }
    const box = pageBoxes('text', 105, 148.5).full!;
    const r = fullTextRangePt(105);
    const a = fitRichText(LOREM.repeat(4), box, r.min, r.max, 1.35, em);
    const b = fitText(LOREM.repeat(4), box, r.min, r.max, 1.35, courierMeasureEm);
    expect(a.lines).toEqual(b.lines);
    expect(a.sizePt).toBe(b.sizePt);
  });

  it('a narrower font fits more per line than Courier', () => {
    const narrow = wrapRich(LOREM, 30, styledCharEm('condensed', false, [])).length;
    const mono = wrapRich(LOREM, 30, styledCharEm('mono', false, [])).length;
    expect(narrow).toBeLessThan(mono);
  });

  it('bold marks widen proportional text', () => {
    const plain = styledCharEm('sans', false, []);
    const bold = styledCharEm('sans', false, [{ start: 0, end: 5, bold: true }]);
    expect(bold(0x57, 0)).toBeGreaterThan(plain(0x57, 0));
    expect(bold(0x57, 6)).toBe(plain(0x57, 6));
  });

  it('toggles and carries marks', () => {
    const m = toggleMark('hello world', [], 2, 2, 'bold');
    expect(m).toEqual([{ start: 0, end: 5, bold: true }]);
    expect(toggleMark('hello world', m, 0, 5, 'bold')).toEqual([]);
    expect(rebaseMarks('hello world', 'hellooo world', m)).toEqual([{ start: 0, end: 7, bold: true }]);
    expect(rebaseMarks('hello world', 'world', m)).toEqual([]);
  });

  it('drops empty styles so plain pages store nothing new', () => {
    expect(cleanTextStyle({ font: 'mono', marks: { body: [] } })).toBeUndefined();
  });

  it('only sans and serif fonts are free', () => {
    expect(FONT_IDS.map((id) => isAllowed(FONTS[id].feature, false))).toEqual([false, true, true, false, false, false]);
  });
});

describe('bold on a bold title', () => {
  it('a bold mark lightens a bold block', () => {
    const base = styledCharEm('sans', true, []);
    const marked = styledCharEm('sans', true, [{ start: 0, end: 5, bold: true }]);
    expect(marked(0x57, 0)).toBeLessThan(base(0x57, 0));
    expect(marked(0x57, 6)).toBe(base(0x57, 6));
  });
});
