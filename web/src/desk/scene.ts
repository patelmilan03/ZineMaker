// The front page's 3D desk: loads the scene, gives it real zine pages drawn by
// the app's own page engine, and moves it with the scroll. Loaded on demand,
// because it brings three.js with it.
import { BEATS, Desk, type DeskArt } from './desk.js';
import { artCanvas, artImage, heroZine, readyArt, STARTERS, startWith } from '../art/zines.ts';
import { createZine, zinePageSize, type Zine } from '../core/model.ts';
import { impose, type Side } from '../core/imposition.ts';
import { drawPage } from '../render/render.ts';
import { ensureFonts } from '../render/fonts.ts';

const mini = (name: string): Zine => createZine({ format: 'mini', pageCount: 8, paper: 'a4', name });
const printed = { target: 'print', getImage: artImage } as const;

const art: DeskArt = {
  version: 1,
  drawPage(ctx, zine, index, x, y, w, h) {
    const size = zinePageSize(zine);
    ctx.save();
    ctx.beginPath();
    ctx.rect(x, y, w, h);
    ctx.clip();
    ctx.translate(x, y);
    ctx.scale(1, h / (size.heightMm * (w / size.widthMm)));
    drawPage(ctx, zine, index + 1, { ...printed, k: w / size.widthMm });
    ctx.restore();
  },
  drawSide(ctx, zine, side, w, h) {
    const sheet = impose(zine.format, zine.pageCount, zine.paper);
    const k = w / sheet.sheetWidthMm;
    ctx.fillStyle = '#fff';
    ctx.fillRect(0, 0, w, h);
    for (const cell of (side as Side).cells) {
      ctx.save();
      ctx.translate((cell.xMm + cell.widthMm / 2) * k, (cell.yMm + cell.heightMm / 2) * k);
      ctx.rotate((cell.rotation * Math.PI) / 180);
      ctx.translate((-cell.widthMm / 2) * k, (-cell.heightMm / 2) * k);
      drawPage(ctx, zine, cell.page, { ...printed, k });
      ctx.restore();
    }
  },
  sides: (zine) => impose(zine.format, zine.pageCount, zine.paper).sides,
  samples: () => STARTERS.map((s) => startWith(mini(s.title), s)),
  ready: (zine) => readyArt(zine.pages),
  generate: artCanvas,
};

export interface SceneOptions {
  box: HTMLElement; // holds the canvas
  track: HTMLElement; // the tall section that is scrolled through
  scroller: HTMLElement;
  caps: HTMLElement;
  end: HTMLElement;
  mat: { day: string; night: string; ink: string };
  night: boolean;
  still: boolean; // reduced motion: two calm pictures instead of a film
  onReady: () => void;
  onFail: () => void;
}

export interface Scene {
  night(on: boolean): void;
  destroy(): void;
}

export async function openScene(o: SceneOptions): Promise<Scene> {
  await ensureFonts();
  let raf = 0;
  let last = 0;
  const step = (now: number): void => {
    raf = 0;
    const dt = last ? Math.min(0.1, (now - last) / 1000) : 1 / 60;
    const high = o.box.clientHeight;
    const length = o.track.offsetHeight - high;
    const at = o.scroller.scrollTop;
    // Past the desk: nothing to draw until the visitor scrolls back.
    const more = at <= length + high && desk.frame(dt, (at / length) * BEATS, o.still, now);
    last = more ? now : 0;
    if (more) wake();
  };
  const wake = (): void => {
    if (!raf) raf = requestAnimationFrame(step);
  };
  const desk = new Desk(o.box, {
    A: art,
    zine: heroZine(),
    mat: o.mat,
    night: o.night,
    caps: o.caps,
    end: o.end,
    wake,
    pause: () => new Promise((r) => setTimeout(r, 0)),
    onReady: () => {
      o.onReady();
      wake();
    },
    onFail: o.onFail,
  });
  o.scroller.addEventListener('scroll', wake, { passive: true });
  window.addEventListener('resize', wake);
  return {
    night(on) {
      if (desk.ready) desk.night(on);
      wake();
    },
    destroy() {
      cancelAnimationFrame(raf);
      raf = -1; // no more frames
      o.scroller.removeEventListener('scroll', wake);
      window.removeEventListener('resize', wake);
      desk.kill();
    },
  };
}
