// Sample zines for a first visit, ported from the demo's samples.js. The
// (abstract scenes and shapes, no people), stored like user photos.

import { createZine, newPhoto, type Page, type Zine } from '../core/model.ts';
import type { FormatKey, PaperKey } from '../core/config.ts';
import { importCanvas } from '../images/images.ts';
import * as store from './storage.ts';

type Ctx = CanvasRenderingContext2D;
type Rnd = () => number;

function rng(seed: number): Rnd {
  let s = seed % 2147483647;
  if (s <= 0) s += 2147483646;
  return () => (s = (s * 16807) % 2147483647) / 2147483647;
}

let grainTile: HTMLCanvasElement | null = null;
function grain(ctx: Ctx, w: number, h: number, alpha: number): void {
  if (!grainTile) {
    grainTile = document.createElement('canvas');
    grainTile.width = grainTile.height = 160;
    const g = grainTile.getContext('2d')!;
    const d = g.createImageData(160, 160);
    const r = rng(7);
    for (let i = 0; i < d.data.length; i += 4) {
      const v = Math.floor(r() * 255);
      d.data[i] = d.data[i + 1] = d.data[i + 2] = v;
      d.data[i + 3] = 255;
    }
    g.putImageData(d, 0, 0);
  }
  ctx.save();
  ctx.globalAlpha = alpha;
  ctx.globalCompositeOperation = 'overlay';
  const scale = Math.max(1, w / 900);
  ctx.scale(scale, scale);
  ctx.fillStyle = ctx.createPattern(grainTile, 'repeat')!;
  ctx.fillRect(0, 0, w / scale, h / scale);
  ctx.restore();
}

function lin(ctx: Ctx, x0: number, y0: number, x1: number, y1: number, stops: Array<[number, string]>): CanvasGradient {
  const g = ctx.createLinearGradient(x0, y0, x1, y1);
  stops.forEach(([o, c]) => g.addColorStop(o, c));
  return g;
}

// ---------------------------------------------------------------- styles
const styles: Record<string, (ctx: Ctx, w: number, h: number, r: Rnd) => void> = {
  night(ctx, w, h, r) {
    ctx.fillStyle = lin(ctx, 0, 0, 0, h, [[0, '#141a3a'], [0.6, '#2b2557'], [1, '#4a2f5e']]);
    ctx.fillRect(0, 0, w, h);
    // bokeh lights
    for (let i = 0; i < 70; i++) {
      const x = r() * w;
      const y = h * 0.25 + r() * h * 0.6;
      const rad = (0.01 + r() * 0.05) * w;
      const hue = [38, 48, 330, 200][Math.floor(r() * 4)];
      const g = ctx.createRadialGradient(x, y, 0, x, y, rad);
      g.addColorStop(0, `hsla(${hue},95%,72%,${0.35 + r() * 0.4})`);
      g.addColorStop(1, `hsla(${hue},95%,60%,0)`);
      ctx.fillStyle = g;
      ctx.beginPath();
      ctx.arc(x, y, rad, 0, Math.PI * 2);
      ctx.fill();
    }
    // rooftops
    ctx.fillStyle = '#0d1027';
    let x = 0;
    ctx.beginPath();
    ctx.moveTo(0, h);
    while (x < w) {
      const bw = w * (0.08 + r() * 0.14);
      const bh = h * (0.12 + r() * 0.22);
      ctx.lineTo(x, h - bh);
      ctx.lineTo(x + bw, h - bh);
      x += bw;
    }
    ctx.lineTo(w, h);
    ctx.fill();
    // lit windows
    ctx.fillStyle = 'rgba(255,205,120,0.85)';
    for (let i = 0; i < 40; i++) {
      const wx = r() * w;
      const wy = h - r() * h * 0.2;
      ctx.fillRect(wx, wy, w * 0.012, h * 0.012);
    }
    // moon
    ctx.fillStyle = '#f3ecd8';
    ctx.beginPath();
    ctx.arc(w * (0.2 + r() * 0.6), h * 0.16, w * 0.07, 0, Math.PI * 2);
    ctx.fill();
  },
  dusk(ctx, w, h, r) {
    ctx.fillStyle = lin(ctx, 0, 0, 0, h * 0.7, [[0, '#f6c9a8'], [0.55, '#e99a9a'], [1, '#9c86b8']]);
    ctx.fillRect(0, 0, w, h);
    ctx.fillStyle = '#fff1d6';
    ctx.beginPath();
    ctx.arc(w * (0.3 + r() * 0.4), h * 0.42, w * 0.16, 0, Math.PI * 2);
    ctx.fill();
    const layers = ['#8d79a9', '#6b5e93', '#4c4777', '#33345a'];
    layers.forEach((col, i) => {
      const base = h * (0.5 + i * 0.12);
      ctx.fillStyle = col;
      ctx.beginPath();
      ctx.moveTo(0, h);
      ctx.lineTo(0, base);
      const steps = 6;
      for (let s = 0; s <= steps; s++) {
        const px = (s / steps) * w;
        const py = base - Math.sin(s * 1.3 + i + r()) * h * 0.05 - r() * h * 0.04;
        ctx.quadraticCurveTo(px - w / steps / 2, py - h * 0.03, px, py);
      }
      ctx.lineTo(w, h);
      ctx.fill();
    });
  },
  riso(ctx, w, h, r) {
    ctx.fillStyle = '#f4efe6';
    ctx.fillRect(0, 0, w, h);
    ctx.globalCompositeOperation = 'multiply';
    const inks = ['#ff6c8f', '#3d7bd9', '#ffd23f', '#2bb3a0'];
    for (let i = 0; i < 7; i++) {
      ctx.fillStyle = inks[i % inks.length]!;
      ctx.globalAlpha = 0.85;
      const x = r() * w;
      const y = r() * h;
      if (i % 3 === 0) {
        ctx.save();
        ctx.translate(x, y);
        ctx.rotate(r() * Math.PI);
        ctx.fillRect(-w * 0.25, -h * 0.08, w * 0.5, h * 0.16);
        ctx.restore();
      } else {
        ctx.beginPath();
        ctx.arc(x, y, w * (0.15 + r() * 0.25), 0, Math.PI * 2);
        ctx.fill();
      }
    }
    // halftone band
    ctx.globalAlpha = 0.9;
    ctx.fillStyle = '#3d7bd9';
    const step = w / 36;
    const by = h * (0.2 + r() * 0.6);
    for (let y = by - h * 0.12; y < by + h * 0.12; y += step) {
      for (let x = 0; x < w; x += step) {
        const d = 1 - Math.abs(y - by) / (h * 0.12);
        ctx.beginPath();
        ctx.arc(x + step / 2, y, (step / 2) * d * 0.9, 0, Math.PI * 2);
        ctx.fill();
      }
    }
    ctx.globalAlpha = 1;
    ctx.globalCompositeOperation = 'source-over';
  },
  botanic(ctx, w, h, r) {
    ctx.fillStyle = lin(ctx, 0, 0, w, h, [[0, '#e9efe1'], [1, '#d4dfc9']]);
    ctx.fillRect(0, 0, w, h);
    const greens = ['#2f6b4f', '#4f8a5b', '#7aa35f', '#1f4d3c', '#a2b86a'];
    for (let i = 0; i < 9; i++) {
      const sx = w * (0.1 + r() * 0.8);
      const sy = h;
      const tx = sx + (r() - 0.5) * w * 0.4;
      const ty = h * (0.15 + r() * 0.4);
      ctx.strokeStyle = '#2d4a3a';
      ctx.lineWidth = w * 0.006;
      ctx.beginPath();
      ctx.moveTo(sx, sy);
      ctx.quadraticCurveTo((sx + tx) / 2 + (r() - 0.5) * w * 0.2, (sy + ty) / 2, tx, ty);
      ctx.stroke();
      for (let l = 0; l < 6; l++) {
        const t = 0.25 + l * 0.12;
        const lx = sx + (tx - sx) * t;
        const ly = sy + (ty - sy) * t;
        ctx.save();
        ctx.translate(lx, ly);
        ctx.rotate((l % 2 ? 1 : -1) * (0.6 + r() * 0.5));
        ctx.fillStyle = greens[Math.floor(r() * greens.length)]!;
        ctx.beginPath();
        ctx.ellipse(w * 0.05, 0, w * 0.06, w * 0.022, 0, 0, Math.PI * 2);
        ctx.fill();
        ctx.restore();
      }
    }
    ctx.fillStyle = '#e8a33d';
    for (let i = 0; i < 5; i++) {
      ctx.beginPath();
      ctx.arc(w * r(), h * (0.15 + r() * 0.5), w * 0.02, 0, Math.PI * 2);
      ctx.fill();
    }
  },
  sea(ctx, w, h, r) {
    ctx.fillStyle = lin(ctx, 0, 0, 0, h * 0.45, [[0, '#cfe3ef'], [1, '#f4e2c8']]);
    ctx.fillRect(0, 0, w, h * 0.45);
    ctx.fillStyle = lin(ctx, 0, h * 0.45, 0, h, [[0, '#4b8fb0'], [1, '#18405e']]);
    ctx.fillRect(0, h * 0.45, w, h * 0.55);
    ctx.strokeStyle = 'rgba(255,255,255,0.55)';
    for (let i = 0; i < 26; i++) {
      const y = h * 0.47 + (i / 26) ** 1.4 * h * 0.53;
      ctx.lineWidth = w * (0.002 + (i / 26) * 0.006);
      ctx.beginPath();
      const x0 = r() * w * 0.6;
      ctx.moveTo(x0, y);
      ctx.lineTo(x0 + w * (0.1 + r() * 0.35), y);
      ctx.stroke();
    }
    ctx.fillStyle = '#2c2a3a';
    ctx.beginPath();
    ctx.moveTo(w * 0.62, h * 0.45);
    ctx.lineTo(w * 0.7, h * 0.36);
    ctx.lineTo(w * 0.78, h * 0.4);
    ctx.lineTo(w * 0.9, h * 0.45);
    ctx.fill();
  },
};

export function generateArt(style: string, w: number, h: number, seed: number): HTMLCanvasElement {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  const ctx = c.getContext('2d')!;
  styles[style]!(ctx, w, h, rng(seed));
  grain(ctx, w, h, 0.16);
  return c;
}

// ---------------------------------------------------------------- zines
interface SampleSpec {
  name: string;
  format: FormatKey;
  pageCount: number;
  paper: PaperKey;
  art: Array<[string, number]>;
  size: [number, number];
  text: Record<number, Partial<Page>>;
}

const SAMPLE_SET: SampleSpec[] = [
  {
    name: 'Night Walks',
    format: 'mini',
    pageCount: 8,
    paper: 'a4',
    art: [['night', 11], ['night', 23], ['dusk', 5], ['night', 41]],
    size: [1100, 1550],
    text: {
      3: { textMode: 'caption', caption: 'Left the house at eleven. The street was quieter than my head.' },
      5: {
        textMode: 'full',
        body:
          'Some streets only make sense after dark. The bakery shutters are down, the bus stop glows like a small aquarium, and every lit window is a tiny stage. I walk until my thoughts get quiet enough to hear the city hum.',
      },
      7: { textMode: 'caption', caption: 'Home by one. Shoes off, head clear.' },
      8: { backMode: 'text', backText: 'Printed on a Tuesday.' },
    },
  },
  {
    name: 'Soft Geometry',
    format: 'booklet',
    pageCount: 8,
    paper: 'a4',
    art: [['riso', 3], ['riso', 17], ['riso', 29], ['riso', 8]],
    size: [1700, 2400],
    text: {
      3: { textMode: 'caption', caption: 'Circles are squares that stopped worrying.' },
      5: {
        textMode: 'full',
        body: 'A study in overlapping shapes. Pink over blue makes a colour that has no name yet. Yellow over everything makes it louder.',
      },
      7: { textMode: 'blank' },
      8: { backMode: 'blank' },
    },
  },
  {
    name: 'Field Notes',
    format: 'mini',
    pageCount: 8,
    paper: 'letter',
    art: [['botanic', 13], ['sea', 31], ['dusk', 19], ['botanic', 52]],
    size: [1100, 1550],
    text: {
      3: {
        textMode: 'full',
        body: 'Morning: fog on the lower field, light like milk. Counted eleven kinds of green before breakfast.',
      },
      5: { textMode: 'caption', caption: 'The tide came in faster than the plan.' },
      7: { textMode: 'caption', caption: 'Evening. The hills turn the colour of tea.' },
      8: { backMode: 'text', backText: 'Made with paper, scissors and patience.' },
    },
  },
];

/** Build the sample zines; returns them in library order. */
export const SAMPLE_NAMES = SAMPLE_SET.map((s) => s.name);

export async function seedSamples(onProgress?: (f: number) => void, only?: readonly string[]): Promise<Zine[]> {
  const out: Zine[] = [];
  let step = 0;
  const total = SAMPLE_SET.reduce((n, s) => n + (!only || only.includes(s.name) ? s.art.length : 0), 0);
  for (let si = 0; si < SAMPLE_SET.length; si++) {
    const spec = SAMPLE_SET[si]!;
    if (only && !only.includes(spec.name)) continue;
    const zine = createZine({ format: spec.format, pageCount: spec.pageCount, paper: spec.paper, name: spec.name });
    zine.sample = true;
    zine.createdAt = Date.now() - (SAMPLE_SET.length - si) * 60000;
    zine.updatedAt = zine.createdAt;
    const photoPages = [1, 2, 4, 6];
    for (let i = 0; i < photoPages.length; i++) {
      const [style, seed] = spec.art[i]!;
      const canvas = generateArt(style, spec.size[0], spec.size[1], seed);
      const id = await importCanvas(canvas, zine.id, 0.9);
      canvas.width = canvas.height = 0;
      zine.pages[photoPages[i]! - 1]!.photo = newPhoto(id);
      step++;
      onProgress?.(step / total);
      await new Promise((r) => setTimeout(r, 0));
    }
    zine.pages[0]!.title = spec.name;
    for (const [p, fields] of Object.entries(spec.text)) Object.assign(zine.pages[Number(p) - 1]!, fields);
    await store.putZine(zine);
    out.push(zine);
  }
  return out;
}
