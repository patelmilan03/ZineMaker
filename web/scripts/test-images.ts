// Writes the synthetic test photos used by the print goldens (D14d) to
// shared/test-images/. Run once with `npm run test-images`; the PNGs are
// committed, so the goldens never depend on this script's output changing.
//
// Each image shows its own orientation and geometry: four coloured quadrants
// (top-left red, top-right green, bottom-left blue, bottom-right yellow), a
// grid line every 100 px, a black block in the top-left corner, an arrow
// pointing up, a centre cross and a grey ramp along the bottom edge.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import zlib from 'node:zlib';

const OUT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../shared/test-images');

type Rgb = [number, number, number];

function crcTable(): Uint32Array {
  const t = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    t[n] = c >>> 0;
  }
  return t;
}
const CRC = crcTable();
function crc32(buf: Uint8Array): number {
  let c = 0xffffffff;
  for (const b of buf) c = CRC[(c ^ b) & 0xff]! ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function chunk(type: string, data: Uint8Array): Buffer {
  const head = Buffer.alloc(8);
  head.writeUInt32BE(data.length, 0);
  head.write(type, 4, 'latin1');
  const body = Buffer.concat([head.subarray(4), Buffer.from(data)]);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(body), 0);
  return Buffer.concat([head.subarray(0, 4), body, crc]);
}

function png(w: number, h: number, pixel: (x: number, y: number) => Rgb): Buffer {
  const raw = Buffer.alloc(h * (1 + w * 3));
  for (let y = 0; y < h; y++) {
    const row = y * (1 + w * 3);
    raw[row] = 0; // filter: none
    for (let x = 0; x < w; x++) {
      const [r, g, b] = pixel(x, y);
      raw[row + 1 + x * 3] = r;
      raw[row + 2 + x * 3] = g;
      raw[row + 3 + x * 3] = b;
    }
  }
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0);
  ihdr.writeUInt32BE(h, 4);
  ihdr[8] = 8; // bit depth
  ihdr[9] = 2; // truecolour
  return Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk('IHDR', ihdr),
    chunk('IDAT', zlib.deflateSync(raw, { level: 9 })),
    chunk('IEND', new Uint8Array(0)),
  ]);
}

function testPattern(w: number, h: number): (x: number, y: number) => Rgb {
  const s = Math.min(w, h);
  const cx = w / 2;
  const cy = h / 2;
  return (x, y) => {
    // Grey ramp along the bottom 6%.
    if (y >= h * 0.94) {
      const v = Math.round((x / (w - 1)) * 255);
      return [v, v, v];
    }
    // Black orientation block, top-left.
    if (x < s * 0.12 && y < s * 0.12) return [0, 0, 0];
    // Up arrow above the centre.
    const ay = cy - s * 0.32;
    const ah = s * 0.14;
    if (y >= ay && y <= ay + ah && Math.abs(x - cx) <= ((y - ay) / ah) * s * 0.08) return [255, 255, 255];
    // Centre cross.
    if ((Math.abs(x - cx) < 3 && Math.abs(y - cy) < s * 0.1) || (Math.abs(y - cy) < 3 && Math.abs(x - cx) < s * 0.1)) {
      return [255, 255, 255];
    }
    // Grid every 100 px.
    if (x % 100 < 2 || y % 100 < 2) return [40, 40, 40];
    const left = x < cx;
    const top = y < cy;
    if (top && left) return [214, 62, 62];
    if (top) return [62, 168, 92];
    if (left) return [60, 98, 200];
    return [236, 200, 60];
  };
}

const IMAGES: Array<[string, number, number]> = [
  ['portrait.png', 1200, 1600],
  ['landscape.png', 1600, 1200],
  ['square.png', 1000, 1000],
  ['small.png', 400, 300], // low resolution on purpose
];

fs.mkdirSync(OUT, { recursive: true });
for (const [name, w, h] of IMAGES) {
  const file = path.join(OUT, name);
  fs.writeFileSync(file, png(w, h, testPattern(w, h)));
  console.log(`${name}: ${w}×${h}, ${fs.statSync(file).size} bytes`);
}
