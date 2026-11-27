// Pure parts of the M3 print pipeline: image sizing, the in-memory image
// store, the test sheet's 5 cm check line (D14g) and PDF file names.
import { describe, expect, it } from 'vitest';
import { MemoryImageStore, type ImageRecord } from '../../src/images/store.ts';
import { previewSize, printDecodeSize } from '../../src/images/sizing.ts';
import { checkLine, CHECK_LINE_MM } from '../../src/pdf/testsheet.ts';
import { pdfFilename } from '../../src/pdf/filename.ts';
import { PT_PER_MM } from '../../src/core/layout.ts';

describe('image sizing (ported from images.js)', () => {
  it('previews fit a 1600 px long edge and never upscale', () => {
    expect(previewSize(4000, 3000)).toEqual({ pw: 1600, ph: 1200 });
    expect(previewSize(1200, 1600)).toEqual({ pw: 1200, ph: 1600 });
    expect(previewSize(800, 600)).toEqual({ pw: 800, ph: 600 });
  });

  it('print decode size covers the slot with 5% headroom, capped at the original', () => {
    expect(printDecodeSize(4000, 3000, 1000, 700)).toEqual({ w: 1050, h: 788 });
    expect(printDecodeSize(1200, 1600, 5000, 6000)).toEqual({ w: 1200, h: 1600 });
    expect(printDecodeSize(400, 300, 0.2, 0.1)).toEqual({ w: 1, h: 1 });
  });
});

describe('MemoryImageStore', () => {
  const rec = (id: string, zineId: string): ImageRecord => ({
    id,
    zineId,
    blob: new Blob(['x']),
    preview: new Blob(['p']),
    w: 10,
    h: 20,
    pw: 10,
    ph: 20,
    createdAt: 0,
  });

  it('stores, finds and deletes images', async () => {
    const s = new MemoryImageStore();
    await s.putImage(rec('a', 'z1'));
    await s.putImage(rec('b', 'z2'));
    expect((await s.getImage('a'))?.zineId).toBe('z1');
    expect(await s.getImage('nope')).toBeNull();
    await s.deleteImage('a');
    expect(await s.getImage('a')).toBeNull();
    expect((await s.getImage('b'))?.w).toBe(10);
  });
});

describe('test sheet check line (D14g)', () => {
  it('is exactly 5 cm, centred, 12 mm above the bottom edge, on every paper', () => {
    for (const [w, h] of [
      [297, 210],
      [279.4, 215.9],
      [420, 297],
      [210, 148],
    ] as const) {
      const c = checkLine(w, h);
      expect(c.line.x2Mm - c.line.x1Mm).toBe(CHECK_LINE_MM);
      expect(CHECK_LINE_MM).toBe(50);
      expect((c.line.x1Mm + c.line.x2Mm) / 2).toBeCloseTo(w / 2, 9);
      expect(c.line.y1Mm).toBe(h - 12);
      expect(c.line.y2Mm).toBe(h - 12);
      expect(c.ticks).toHaveLength(2);
      expect(c.ticks.map((t) => t.x1Mm)).toEqual([c.line.x1Mm, c.line.x2Mm]);
      expect(c.caption).toBe('5 cm: if this measures 5 cm, you printed at 100%');
    }
  });

  it('is 141.73 pt long in the PDF', () => {
    expect(CHECK_LINE_MM * PT_PER_MM).toBeCloseTo(141.732, 3);
  });
});

describe('PDF file names (ported from pdf.js)', () => {
  it('slugs the name, adds the paper and the test-sheet suffix', () => {
    expect(pdfFilename({ name: 'Night Walks!', paper: 'a4' }, false)).toBe('night-walks-a4.pdf');
    expect(pdfFilename({ name: '  ', paper: 'letter' }, true)).toBe('zine-fold-test-letter.pdf');
    expect(pdfFilename({ name: 'x'.repeat(50), paper: 'a5' }, false)).toBe(`${'x'.repeat(40)}-a5.pdf`);
  });
});
