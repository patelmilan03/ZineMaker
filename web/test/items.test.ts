import { describe, expect, it } from 'vitest';
import { slotFrac, contentBox, itemAt, moveFrac, resizeFrac, fitInside, nextRotation, ITEM_SLOTS, type PageItem } from '../src/core/items.ts';
import { createZine, imageIdsOf, duplicateZine, pageHasContent } from '../src/core/model.ts';
import { templateFromZine } from '../src/core/template.ts';

const photo = { imageId: 'i1', mode: 'fill' as const, zoom: 1, quarter: 0, fine: 0, panX: 0, panY: 0 };
const item: PageItem = { id: 'a', kind: 'photo', x: 0.1, y: 0.2, w: 0.5, h: 0.3, rotation: 0, photo };

describe('page items', () => {
  it('keeps every slot inside the page', () => {
    for (const s of ITEM_SLOTS) {
      const b = slotFrac(s, 74, 105);
      expect(b.x).toBeGreaterThan(0);
      expect(b.y).toBeGreaterThan(0);
      expect(b.x + b.w).toBeLessThan(1);
      expect(b.y + b.h).toBeLessThan(1);
    }
  });

  it('turns the content box for quarter turns', () => {
    const b = contentBox({ ...item, rotation: 90 }, 100, 200);
    expect(b).toEqual({ x: -30, y: -25, w: 60, h: 50 });
    expect(nextRotation(270)).toBe(0);
  });

  it('finds the topmost item and keeps moves and resizes in bounds', () => {
    expect(itemAt([item, { ...item, id: 'b' }], 0.2, 0.3)?.id).toBe('b');
    expect(itemAt([item], 0.9, 0.9)).toBeNull();
    expect(moveFrac(item, 5, -5)).toMatchObject({ x: 0.75, y: -0.15 });
    expect(resizeFrac(item, -5, 5)).toMatchObject({ w: 0.08, h: 1 });
  });

  it('counts item photos and content, copies them and leaves them out of templates', () => {
    const zine = createZine({ format: 'mini', pageCount: 8, paper: 'a4' });
    zine.pages[2]!.items = [item];
    expect(imageIdsOf(zine)).toEqual(['i1']);
    expect(pageHasContent(zine, 3)).toBe(true);
    expect(duplicateZine(zine, { i1: 'i2' }).pages[2]!.items![0]!.photo!.imageId).toBe('i2');
    expect(JSON.stringify(templateFromZine(zine))).not.toContain('i1"');
  });
});

describe('keeping items inside the page', () => {
  it('stops moves and resizes at the page edge when inside', () => {
    expect(moveFrac(item, 5, -5, true)).toMatchObject({ x: 0.5, y: 0 });
    expect(resizeFrac(item, 5, 5, true)).toMatchObject({ w: 0.9, h: 0.8 });
  });

  it('pulls a hanging item back in', () => {
    expect(fitInside({ x: -0.2, y: 0.9, w: 0.5, h: 0.3 })).toEqual({ x: 0, y: 0.7, w: 0.5, h: 0.3 });
  });
});
