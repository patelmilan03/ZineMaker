import { describe, expect, it } from 'vitest';
import { blankLens, deskLens, deskPoint, lensAt, pixelOf, shot, warp } from '../../src/desk/camera.ts';
import { recolour } from '../../src/desk/pictures.ts';

/** Where a css matrix3d puts a flat point. */
function through(matrix: string, x: number, y: number): [number, number] {
  const m = matrix.slice(9, -1).split(',').map(Number);
  const w = m[3]! * x + m[7]! * y + m[15]!;
  return [(m[0]! * x + m[4]! * y + m[12]!) / w, (m[1]! * x + m[5]! * y + m[13]!) / w];
}

describe('the pictures that open the front page', () => {
  it('lands every point of the desk where the live camera sees it', () => {
    for (const [W, H] of [[1440, 900], [390, 844]] as const) {
      for (const p of [0, 0.4, 1, 1.5]) {
        const from = deskLens(W < 861);
        const to = lensAt(p, W, H, 0.3, -0.2);
        const matrix = warp(from, to, 0.03);
        for (const [x, z] of [[0, 0], [1.4, -1], [-1.2, 0.9]] as const) {
          const got = through(matrix, ...pixelOf(from, x, 0.03, z));
          const want = pixelOf(to, x, 0.03, z);
          expect(got[0]).toBeCloseTo(want[0], 1);
          expect(got[1]).toBeCloseTo(want[1], 1);
        }
      }
    }
  });
  it('finds the desk point under a pixel', () => {
    const lens = blankLens(false);
    const [x, z] = deskPoint(lens, ...pixelOf(lens, 0.7, 0.04, -0.5), 0.04);
    expect(x).toBeCloseTo(0.7, 6);
    expect(z).toBeCloseTo(-0.5, 6);
  });
  it('starts closer on a phone and meets the same path at beat 1', () => {
    expect(shot(0, true)).not.toEqual(shot(0, false));
    expect(shot(1, true)).toEqual(shot(1, false));
  });
});

describe('another mat colour in the pictures', () => {
  const paint = (rgb: number[]) => {
    const px = new Uint8ClampedArray([...rgb, 255]);
    recolour(px, [41, 37, 114], [220, 218, 247]);
    return [...px].slice(0, 3) as [number, number, number];
  };
  it('turns the green mat blue', () => {
    const [r, g, b] = paint([11, 76, 59]);
    expect(b).toBeGreaterThan(80);
    expect(b).toBeGreaterThan(2 * Math.max(r, g));
  });
  it('leaves wood, paper, metal and the blue print alone', () => {
    for (const rgb of [[100, 58, 14], [245, 236, 220], [90, 90, 92], [20, 60, 130]]) expect(paint(rgb)).toEqual(rgb);
  });
});
