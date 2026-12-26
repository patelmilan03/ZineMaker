// Your zines: one set of covers on the mat, laid out as a carousel or a grid.
// The covers move between the two layouts on springs, so nothing jumps.
import { h, icon, fab, reducedMotion, closestOf } from './dom.ts';
import { brandLink } from './brand.ts';
import { spring, springTo, type Spring } from './spring.ts';
import { formatLabel, zinePageSize, pageImageIds, type Zine } from '../core/model.ts';
import { sheetCount } from '../core/imposition.ts';
import { renderPageToCanvas } from '../render/render.ts';
import { peekPreview, preloadPreviews, onPreviewLoaded } from '../images/images.ts';
import { tourFocusId, tourHiddenId } from './tour.ts';
import type { App, Params, ScreenApi } from '../app/app.ts';

type Layout = 'row' | 'grid';

/** One cover on the shelf. The last one is the blank "new zine" sheet. */
interface Card {
  zine: Zine | null;
  id: string;
  el: HTMLElement;
  book: HTMLButtonElement;
  canvas: HTMLCanvasElement | null;
  caption: HTMLElement;
  ratio: number;
  paintedAt: number; // CSS width the cover was painted for; 0 = repaint
  wait: number;
  mix: Spring; // 0 grid, 1 carousel
  gx: Spring;
  gy: Spring;
  index: Spring;
  drop: Spring; // 0 above the mat, 1 landed
  hoverX: Spring;
  hoverY: Spring;
  open: Spring; // the cover lifts under the mouse
}

const LAYOUT_KEY = 'zm-shelf';
const NEW_ID = 'new';
const A_RATIO = 1.414;

const clamp = (v: number, lo: number, hi: number): number => Math.min(hi, Math.max(lo, v));
const lerp = (a: number, b: number, t: number): number => a + (b - a) * t;

const savedLayout = (): Layout => {
  try {
    return localStorage.getItem(LAYOUT_KEY) === 'grid' ? 'grid' : 'row';
  } catch {
    return 'row';
  }
};

/** "Mini-zine · A4" is in formatLabel; this is the size of the finished page. */
function sizeText(z: Zine): string {
  const { widthMm, heightMm } = zinePageSize(z);
  return `${Math.round(widthMm)} × ${Math.round(heightMm)} mm`;
}

function sheetsText(z: Zine): string {
  const n = sheetCount(z.format, z.pageCount);
  return `${n} ${n === 1 ? 'sheet' : 'sheets'}`;
}

export async function mount(host: HTMLElement, params: Params, app: App): Promise<ScreenApi> {
  let cards: Card[] = [];
  let layout = savedLayout();
  let center = -1;
  let target = 0; // the cover the carousel is heading for
  const still = reducedMotion();

  // ------------------------------------------------------------ head
  const topbar = h('header', { class: 'topbar' }, brandLink(app), h('div', { class: 'top-actions' }, fab('menu', 'Menu', () => app.openMenu(), 'icon-btn')));
  const searchInput = h('input', { class: 'field', type: 'search', placeholder: 'Find a zine', 'aria-label': 'Find a zine', autocomplete: 'off', id: 'home-search' });
  const layBtn = (id: Layout, name: string, ic: string): HTMLButtonElement =>
    h('button', { type: 'button', 'aria-pressed': 'false', 'data-lay': id, 'aria-label': name, onClick: () => setLayout(id) }, icon(ic, 20), h('span', { class: 'lay-name', text: name }));
  const lays = h('div', { class: 'lays', role: 'group', 'aria-label': 'Layout' }, layBtn('row', 'Carousel', 'carousel'), layBtn('grid', 'Grid', 'covers'));
  const newBtn = h('button', { class: 'btn primary', type: 'button', 'data-tour': 'new', onClick: () => app.openNew() }, icon('plus', 20), 'New zine');
  const head = h('div', { class: 'shelf-head' }, h('h1', { class: 'screen-title', text: 'Your zines' }), searchInput, lays, newBtn);

  // ------------------------------------------------------------ shelf
  const shelf = h('div', {
    class: 'shelf',
    tabindex: '0',
    role: 'group',
    'aria-label': 'Zine covers. Use left and right arrow keys to browse, Enter to open.',
    'data-tour': 'library',
  });
  const nothing = h('p', { class: 'shelf-none', hidden: true });

  // ------------------------------------------------------------ the zine in the middle
  const titleEl = h('h2', { id: 'home-title' });
  const metaEl = h('p', { class: 'home-meta' });
  const act = (label: string, fn: (z: Zine) => void, attrs: Record<string, unknown> = {}): HTMLButtonElement =>
    h('button', { class: 'pill', type: 'button', ...attrs, onClick: () => current() && fn(current()!) }, label);
  const zineActions = h(
    'div',
    { class: 'home-actions' },
    act('Flip through', (z) => void app.go('preview', { id: z.id, from: 'home' })),
    act('Edit', (z) => void app.go('editor', { id: z.id })),
    act('Export', (z) => void app.go('export', { id: z.id })),
    act('How to fold', (z) => void app.openFoldHelp(z.format, z), { class: 'pill wide-only' }),
    h('button', { class: 'pill square', type: 'button', 'aria-label': 'More', title: 'More', onClick: () => current() && app.openMore(current()!) }, icon('more', 22)),
  );
  const newActions = h('div', { class: 'home-actions', hidden: true }, h('button', { class: 'pill', type: 'button', onClick: () => app.openNew() }, 'Choose a format'));
  const now = h('section', { class: 'now', 'aria-live': 'polite' }, titleEl, metaEl, zineActions, newActions);

  // ------------------------------------------------------------ ruler
  const prevBtn = fab('back', 'Previous zine', () => goTo(target - 1), 'icon-btn');
  const nextBtn = fab('next', 'Next zine', () => goTo(target + 1), 'icon-btn');
  const ticks = h('div', { class: 'ticks' });
  const mark = h('div', { class: 'tick-mark', 'aria-hidden': 'true' }, h('b'));
  const ruler = h('nav', { class: 'shelf-ruler', 'aria-label': 'Move through your zines' }, prevBtn, h('div', { class: 'tick-wrap' }, ticks, mark), nextBtn);
  const privacy = h('p', { class: 'privacy shelf-privacy' }, icon('shield', 18), h('span', { text: 'Your zines and photos stay on this device. Nothing is uploaded.' }));

  const wrap = h('div', { class: 'wrap shelf-wrap' }, head, shelf, nothing, now, ruler, privacy);
  const scroll = h('div', { class: 'scroll-area' }, wrap);
  const screen = h('main', { class: 'screen home' }, topbar, scroll);
  host.appendChild(screen);

  const current = (): Zine | null => cards[center]?.zine ?? null;

  // ------------------------------------------------------------ build
  function filtered(): Zine[] {
    const q = (app.state.search || '').trim().toLowerCase();
    const all = app.state.zines.filter((z) => z.id !== tourHiddenId()).sort((a, b) => a.createdAt - b.createdAt);
    return q ? all.filter((z) => z.name.toLowerCase().includes(q)) : all;
  }

  function makeCard(zine: Zine | null, i: number): Card {
    const page = zine ? zinePageSize(zine) : { widthMm: 1, heightMm: A_RATIO };
    const canvas = zine ? h('canvas', { 'aria-hidden': 'true' }) : null;
    const book = h(
      'button',
      { class: zine ? 'cover zine3d' : 'cover blank', type: 'button', tabindex: '-1', 'aria-label': zine ? `Open ${zine.name}` : 'Start a new zine' },
      zine ? h('span', { class: 'cover-pages', 'data-thick': zine.pageCount > 12 ? 'more' : null }) : null,
      zine ? h('span', { class: 'cover-front' }, canvas, h('i')) : h('span', { class: 'cover-add' }, icon('plus', 54)),
    );
    const caption = zine
      ? h(
          'div',
          { class: 'cover-cap' },
          h('div', { class: 'cap-row' }, h('h2', { text: zine.name }), h('button', { class: 'icon-btn', type: 'button', 'aria-label': `More for ${zine.name}`, onClick: () => app.openMore(zine) }, icon('more', 22))),
          h('p', {}, formatLabel(zine), h('br'), sizeText(zine)),
        )
      : h('div', { class: 'cover-cap' }, h('h2', { text: 'A new one' }), h('p', { text: 'Start with a folded sheet.' }));
    const el = h('div', { class: 'shelf-item' }, book, caption);
    const from = still ? 1 : 0;
    const card: Card = {
      zine,
      id: zine?.id ?? NEW_ID,
      el,
      book,
      canvas,
      caption,
      ratio: page.widthMm / page.heightMm,
      paintedAt: 0,
      wait: still ? 0 : 0.08 + (layout === 'row' ? Math.abs(i - target) : i) * 0.07,
      mix: spring(layout === 'row' ? 1 : 0),
      gx: spring(0, 200),
      gy: spring(0, 200),
      index: spring(i),
      drop: spring(from),
      hoverX: spring(0),
      hoverY: spring(0),
      open: spring(0),
    };
    book.addEventListener('click', () => {
      const k = cards.indexOf(card);
      if (layout === 'row' && k !== center) return goTo(k);
      if (card.zine) void app.go('preview', { id: card.zine.id, from: 'home' });
      else app.openNew();
    });
    return card;
  }

  function build(focusId?: string): void {
    const zines = filtered();
    const searching = Boolean((app.state.search || '').trim());
    const before = new Map(cards.map((c) => [c.id, c]));
    const want = tourFocusId() || focusId;
    let start = want ? zines.findIndex((z) => z.id === want) : -1;
    if (start < 0 && zines.length) {
      // First visit: the middle sample. After that: the last one worked on.
      if (zines.every((z) => z.sample)) start = Math.floor(zines.length / 2);
      else start = zines.reduce((best, z, i) => (z.updatedAt > zines[best]!.updatedAt ? i : best), 0);
    }
    target = Math.max(0, start);
    if (!cards.length) pos = target;
    const list: (Zine | null)[] = searching ? zines : [...zines, null];
    cards = list.map((z, i) => {
      const old = before.get(z?.id ?? NEW_ID);
      // Same zine, untouched: keep the card so it glides to its new place.
      if (old && old.zine === z) return old;
      const card = makeCard(z, i);
      if (old) {
        card.wait = 0;
        Object.assign(card, { mix: old.mix, gx: old.gx, gy: old.gy, index: old.index, drop: old.drop });
      } else if (before.size) card.wait = 0;
      return card;
    });
    shelf.replaceChildren(...cards.map((c) => c.el));
    nothing.hidden = zines.length > 0;
    nothing.textContent = searching ? 'No zine has that name.' : 'Nothing on the mat yet. Suspiciously tidy.';
    shelf.hidden = !cards.length;
    ticks.replaceChildren(
      ...cards.map((c, i) => h('button', { type: 'button', 'aria-label': c.zine ? `Go to ${c.zine.name}` : 'Go to a new zine', onClick: () => goTo(i) }, h('i'))),
    );
    ticks.style.width = `${Math.max(0, cards.length - 1) * 34}px`;
    mark.style.width = ticks.style.width;
    center = -1;
    setCenter(target);
    syncLayout();
    void preloadPreviews(zines.flatMap((z) => pageImageIds(z.pages[0]))).then(repaint);
    wake();
  }

  function repaint(): void {
    cards.forEach((c) => (c.paintedAt = 0));
    wake();
  }

  function setCenter(i: number): void {
    if (i === center) return;
    center = i;
    const c = cards[i];
    now.hidden = layout !== 'row' || !c;
    [...ticks.children].forEach((t, k) => t.classList.toggle('on', k === i));
    prevBtn.disabled = i <= 0;
    nextBtn.disabled = i >= cards.length - 1;
    cards.forEach((x, k) => x.book.classList.toggle('is-center', k === i));
    if (!c) return;
    const name = c.zine ? c.zine.name : 'A new one';
    titleEl.replaceChildren(
      ...name.split(/\s+/).flatMap((w, k) => {
        const s = h('span', { class: 'word', text: w });
        s.style.setProperty('--i', String(k));
        return k ? [' ', s] : [s];
      }),
    );
    metaEl.replaceChildren();
    if (c.zine) {
      metaEl.append(`${c.zine.pageCount} pages · ${formatLabel(c.zine)}`, h('span', { class: 'home-size', text: `${sizeText(c.zine)}, ${sheetsText(c.zine)}` }));
      if (c.zine.sample) metaEl.append(h('span', { class: 'home-size', text: 'Sample' }));
    } else metaEl.append('Pick a format, add photos and a few words, then print and fold.');
    zineActions.hidden = !c.zine;
    newActions.hidden = Boolean(c.zine);
  }

  // ------------------------------------------------------------ layout
  function syncLayout(): void {
    shelf.dataset.lay = layout;
    lays.querySelectorAll<HTMLButtonElement>('button').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.lay === layout)));
    now.hidden = layout !== 'row' || !cards.length;
    ruler.hidden = layout !== 'row' || cards.length < 2;
    // In the carousel the arrow keys move; in the grid every cover is a stop.
    cards.forEach((c) => (c.book.tabIndex = layout === 'grid' ? 0 : -1));
    shelf.tabIndex = layout === 'row' ? 0 : -1;
  }

  let morphAt = 0;
  function setLayout(next: Layout): void {
    if (next === layout) return;
    layout = next;
    try {
      localStorage.setItem(LAYOUT_KEY, next);
    } catch {
      // the choice lasts until the page closes
    }
    if (next === 'row') scroll.scrollTo({ top: 0, behavior: still ? 'auto' : 'smooth' });
    morphAt = performance.now();
    syncLayout();
    wake();
  }

  function goTo(i: number): void {
    if (!cards.length) return;
    target = clamp(i, 0, cards.length - 1);
    setCenter(target);
    wake();
  }

  // ------------------------------------------------------------ motion
  let pos = 0;
  let posV = 0;
  let step = 200; // px between the middle cover and its neighbour
  const lean = spring(0);
  const height = spring(0, 100);
  let raf = 0;
  let last = 0;
  let destroyed = false;

  function wake(): void {
    if (raf || destroyed) return;
    last = performance.now();
    raf = requestAnimationFrame(frame);
  }

  function frame(t: number): void {
    raf = 0;
    const dt = clamp((t - last) / 1000, 0.001, 0.05);
    last = t;
    if (move(dt) && !destroyed) raf = requestAnimationFrame(frame);
  }

  /** Places everything for this moment. True while something still moves. */
  function move(dt: number): boolean {
    const W = shelf.clientWidth;
    if (!W || !cards.length) return false;
    const n = cards.length;
    const row = layout === 'row';
    const small = W < 640;
    const at = performance.now();
    let moving = false;
    const go = (s: Spring, to: number, stiff: number, damp = 1): void => {
      if (springTo(s, to, stiff, dt, damp, still)) moving = true;
    };

    // Sizes: the carousel fills the height that is left, the grid fills the width.
    const top = shelf.getBoundingClientRect().top - scroll.getBoundingClientRect().top + scroll.scrollTop;
    const below = wrap.getBoundingClientRect().bottom - shelf.getBoundingClientRect().bottom; // title, buttons, ruler and margins
    const room = Math.floor(scroll.clientHeight - top - below);
    const coverH = clamp(room - 34, small ? 220 : 170, Math.min(560, W * (small ? 0.62 : 0.5) * A_RATIO));
    const coverW = coverH / A_RATIO;
    const cols = small ? 2 : Math.max(2, Math.floor((W + 44) / 250));
    const gap = small ? 20 : 44;
    const gridW = Math.min(small ? 210 : 250, (W - gap * (cols - 1)) / cols);
    const pitch = Math.min((W - gridW) / (cols - 1), gridW + (small ? 40 : 96));
    const gridH = gridW * A_RATIO;
    const rowH = gridH + (small ? 128 : 122);
    const near = coverW * (small ? 0.86 : 1.02);
    const far = coverW * (small ? 0.4 : 0.56);
    step = near;
    const wantH = row ? coverH + 34 : Math.ceil(n / cols) * rowH;
    if (!height.v && !height.x) height.x = wantH;
    go(height, wantH, 11);
    shelf.style.height = `${Math.round(height.x)}px`;

    // Where the carousel stands
    const before = pos;
    if (!drag && !wheeling) {
      if (still || (Math.abs(pos - target) < 0.0008 && Math.abs(posV) < 0.01)) {
        pos = target;
        posV = 0;
      } else {
        const s: Spring = { x: pos, v: posV, unit: 1 };
        springTo(s, target, 9.5, dt, 0.86, false);
        pos = s.x;
        posV = s.v;
        moving = true;
      }
    } else setCenter(clamp(Math.round(pos), 0, n - 1));
    go(lean, still ? 0 : clamp((pos - before) / dt, -5, 5), 10);
    mark.style.transform = `translateX(${n > 1 ? (clamp(pos, 0, n - 1) / (n - 1)) * 100 : 0}%)`;

    const inset = small ? (W - (pitch * (cols - 1) + gridW)) / 2 : 0;
    cards.forEach((c, i) => {
      const lateFor = 40 + Math.min(12, row ? Math.abs(i - pos) : i) * 34;
      if (at - morphAt < lateFor && c.mix.x !== (row ? 1 : 0)) moving = true;
      else go(c.mix, row ? 1 : 0, 9, 0.84);
      const gx = (i % cols) * pitch;
      const gy = Math.floor(i / cols) * rowH;
      if (c.paintedAt === 0 && c.gx.x === 0 && c.gy.x === 0 && c.drop.x === (still ? 1 : 0)) {
        c.gx.x = gx; // a new card starts in place instead of sliding in from the corner
        c.gy.x = gy;
      }
      go(c.gx, gx, 11);
      go(c.gy, gy, 11);
      go(c.index, i, 11);
      if (c.wait > 0) {
        c.wait -= dt;
        moving = true;
      } else go(c.drop, 1, 9, 0.72);

      const u = c.index.x - pos;
      const a = Math.abs(u);
      const side = Math.sign(u);
      const a1 = Math.min(1, a);
      const hover = hovered?.card === c && !drag ? hovered : null;
      go(c.hoverX, hover ? hover.x : 0, 12);
      go(c.hoverY, hover ? hover.y : 0, 12);
      go(c.open, hover && c.zine && (!row || a < 0.4) ? 1 : 0, 8.5, 0.8);

      const m = clamp(c.mix.x, -0.1, 1.1);
      const mm = clamp(m, 0, 1);
      const rowX = W / 2 + side * (a1 * near + Math.max(0, a - 1) * far);
      const rowY = coverH / 2 + 8 + a1 * coverH * 0.035;
      const arc = Math.sin(Math.PI * mm);
      const above = 1 - c.drop.x;
      const x = lerp(inset + c.gx.x + gridW / 2, rowX, m);
      const y = lerp(c.gy.x + gridH / 2, rowY, m) - arc * 26 - above * 120;
      const size = lerp(gridW / coverW, 1 - 0.27 * a1 - 0.06 * clamp(a - 1, 0, 3), m) * (1 + 0.05 * arc) * (1 + 0.28 * clamp(above, -0.05, 1)) * (1 + 0.02 * c.open.x);
      const turnY = lerp(0, -clamp(u, -1.4, 1.4) * 33, mm) + c.hoverX.x * 9 - lean.x * 2.6 * mm;
      const turnZ = lerp(0, clamp(u, -3, 3) * 1.5, mm) + arc * (i % 2 ? 5 : -5) + above * (i % 2 ? 15 : -13);
      const shown = clamp(c.drop.x * 2.4, 0, 1) * lerp(1, clamp(4.2 - a, 0, 1), mm);

      c.el.style.transform = `translate3d(${x.toFixed(2)}px,${y.toFixed(2)}px,0)`;
      c.el.style.zIndex = String(Math.round(50 - Math.min(40, a * 8) * mm));
      const b = c.book.style;
      const w = coverH * c.ratio;
      b.width = `${w.toFixed(1)}px`;
      b.height = `${coverH.toFixed(1)}px`;
      b.opacity = String(shown);
      b.visibility = shown < 0.01 ? 'hidden' : '';
      b.transform = `translate(-50%,-50%) scale(${size.toFixed(4)}) perspective(1500px) rotateX(${(-c.hoverY.x * 8).toFixed(2)}deg) rotateY(${turnY.toFixed(2)}deg) rotateZ(${turnZ.toFixed(2)}deg)`;
      b.setProperty('--open', Math.max(0, c.open.x).toFixed(3));
      b.setProperty('--dim', (0.36 * a1 * mm).toFixed(3));
      b.setProperty('--high', (0.35 + 0.65 * (1 - a1) * mm + 0.5 * arc + 0.8 * clamp(above, 0, 1)).toFixed(3));
      if (c.zine && c.canvas && shown > 0 && Math.abs(c.paintedAt - w) > 1) {
        c.paintedAt = w;
        renderPageToCanvas(c.zine, 1, w * Math.min(window.devicePixelRatio || 1, 2), { target: 'thumb', getImage: peekPreview }, c.canvas);
      }

      const cap = clamp(1 - mm * 2.6, 0, 1) * clamp(c.drop.x * 2 - 1, 0, 1);
      const cs = c.caption.style;
      cs.width = `${Math.max((gridW * c.ratio * A_RATIO), Math.min(gridW, 150)).toFixed(1)}px`;
      cs.transform = `translate(-50%,${(gridH / 2 + 16 + (1 - cap) * 14).toFixed(1)}px)`;
      cs.opacity = String(cap);
      cs.visibility = cap < 0.02 ? 'hidden' : 'visible';
    });
    return moving;
  }

  // ------------------------------------------------------------ mouse, touch, wheel, keys
  let drag: { x: number; pos: number; lastX: number; at: number; v: number; id: number; on: boolean } | null = null;
  let hovered: { card: Card; x: number; y: number } | null = null;
  let dragged = false;
  let wheeling = false;
  let wheelAt = 0;
  let wheelEnd: ReturnType<typeof setTimeout> | undefined;

  shelf.addEventListener('pointerdown', (e) => {
    if (e.button || layout !== 'row') return;
    dragged = false;
    drag = { x: e.clientX, pos, lastX: e.clientX, at: performance.now(), v: 0, id: e.pointerId, on: false };
  });
  shelf.addEventListener('pointermove', (e) => {
    if (e.pointerType === 'mouse') {
      const b = drag ? null : closestOf(e.target, '.cover');
      const card = b ? cards.find((c) => c.book === b) : undefined;
      if (b && card) {
        const r = b.getBoundingClientRect();
        hovered = { card, x: clamp((e.clientX - r.left) / r.width, 0, 1) - 0.5, y: clamp((e.clientY - r.top) / r.height, 0, 1) - 0.5 };
      } else hovered = null;
      wake();
    }
    const d = drag;
    if (!d || e.pointerId !== d.id) return;
    const dx = e.clientX - d.x;
    if (!d.on) {
      if (Math.abs(dx) < 7) return;
      d.on = dragged = true;
      shelf.classList.add('dragging');
      try {
        shelf.setPointerCapture(e.pointerId);
      } catch {
        // the pointer is already gone
      }
    }
    const t = performance.now();
    d.v = 0.65 * d.v + (0.35 * (e.clientX - d.lastX)) / Math.max(1, t - d.at);
    d.at = t;
    d.lastX = e.clientX;
    const end = cards.length - 1;
    let p = d.pos - dx / step;
    if (p < 0) p *= 0.32;
    if (p > end) p = end + (p - end) * 0.32;
    pos = p;
    posV = 0;
    wake();
  });
  const drop = (): void => {
    const d = drag;
    drag = null;
    shelf.classList.remove('dragging');
    if (!d?.on) return;
    const v = performance.now() - d.at > 90 ? 0 : d.v;
    posV = (-v * 1000) / step;
    goTo(Math.round(pos - (v * 110) / step));
    setTimeout(() => (dragged = false), 40);
  };
  shelf.addEventListener('pointerup', drop);
  shelf.addEventListener('pointercancel', drop);
  shelf.addEventListener('pointerleave', () => {
    hovered = null;
    wake();
  });
  // The click that ends a drag opens nothing.
  shelf.addEventListener(
    'click',
    (e) => {
      if (!dragged) return;
      e.preventDefault();
      e.stopPropagation();
      dragged = false;
    },
    true,
  );
  shelf.addEventListener(
    'wheel',
    (e) => {
      if (layout !== 'row' || e.ctrlKey) return;
      const sideways = Math.abs(e.deltaX) > Math.abs(e.deltaY);
      if (!sideways && scroll.scrollHeight - scroll.clientHeight > 40) return; // the page itself scrolls
      const d = (sideways ? e.deltaX : e.deltaY) * (e.deltaMode === 1 ? 33 : 1);
      if (!d) return;
      e.preventDefault();
      const t = performance.now();
      if (Math.abs(d) >= 60 && !sideways) {
        // A mouse wheel: one notch, one zine.
        if (t - wheelAt > 130) {
          wheelAt = t;
          goTo(target + Math.sign(d));
        }
        return;
      }
      wheeling = true;
      pos = clamp(pos + d / step, -0.3, cards.length - 0.7);
      posV = 0;
      clearTimeout(wheelEnd);
      wheelEnd = setTimeout(() => {
        wheeling = false;
        goTo(Math.round(pos));
      }, 110);
      wake();
    },
    { passive: false },
  );
  const onKey = (e: KeyboardEvent): void => {
    if (e.defaultPrevented || layout !== 'row' || document.querySelector('.backdrop')) return;
    if (closestOf(e.target, 'input, textarea, select')) return;
    const to: Record<string, number> = { ArrowRight: target + 1, ArrowLeft: target - 1, Home: 0, End: cards.length - 1 };
    if (e.key in to) {
      e.preventDefault();
      goTo(to[e.key]!);
    } else if ((e.key === 'Enter' || e.key === ' ') && e.target === shelf) {
      e.preventDefault();
      cards[center]?.book.click();
    }
  };
  document.addEventListener('keydown', onKey);

  searchInput.value = app.state.search || '';
  searchInput.addEventListener('input', () => {
    app.state.search = searchInput.value;
    build();
  });

  const ro = new ResizeObserver(() => wake());
  ro.observe(scroll);
  const offPreview = onPreviewLoaded(repaint);

  build(params.focusId);

  return {
    refresh(focusId?: string) {
      build(focusId || current()?.id);
    },
    destroy() {
      destroyed = true;
      ro.disconnect();
      offPreview();
      clearTimeout(wheelEnd);
      document.removeEventListener('keydown', onKey);
      cancelAnimationFrame(raf);
    },
  };
}
