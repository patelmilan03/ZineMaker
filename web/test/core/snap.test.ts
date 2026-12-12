import { describe, expect, it } from 'vitest';
import { snapToCentre } from '../../src/core/items.ts';
import { imagesFilename } from '../../src/pdf/filename.ts';

describe('centre snap while dragging a box', () => {
  const box = { x: 0.152, y: 0.1, w: 0.7, h: 0.2 };

  it('snaps and shows a guide only on the axis that is near the centre', () => {
    const s = snapToCentre(box, 0.02, 0.02);
    expect([s.vertical, s.horizontal]).toEqual([true, false]);
    expect(s.frac.x).toBeCloseTo(0.15);
    expect(s.frac.y).toBe(0.1);
  });

  it('leaves a box that is further away alone', () => {
    const s = snapToCentre({ ...box, x: 0.2 }, 0.02, 0.02);
    expect([s.vertical, s.horizontal]).toEqual([false, false]);
    expect(s.frac.x).toBe(0.2);
  });
});

describe('sheet picture file names', () => {
  const zine = { name: 'My Zine', paper: 'a4' as const };
  it('is one picture for one sheet side, a zip for several', () => {
    expect(imagesFilename(zine, 'jpeg', false)).toBe('my-zine-a4.jpg');
    expect(imagesFilename(zine, 'png', false)).toBe('my-zine-a4.png');
    expect(imagesFilename(zine, 'png', true)).toBe('my-zine-a4-png.zip');
  });
});
