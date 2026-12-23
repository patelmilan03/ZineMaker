// A zine drawn as a physical object: cover, spine, page block, shadow.
// Used by the home carousel. Ported from the demo's ui/zine3d.js.
import { h, icon } from './dom.ts';
import { renderPageToCanvas } from '../render/render.ts';
import { peekPreview, averageColor } from '../images/images.ts';
import { pageImageIds, type Zine } from '../core/model.ts';

export function spineColor(zine: Zine): string {
  if (zine.format === 'mini') return 'var(--zine-spine)';
  const id = pageImageIds(zine.pages[0])[0];
  const c = id ? averageColor(id) : null;
  if (!c) return 'var(--zine-spine-mute)';
  // Deepen it a little so it reads as a cloth spine.
  const k = 0.72;
  return `rgb(${Math.round(c.r * k)}, ${Math.round(c.g * k)}, ${Math.round(c.b * k)})`;
}

export interface ZineObject {
  el: HTMLDivElement;
  canvas: HTMLCanvasElement;
  edit: HTMLButtonElement | null;
}

export function buildZineObject(zine: Zine, { onEdit }: { onEdit?: (z: Zine) => void } = {}): ZineObject {
  const canvas = h('canvas', { class: 'z-canvas', 'aria-hidden': 'true' });
  const edit = onEdit
    ? h('button', { class: 'z-edit', type: 'button', 'aria-label': `Edit ${zine.name}`, title: 'Edit', tabindex: '-1' }, icon('sliders', 20))
    : null;
  if (edit && onEdit) {
    edit.addEventListener('click', (e) => {
      e.stopPropagation();
      onEdit(zine);
    });
  }
  const el = h(
    'div',
    { class: `zine3d ${zine.format}` },
    h('div', { class: 'z-shadow' }),
    h('div', { class: 'z-edge-r' }),
    h('div', { class: 'z-edge-b' }),
    h('div', { class: 'z-cover' }, canvas, h('div', { class: 'z-sheen' })),
    h('div', { class: 'z-spine' }),
    h('div', { class: 'z-dim' }),
    edit,
  );
  return { el, canvas, edit };
}

/** Paint the cover canvas at a CSS width. */
export function paintCover(zine: Zine, canvas: HTMLCanvasElement, cssWidth: number): void {
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  renderPageToCanvas(zine, 1, cssWidth * dpr, { target: 'thumb', getImage: peekPreview }, canvas);
}
