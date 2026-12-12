import { describe, expect, it } from 'vitest';
import { crc32, zipStore } from '../../src/pdf/zip.ts';

describe('zip writer', () => {
  it('computes the standard CRC-32', () => {
    expect(crc32(new TextEncoder().encode('123456789'))).toBe(0xcbf43926);
  });

  it('writes entries and a matching directory', () => {
    const a = new Uint8Array([1, 2, 3]);
    const b = new Uint8Array([9]);
    const z = zipStore([
      { name: 'a.jpg', bytes: a },
      { name: 'b.jpg', bytes: b },
    ]);
    const v = new DataView(z.buffer);
    expect(v.getUint32(0, true)).toBe(0x04034b50);
    const end = z.length - 22;
    expect(v.getUint32(end, true)).toBe(0x06054b50);
    expect(v.getUint16(end + 10, true)).toBe(2);
    const cenAt = v.getUint32(end + 16, true);
    expect(v.getUint32(cenAt, true)).toBe(0x02014b50);
    expect(v.getUint32(cenAt + 16, true)).toBe(crc32(a));
    expect(new TextDecoder().decode(z.slice(30, 35))).toBe('a.jpg');
  });
});
