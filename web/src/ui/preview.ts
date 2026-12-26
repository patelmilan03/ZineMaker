// 3D Preview: the folded zine as a book whose pages follow the pointer
// (pageflip.ts), or, for an accordion, as the strip it really is (strip3d.ts).
// Without WebGL the book is the demo's (ui/preview.js, CSS 3D, D4a): it turns, but can't be dragged.
import { h, icon, fab, reducedMotion, closestOf } from './dom.ts';
import { leaves } from '../core/imposition.ts';
import { zinePageSize, pageImageIds } from '../core/model.ts';
import { renderPageToCanvas } from '../render/render.ts';
import { peekPreview, preloadPreviews } from '../images/images.ts';
import { createStrip } from './strip3d.ts';
import { createPageFlip } from './pageflip.ts';
import type { App, Params, ScreenApi } from '../app/app.ts';

const TURN_MS = 760;

interface LeafView {
  el: HTMLDivElement;
  front: HTMLDivElement;
  back: HTMLDivElement;
  leaf: { front: number; back: number };
  t?: ReturnType<typeof setTimeout>;
}

export async function mount(host: HTMLElement, params: Params, app: App): Promise<ScreenApi> {
  const zine = app.zine(params.id);
  if (!zine) {
    void app.go('home', {}, { replace: true });
    return { destroy() {} };
  }
  const strip = zine.format === 'accordion' ? createStrip(zine) : null;
  const L = strip ? [] : leaves(zine.pageCount);
  const N = strip ? strip.stages - 1 : L.length; // how many steps from closed to the end
  // Start where the editor was, if it was on an inner spread.
  let turned = 0;
  if (strip) turned = params.page && params.page > 1 ? N : 0;
  else if (params.page === zine.pageCount) turned = N;
  else if (params.page && params.page > 1) turned = Math.min(N, Math.floor(params.page / 2));

  const back = fab('back', params.from === 'editor' ? 'Back to editor' : 'Back to library', goBack, 'icon-btn');
  const label = h('p', { class: 'bar-sub', 'aria-live': 'polite' });
  const header = h(
    'header',
    { class: 'bar' },
    back,
    h('div', { class: 'bar-titles' }, h('h1', { class: 'bar-title', text: zine.name }), label),
    h('div', { class: 'bar-actions' }, fab('edit', 'Edit zine', () => app.go('editor', { id: zine.id, page: pageForTurn() }), 'icon-btn')),
  );

  const book = h('div', { class: `book ${zine.format}` });
  const tilt = h('div', { class: 'book-tilt' }, book, h('div', { class: 'book-shadow' }));
  const stage = h(
    'div',
    {
      class: 'book-stage',
      tabindex: '0',
      role: 'group',
      'aria-roledescription': 'book',
      'aria-label': strip ? `${zine.name}. Use left and right arrow keys to fold it and open it out.` : `${zine.name}. Use left and right arrow keys to turn pages.`,
      'data-tour': 'book',
    },
    strip ? strip.el : tilt,
  );

  const flip = strip
    ? null
    : createPageFlip(zine, stage, turned, (n) => {
        turned = n;
        syncLabel();
      });
  if (flip) {
    tilt.remove();
    stage.classList.add('flips');
  }

  const prevBtn = fab('back', strip ? 'Fold it up' : 'Previous page', () => turn(-1));
  const nextBtn = fab('next', strip ? 'Open it out' : 'Next page', () => turn(1));
  const dots = h('div', { class: 'turn-dots', 'aria-hidden': 'true' });
  for (let i = 0; i <= N; i++) dots.appendChild(h('span'));
  const nav = h('div', { class: 'preview-nav', 'data-tour': 'book' }, prevBtn, dots, nextBtn);

  const foldBtn = h('button', { class: 'pill', type: 'button', 'data-tour': 'fold', onClick: () => app.openFoldHelp(zine.format, zine) }, icon('fold', 18), h('span', { text: 'How to fold' }));
  const exportBtn = h(
    'button',
    { class: 'btn primary sm', type: 'button', 'data-tour': 'to-export', onClick: () => app.go('export', { id: zine.id, from: 'preview' }) },
    icon('download', 18),
    h('span', { text: 'Export PDF' }),
  );
  const corners = h('div', { class: 'preview-corners' }, foldBtn, exportBtn);
  const screen = h('main', { class: 'screen preview' }, flip?.canvas ?? null, header, stage, nav, corners);
  host.appendChild(screen);

  function goBack(): void {
    if (params.from === 'editor') void app.go('editor', { id: zine!.id, page: params.page || 1 });
    else void app.go('home', { focusId: zine!.id });
  }

  function pageForTurn(): number {
    if (strip || turned === 0) return 1;
    if (turned >= N) return zine!.pageCount;
    return turned * 2;
  }

  // ------------------------------------------------------------ build leaves
  await preloadPreviews(zine.pages.flatMap(pageImageIds));
  const leafEls: LeafView[] = (flip ? [] : L).map((leaf, i) => {
    const front = h('div', { class: 'face front' }, h('canvas', { 'aria-hidden': 'true' }), h('div', { class: 'shade' }));
    const backFace = h('div', { class: 'face back' }, h('canvas', { 'aria-hidden': 'true' }), h('div', { class: 'shade' }));
    const el = h('div', { class: 'leaf' }, front, backFace);
    el.dataset.i = String(i);
    book.appendChild(el);
    return { el, front, back: backFace, leaf };
  });

  let pw = 0;
  let ph = 0;
  let closedScale = 1;
  function layout(): void {
    if (flip) {
      flip.layout();
      syncLabel();
      return;
    }
    const r = stage.getBoundingClientRect();
    if (strip) {
      strip.layout(r.width, r.height);
      apply(false);
      return;
    }
    const { widthMm: W, heightMm: H } = zinePageSize(zine!);
    const aspect = W / H;
    const maxW = (r.width * 0.9) / 2;
    const maxH = r.height * 0.78;
    const w = Math.max(1, Math.floor(Math.min(maxW, maxH * aspect, 420)));
    const hgt = Math.max(1, Math.floor(w / aspect));
    // A closed zine is half as wide, so let it grow to use the space.
    closedScale = Math.max(1, Math.min(1.6, (r.width * 0.78) / w, (r.height * 0.8) / hgt));
    if (w === pw && hgt === ph) {
      apply(false);
      return;
    }
    pw = w;
    ph = hgt;
    book.style.width = `${pw * 2}px`;
    book.style.height = `${ph}px`;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    leafEls.forEach(({ el, front, back: b, leaf }) => {
      el.style.width = `${pw}px`;
      el.style.height = `${ph}px`;
      renderPageToCanvas(zine!, leaf.front, pw * dpr, { target: 'thumb', getImage: peekPreview }, front.querySelector('canvas'));
      renderPageToCanvas(zine!, leaf.back, pw * dpr, { target: 'thumb', getImage: peekPreview }, b.querySelector('canvas'));
    });
    apply(false);
  }

  // ------------------------------------------------------------ turning
  function apply(animate: boolean): void {
    if (strip) strip.show(turned, animate);
    else applyBook(animate);
    syncLabel();
  }

  function syncLabel(): void {
    const total = zine!.pageCount;
    label.textContent = strip
      ? `${strip.label(turned)} · ${total} panels`
      : turned === 0
        ? `Front cover · ${total} pages`
        : turned === N
          ? 'Back cover'
          : `Pages ${turned * 2}–${turned * 2 + 1} of ${total}`;
    [...dots.children].forEach((d, i) => d.classList.toggle('on', i === turned));
    prevBtn.disabled = turned === 0;
    nextBtn.disabled = turned === N;
  }

  function applyBook(animate: boolean): void {
    const motion = animate && !reducedMotion();
    leafEls.forEach(({ el }, i) => {
      const isTurned = i < turned;
      const z = isTurned ? (i + 1) * 0.6 : (N - i) * 0.6;
      el.style.transition = motion ? '' : 'none';
      el.style.transform = `translateZ(${z}px) rotateY(${isTurned ? -180 : 0}deg)`;
      el.classList.toggle('turned', isTurned);
    });
    // Closed books sit centred on their visible half.
    const shift = turned === 0 ? -pw / 2 : turned === N ? pw / 2 : 0;
    book.style.transition = motion ? '' : 'none';
    const s = turned === 0 || turned === N ? closedScale : 1;
    book.style.transform = `scale(${s.toFixed(3)}) translateX(${shift}px)`;
    tilt.classList.toggle('open', turned > 0 && turned < N);
    if (!motion) {
      void book.offsetWidth;
      leafEls.forEach(({ el }) => (el.style.transition = ''));
      book.style.transition = '';
    }
  }

  function jump(to: number): void {
    if (flip) return flip.jump(to);
    turned = to;
    apply(true);
  }

  let busyUntil = 0;
  function turn(dir: number): void {
    if (flip) return flip.turn(dir);
    const next = Math.max(0, Math.min(N, turned + dir));
    if (next === turned) return;
    const now = performance.now();
    if (now < busyUntil - TURN_MS * 0.55) return; // let a turn get going before the next
    busyUntil = now + TURN_MS;
    const idx = dir > 0 ? turned : turned - 1;
    const leaf = leafEls[idx];
    if (leaf && !reducedMotion()) {
      leaf.el.classList.remove('turning-fwd', 'turning-back');
      void leaf.el.offsetWidth;
      leaf.el.classList.add(dir > 0 ? 'turning-fwd' : 'turning-back');
      leaf.el.style.zIndex = '50';
      clearTimeout(leaf.t);
      leaf.t = setTimeout(() => {
        leaf.el.classList.remove('turning-fwd', 'turning-back');
        leaf.el.style.zIndex = '';
      }, TURN_MS + 40);
    }
    turned = next;
    apply(true);
  }

  // ------------------------------------------------------------ input
  let start: { x: number; y: number; t: number } | null = null;
  stage.addEventListener('pointerdown', (e) => {
    if (flip) return; // it listens for itself
    start = { x: e.clientX, y: e.clientY, t: performance.now() };
  });
  let dragX: number | null = null; // an accordion turns with the pointer
  if (strip)
    stage.addEventListener('pointermove', (e) => {
      if (!start || Math.abs(e.clientX - start.x) < 8) return;
      strip.turnBy(dragX === null ? 0 : e.clientX - dragX);
      dragX = e.clientX;
    });
  stage.addEventListener('pointerup', (e) => {
    if (!start) return;
    const dx = e.clientX - start.x;
    const dy = e.clientY - start.y;
    const s = start;
    start = null;
    dragX = null;
    if (!strip && Math.abs(dx) > 36 && Math.abs(dx) > Math.abs(dy)) {
      turn(dx < 0 ? 1 : -1);
      return;
    }
    if (Math.hypot(dx, dy) < 8 && performance.now() - s.t < 600) {
      const r = stage.getBoundingClientRect();
      turn(e.clientX > r.left + r.width / 2 ? 1 : -1);
    }
  });
  stage.addEventListener('pointercancel', () => (start = dragX = null));
  const onKey = (e: KeyboardEvent) => {
    if (e.defaultPrevented || document.querySelector('.backdrop')) return;
    if (closestOf(e.target, 'input, textarea')) return;
    if (e.key === 'ArrowRight' || e.key === 'PageDown') {
      e.preventDefault();
      turn(1);
    } else if (e.key === 'ArrowLeft' || e.key === 'PageUp') {
      e.preventDefault();
      turn(-1);
    } else if (e.key === 'Home') {
      e.preventDefault();
      jump(0);
    } else if (e.key === 'End') {
      e.preventDefault();
      jump(N);
    }
  };
  document.addEventListener('keydown', onKey);

  const ro = new ResizeObserver(() => layout());
  ro.observe(stage);
  layout();

  return {
    destroy() {
      ro.disconnect();
      strip?.destroy();
      flip?.destroy();
      document.removeEventListener('keydown', onKey);
    },
  };
}
