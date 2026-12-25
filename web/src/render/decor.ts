// Draws photo looks, stickers and finger drawing. render.ts calls it for every
// page, so screen, thumbnails and print agree (D2c).

import { FONTS, type FontId } from '../core/config.ts';
import { CAP_EM, STICKER_INK, TAPES, TOOLS, onStickerColor, stickerWords, type Sticker, type Stroke } from '../core/decor.ts';
import { applyLook, lookKey, lookSize, type LookSettings } from '../core/looks.ts';
import { styledCharEm } from '../core/richtext.ts';
import { FONT_STACK } from './fonts.ts';

type Drawable = CanvasImageSource & { width: number; height: number };

// Finished looks, dropped together with the photo they were made from.
const looks = new WeakMap<object, Map<string, HTMLCanvasElement>>();

/** The photo with its look, or the photo itself when it has none. */
export function lookImage(img: CanvasImageSource, s: LookSettings): CanvasImageSource {
  const key = lookKey(s);
  if (!s.look || !key) return img;
  const made = looks.get(img) ?? new Map<string, HTMLCanvasElement>();
  const hit = made.get(key);
  if (hit) return hit;
  const src = img as Drawable;
  const { w, h } = lookSize(s.look, src.width, src.height);
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  const ctx = c.getContext('2d', { willReadFrequently: true })!;
  ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(img, 0, 0, w, h);
  const data = ctx.getImageData(0, 0, w, h);
  applyLook(data.data, w, h, s);
  ctx.putImageData(data, 0, 0);
  if (made.size >= 3) made.delete(made.keys().next().value!);
  made.set(key, c);
  looks.set(img, made);
  return c;
}

/** Bold words centred on 0,0, made smaller until they fit `maxW`. */
function words(ctx: CanvasRenderingContext2D, text: string, font: FontId, sizePx: number, maxW: number, color: string): void {
  const em = styledCharEm(font, true, []);
  const wide = [...text].reduce((sum, ch, i) => sum + em(ch.codePointAt(0)!, i), 0);
  const px = Math.min(sizePx, maxW / wide);
  ctx.font = `${FONTS[font].bold} ${px}px "${FONTS[font].family}", ${FONT_STACK}`;
  if ('fontKerning' in ctx) ctx.fontKerning = 'none';
  ctx.textAlign = 'left';
  ctx.textBaseline = 'alphabetic';
  ctx.fillStyle = color;
  ctx.fillText(text, (-wide * px) / 2, (CAP_EM[font] * px) / 2);
}

function drawTape(ctx: CanvasRenderingContext2D, w: number, h: number, base: string, stripe: string): void {
  const nick = h * 0.08; // torn ends
  ctx.beginPath();
  ctx.moveTo(-w / 2, -h / 2);
  ctx.lineTo(w / 2, -h / 2);
  for (let i = 0; i < 6; i++) ctx.lineTo(w / 2 - (i % 2 ? 0 : nick), -h / 2 + ((i + 0.5) * h) / 6);
  ctx.lineTo(w / 2, h / 2);
  ctx.lineTo(-w / 2, h / 2);
  for (let i = 5; i >= 0; i--) ctx.lineTo(-w / 2 + (i % 2 ? 0 : nick), -h / 2 + ((i + 0.5) * h) / 6);
  ctx.closePath();
  ctx.clip();
  ctx.globalAlpha = 0.93;
  ctx.fillStyle = base;
  ctx.fillRect(-w / 2, -h / 2, w, h);
  ctx.fillStyle = stripe;
  const step = w / Math.max(4, Math.floor((w / h) * 2.4 + 0.5));
  const lean = h * 0.35;
  for (let x = -w / 2; x < w / 2 + lean; x += step) {
    ctx.beginPath();
    ctx.moveTo(x, -h / 2);
    ctx.lineTo(x + 0.45 * step, -h / 2);
    ctx.lineTo(x + 0.45 * step - lean, h / 2);
    ctx.lineTo(x - lean, h / 2);
    ctx.fill();
  }
}

/** One sticker on a page of W x H mm. */
export function drawSticker(ctx: CanvasRenderingContext2D, s: Sticker, W: number, H: number, k: number): void {
  const w = s.w * W * k;
  const h = s.h * H * k;
  const lw = Math.max(1, W * k * 0.006);
  const r = Math.min(w, h) / 2;
  ctx.save();
  ctx.translate((s.x + s.w / 2) * W * k, (s.y + s.h / 2) * H * k);
  ctx.rotate((s.rotation * Math.PI) / 180);
  ctx.lineWidth = lw;
  ctx.lineJoin = 'round';
  ctx.lineCap = 'round';
  ctx.strokeStyle = STICKER_INK;
  const paint = (usual: string) => {
    ctx.fillStyle = s.color ?? usual;
    ctx.fill();
  };
  const tape = TAPES[s.kind];
  const word = stickerWords(s.kind);
  ctx.beginPath();
  if (tape) drawTape(ctx, w, h, s.color ?? tape[0], s.color ? 'rgba(255,255,255,0.4)' : tape[1]);
  else if (word) {
    const letter = word.text.length === 1;
    const bw = letter ? Math.min(w, h * 0.86) : w;
    const bh = letter ? h : Math.min(h, w * 0.5);
    ctx.rect(-bw / 2, -bh / 2, bw, bh);
    paint(word.color);
    ctx.strokeRect(-bw / 2 + lw / 2, -bh / 2 + lw / 2, bw - lw, bh - lw);
    words(ctx, word.text, word.font, bh * 0.8, bw * 0.8, onStickerColor(s.color ?? word.color));
  } else if (s.kind === 'star') {
    for (let i = 0; i < 10; i++) {
      const a = -Math.PI / 2 + (i * Math.PI) / 5;
      const q = r * (i % 2 ? 0.46 : 0.97);
      ctx.lineTo(Math.cos(a) * q, Math.sin(a) * q);
    }
    ctx.closePath();
    paint('#f7e65a');
    ctx.stroke();
  } else if (s.kind === 'smile') {
    ctx.arc(0, 0, r * 0.94, 0, Math.PI * 2);
    paint('#ff96bb');
    ctx.stroke();
    ctx.lineWidth = lw * 1.5;
    ctx.beginPath();
    for (const side of [-1, 1]) {
      ctx.moveTo(side * r * 0.3, -r * 0.3);
      ctx.lineTo(side * r * 0.3, -r * 0.06);
    }
    ctx.moveTo(-r * 0.45, r * 0.2);
    ctx.quadraticCurveTo(0, r * 0.75, r * 0.45, r * 0.2);
    ctx.stroke();
  } else if (s.kind === 'heart') {
    ctx.moveTo(0, r * 0.85);
    ctx.bezierCurveTo(-r * 1.5, -r * 0.2, -r * 0.75, -r * 1.25, 0, -r * 0.4);
    ctx.bezierCurveTo(r * 0.75, -r * 1.25, r * 1.5, -r * 0.2, 0, r * 0.85);
    paint('#e0246f');
    ctx.stroke();
  } else if (s.kind === 'postmark') {
    const color = s.color ?? '#b3134f';
    ctx.strokeStyle = color;
    ctx.lineCap = 'butt';
    for (let i = 0; i < 36; i++) {
      const a = (i * Math.PI) / 18;
      ctx.moveTo(Math.cos(a) * r * 0.92, Math.sin(a) * r * 0.92);
      ctx.arc(0, 0, r * 0.92, a, a + Math.PI / 36);
    }
    ctx.moveTo(r * 0.72, 0);
    ctx.arc(0, 0, r * 0.72, 0, Math.PI * 2);
    ctx.stroke();
    words(ctx, 'BY HAND', 'condensed', r * 0.44, r * 1.2, color);
  } else if (s.kind === 'circle') {
    ctx.ellipse(0, 0, w / 2, h / 2, 0, 0, Math.PI * 2);
    paint('#ff96bb');
  } else if (s.kind === 'square') {
    ctx.rect(-w / 2, -h / 2, w, h);
    paint('#f7e65a');
  } else if (s.kind === 'triangle') {
    ctx.moveTo(0, -h / 2);
    ctx.lineTo(w / 2, h / 2);
    ctx.lineTo(-w / 2, h / 2);
    ctx.closePath();
    paint('#0b4a3e');
  } else if (s.kind === 'frame') {
    ctx.lineWidth = lw * 2.4;
    ctx.strokeStyle = s.color ?? STICKER_INK;
    ctx.strokeRect(-w / 2 + lw * 1.2, -h / 2 + lw * 1.2, w - lw * 2.4, h - lw * 2.4);
  } else if (s.kind === 'line' || s.kind === 'arrow') {
    ctx.lineWidth = lw * 2.6;
    ctx.strokeStyle = s.color ?? STICKER_INK;
    const e = w / 2 - lw * 2;
    ctx.moveTo(-e, 0);
    ctx.lineTo(e, 0);
    if (s.kind === 'arrow') {
      const a = Math.min(h * 0.45, w * 0.24);
      ctx.moveTo(e - a, -a);
      ctx.lineTo(e, 0);
      ctx.lineTo(e - a, a);
    }
    ctx.stroke();
  }
  ctx.restore();
}

/** One line of the drawing: smooth curves through the middles of its points. */
export function drawStroke(ctx: CanvasRenderingContext2D, s: Stroke, W: number, H: number, k: number): void {
  const p = s.points.map((v, i) => v * (i % 2 ? H : W) * k);
  if (p.length < 2) return;
  const tool = TOOLS[s.tool] ?? TOOLS.pen;
  const width = Math.max(0.6, s.width * W * k * tool.width);
  ctx.save();
  ctx.globalAlpha = tool.alpha;
  if (s.tool === 'marker') ctx.globalCompositeOperation = 'multiply';
  ctx.beginPath();
  if (p.length < 4) {
    ctx.arc(p[0]!, p[1]!, width / 2, 0, Math.PI * 2);
    ctx.fillStyle = s.color;
    ctx.fill();
    ctx.restore();
    return;
  }
  ctx.strokeStyle = s.color;
  ctx.lineWidth = width;
  ctx.lineJoin = 'round';
  ctx.lineCap = s.tool === 'marker' ? 'butt' : 'round';
  ctx.moveTo(p[0]!, p[1]!);
  let i = 2;
  for (; i < p.length - 2; i += 2) ctx.quadraticCurveTo(p[i]!, p[i + 1]!, (p[i]! + p[i + 2]!) / 2, (p[i + 1]! + p[i + 3]!) / 2);
  ctx.lineTo(p[i]!, p[i + 1]!);
  ctx.stroke();
  ctx.restore();
}
