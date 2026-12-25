// The accordion preview: one long strip of real panels, hinged side by side.
// It opens and folds like the paper does, and can be turned by dragging.
import { h, reducedMotion } from './dom.ts';
import { spring, springTo } from './spring.ts';
import { zinePageSize, type Zine } from '../core/model.ts';
import { renderPageToCanvas } from '../render/render.ts';
import { peekPreview } from '../images/images.ts';

const RAD = Math.PI / 180;

/** How far each panel leans, from folded shut to nearly flat. */
const STAGES = [
  { angle: 88, yaw: -24, label: 'Folded up, front cover on top' },
  { angle: 58, yaw: -16, label: 'Opening out' },
  { angle: 34, yaw: -8, label: 'Standing in a zigzag' },
  { angle: 7, yaw: 0, label: 'Stretched out' },
] as const;

export interface Strip {
  el: HTMLElement;
  stages: number;
  label: (stage: number) => string;
  show: (stage: number, animate: boolean) => void;
  turnBy: (dx: number) => void;
  layout: (width: number, height: number) => void;
  destroy: () => void;
}

export function createStrip(zine: Zine): Strip {
  const size = zinePageSize(zine);
  const ratio = size.widthMm / size.heightMm;
  const panels = zine.pages.map(() => {
    const front = h('canvas', { 'aria-hidden': 'true' });
    const el = h('div', { class: 'st-panel' }, front, h('div', { class: 'st-back' }), h('div', { class: 'st-shade' }));
    return { el, front };
  });
  const el = h('div', { class: 'strip3d' }, panels.map((p) => p.el));
  const angle = spring(STAGES[0].angle, 1);
  const yaw = spring(STAGES[0].yaw, 1);
  let to = { angle: STAGES[0].angle as number, yaw: STAGES[0].yaw as number };
  let box = { w: 0, h: 0 };
  let drawn = 0;
  let raf = 0;
  let last = 0;

  function place(): void {
    const a = angle.x;
    const n = panels.length;
    // Near shut the zigzag leans over until every panel lies on the one before.
    const shut = Math.min(1, Math.max(0, (a - 55) / 33));
    const span = Math.max(1.4, n * Math.cos(a * RAD));
    const high = Math.min(box.h * 0.72, (box.w * 0.88) / (ratio * span));
    const wide = high * ratio;
    let x = 0;
    let z = 0;
    let [left, right, near, far] = [0, 0, 0, 0];
    const at = panels.map((_, i) => {
      const lean = ((i % 2 ? -a : a) - shut * a) * RAD;
      const dx = Math.cos(lean) * wide;
      const dz = Math.sin(lean) * wide;
      const here = { x: x + dx / 2, z: z + dz / 2 - i * shut * 0.8, lean };
      x += dx;
      z += dz;
      left = Math.min(left, x);
      right = Math.max(right, x);
      near = Math.max(near, z);
      far = Math.min(far, z);
      return here;
    });
    el.style.transform = `rotateX(-12deg) rotateY(${yaw.x.toFixed(2)}deg)`;
    panels.forEach(({ el: panel }, i) => {
      const p = at[i]!;
      panel.style.width = `${wide}px`;
      panel.style.height = `${high}px`;
      panel.style.transform = `translate3d(${p.x - (left + right) / 2 - wide / 2}px, ${-high / 2}px, ${p.z - (near + far) / 2}px) rotateY(${-p.lean / RAD}deg)`;
      (panel.lastElementChild as HTMLElement).style.opacity = String(0.3 * Math.abs(Math.sin(p.lean)) * (i % 2 ? 1 : 0.4));
    });
  }

  function step(now: number): void {
    raf = 0;
    const dt = last ? Math.min(0.05, (now - last) / 1000) : 1 / 60;
    last = now;
    const jump = reducedMotion();
    const a = springTo(angle, to.angle, 6, dt, 0.85, jump);
    const b = springTo(yaw, to.yaw, 8, dt, 1, jump);
    place();
    if (a || b) wake();
    else last = 0;
  }
  function wake(): void {
    if (!raf) raf = requestAnimationFrame(step);
  }

  return {
    el,
    stages: STAGES.length,
    label: (stage) => STAGES[stage]!.label,
    show(stage, animate) {
      to = { angle: STAGES[stage]!.angle, yaw: STAGES[stage]!.yaw };
      if (!animate) {
        angle.x = to.angle;
        yaw.x = to.yaw;
        angle.v = yaw.v = 0;
        place();
      } else wake();
    },
    turnBy(dx) {
      to.yaw = Math.min(65, Math.max(-65, to.yaw + dx * 0.25));
      wake();
    },
    layout(width, height) {
      box = { w: width, h: height };
      // Drawn once at the largest size a panel can have.
      const px = Math.round(Math.min(height * 0.72 * ratio, 420) * Math.min(window.devicePixelRatio || 1, 2));
      if (px > drawn) {
        drawn = px;
        panels.forEach((p, i) => renderPageToCanvas(zine, i + 1, px, { target: 'thumb', getImage: peekPreview }, p.front));
      }
      place();
    },
    destroy: () => cancelAnimationFrame(raf),
  };
}
