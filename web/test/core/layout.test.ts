// Ported from zinemaker-handoff/tests/core.test.mjs (photo maths part).
import { describe, expect, it } from 'vitest';
import * as L from '../../src/core/layout.ts';

const slot = { x: 0, y: 0, w: 100, h: 150 };

describe('photo maths', () => {
  it('fill covers the slot and pan is clamped', () => {
    const r = L.resolvePhoto(slot, { mode: 'fill', zoom: 1, quarter: 0, fine: 0, panX: 5, panY: 0 }, 3000, 4000);
    expect(Math.abs(r.scale - Math.max(100 / 3000, 150 / 4000))).toBeLessThan(1e-9);
    // Pan clamped: image 3000 * 0.0375 = 112.5 mm wide vs 100 mm, so at most 6.25 mm.
    expect(Math.abs(r.cx - 50 - 6.25), String(r.cx)).toBeLessThan(1e-6);
  });

  it('rotated fill still covers every slot corner', () => {
    for (const fine of [-45, -20, 7, 33, 45]) {
      const q = L.resolvePhoto(slot, { mode: 'fill', zoom: 1, quarter: 1, fine, panX: 1, panY: -1 }, 3000, 4000);
      for (const [x, y] of [
        [0, 0],
        [100, 0],
        [0, 150],
        [100, 150],
      ] as const) {
        const dx = x - q.cx;
        const dy = y - q.cy;
        const c = Math.cos(-q.angle);
        const s = Math.sin(-q.angle);
        const ix = dx * c - dy * s;
        const iy = dx * s + dy * c;
        const inside = Math.abs(ix) <= (3000 * q.scale) / 2 + 1e-6 && Math.abs(iy) <= (4000 * q.scale) / 2 + 1e-6;
        expect(inside, `corner out fine=${fine}`).toBe(true);
      }
    }
  });

  it('fit at zoom 1 is centred and has a DPI', () => {
    const f = L.resolvePhoto(slot, { mode: 'fit', zoom: 1, quarter: 0, fine: 0, panX: 0.3, panY: 0.3 }, 3000, 4000);
    expect(f.panX).toBe(0);
    expect(f.dpi).toBeGreaterThan(0);
  });

  it('DPI status thresholds', () => {
    expect(L.dpiStatus(310)).toBe('ok');
    expect(L.dpiStatus(200)).toBe('warn');
    expect(L.dpiStatus(100)).toBe('low');
  });
});

describe('panLimitFractions', () => {
  it('is zero when the photo exactly fills the box and grows with zoom', async () => {
    const { panLimitFractions } = await import('../../src/core/layout.ts');
    const slot = { x: 0, y: 0, w: 100, h: 100 };
    const base = { mode: 'fill' as const, zoom: 1, quarter: 0, fine: 0, panX: 0, panY: 0 };
    const sq = panLimitFractions(slot, base, 1000, 1000);
    expect(sq.x).toBeCloseTo(0);
    expect(sq.y).toBeCloseTo(0);
    const wide = panLimitFractions(slot, base, 2000, 1000);
    expect(wide.x).toBeCloseTo(0.5);
    expect(wide.y).toBeCloseTo(0);
    const zoomed = panLimitFractions(slot, { ...base, zoom: 2 }, 1000, 1000);
    expect(zoomed.x).toBeCloseTo(0.5);
    expect(zoomed.y).toBeCloseTo(0.5);
  });
});
