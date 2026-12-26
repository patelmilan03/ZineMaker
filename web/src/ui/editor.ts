// Editor: spreads on a stage, a contextual panel, and a page strip.
// Ported from the demo's ui/editor.js. New in M5: undo/redo (D16b) and the
// printable-characters rule for text (D13f).
import { h, icon, fab, toast, segmented, slider, helpTip, hideHelp, promptDialog, closestOf, reducedMotion, type Slider } from './dom.ts';
import { renderPageToCanvas, photoUnderTitle, pageTextLayout, type DrawInfo, type PageTextLayout } from '../render/render.ts';
import { pageBoxes, fitInnerBox, resolvePhoto, panLimitFractions, pixelsFor, dpiStatus, fullTextRangePt, type Box, type PageRole } from '../core/layout.ts';
import {
  pageRole,
  zinePageSize,
  spreadsOf,
  uid,
  formatLabel,
  newPhoto,
  swapLayout,
  swapSpread,
  setPageKind,
  partnerPage,
  withFullBleed,
  imageIdsOf,
  boxOptsOf,
  syncSpanPhotos,
  isSpanSpread,
  syncSpanFrame,
  spreadLeft,
  pageFullBleed,
  setPageBleed,
  titleStyleOf,
  type TitleStyle,
  type TitleInk,
  PAGE_STYLES,
  pageStyleOf,
  setPageStyle,
  type PageStyle,
  canChangePages,
  changeFormat,
  zineBackground,
  backgroundSummary,
  hasPageOverrides,
  type Page,
  type Photo,
  type PageBackground,
  type TextMode,
  type BackMode,
  type Zine,
} from '../core/model.ts';
import { backgroundSettingsControls, patternOptions, canUsePattern } from './background.ts';
import { importImageFile, peekPreview, preloadPreviews, onPreviewLoaded } from '../images/images.ts';
import { TEXT_LIMITS, PRINT, PHOTO, AUTOSAVE_MS, IMAGES, FONTS, FONT_IDS, DEFAULT_FONT, type TextSize, type BlockAlign, type FontId } from '../core/config.ts';
import { rebaseMarks, toggleMark, hasMark, withMarks, cleanTextStyle, fontOf, MARK_FLAGS, type MarkFlag } from '../core/richtext.ts';
import { inkOn, meanLuminance } from '../core/titleink.ts';
import { printableOnly } from '../core/charset.ts';
import { storageMode } from '../app/storage.ts';
import { currentToolbar } from '../app/toolbar.ts';
import { UndoHistory } from '../app/history.ts';
import { setEditorPage } from './tour.ts';
import {
  ITEM_SLOTS,
  slotFrac,
  freeFrac,
  contentBox,
  itemAt,
  moveFrac,
  resizeFrac,
  snapToCentre,
  fitInside,
  nextRotation,
  ITEM_COLOR_IDS,
  ITEM_COLORS,
  type ItemColor,
  type PageItem,
  type ItemSlot,
} from '../core/items.ts';
import { STYLE_NAMES, pageStylePicture } from './pagestyles.ts';
import type { App, Params, ScreenApi } from '../app/app.ts';

const clamp = (v: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, v));
/** How close (in screen pixels) a dragged box must get to the page centre to snap. */
const SNAP_PX = 7;
const dprNow = () => Math.min(window.devicePixelRatio || 1, 2);
const CHARSET_NOTE = 'Some characters can’t be printed with the zine’s typewriter font, so they were left out.';

interface View {
  p: number;
  wrap: HTMLDivElement;
  canvas: HTMLCanvasElement;
  badge: HTMLSpanElement;
  busy: HTMLDivElement;
  cssW: number;
  wheelT?: ReturnType<typeof setTimeout>;
}

type Gesture =
  | { type: 'tap' | 'pan' | 'none'; x: number; y: number; canPan: boolean; panX: number; panY: number }
  | { type: 'pinch'; d0: number; z0: number }
  | { type: 'item' | 'resize'; p: number; id: string; x: number; y: number; from: { x: number; y: number; w: number; h: number }; moved: boolean };

/** The fingers down on a page and what they are doing. */
interface Touch {
  pointers: Map<number, { x: number; y: number }>;
  g: Gesture | null;
}

const newTouch = (): Touch => ({ pointers: new Map(), g: null });

type PanelView = 'page' | 'photo' | 'text' | 'background' | 'zine';
type TextField = 'title' | 'caption' | 'body' | 'backText';
type Tool = { id: string; label: string; icon: string; open?: PanelView };

export async function mount(host: HTMLElement, params: Params, app: App): Promise<ScreenApi> {
  const source = app.zine(params.id);
  if (!source) {
    void app.go('home', {}, { replace: true });
    return { destroy() {} };
  }
  let zine: Zine = JSON.parse(JSON.stringify(source)) as Zine;
  /** The side panel's tabs hold every tool; otherwise the floating bar and one panel view at a time (D22). */
  const tabbed = currentToolbar() === 'tabs';
  let spreads = spreadsOf(zine);
  let selected = clamp(params.page || 1, 1, zine.pageCount);
  let spreadIdx = spreadFor(selected);
  let views: View[] = [];
  let panelPage: Page | null = null; // the page the panel's tools change
  let selItem: string | null = null; // the added text/photo being edited
  /** What the panel is about (#122). A selected box (`selItem`) takes over from `view`. */
  let view: PanelView = 'page';
  let tool = ''; // the open tool in the view's bottom row
  let bgScope: 'page' | 'zine' = 'page'; // tabs: whose background is being changed
  const thumbs = new Map<number, HTMLCanvasElement>();
  let refs: { zoom?: Slider; dpi?: HTMLParagraphElement; pos?: () => void } = {};
  let saveTimer: ReturnType<typeof setTimeout> | undefined;
  let thumbTimer: ReturnType<typeof setTimeout> | undefined;
  let dirty = false;
  let destroyed = false;
  const dirtyThumbs = new Set<number>();
  const history = new UndoHistory<Zine>(zine);

  /** Which spread shows a page. The covers stand alone. */
  function spreadFor(p: number): number {
    return Math.max(0, spreads.findIndex((s) => s.includes(p)));
  }

  const size = () => zinePageSize(zine);
  const pageAt = (p: number): Page => zine.pages[p - 1]!;

  // ------------------------------------------------------------ header
  const nameBtn = h('button', { class: 'name-btn', type: 'button', title: 'Rename' });
  const status = h('span', { class: 'save-status', 'aria-live': 'polite' });
  const fmtEl = h('span', { class: 'fmt', 'data-testid': 'format-label' });
  const pagesEl = h('span', { class: 'pages hide-xs' });
  const sub = h('p', { class: 'bar-sub' }, fmtEl, pagesEl, status);
  const nameField = h('input', { class: 'name-field', type: 'text', 'aria-label': 'Zine name', maxlength: TEXT_LIMITS.name, autocomplete: 'off', spellcheck: 'false' });
  nameField.addEventListener('input', () => {
    const clean = printableOnly(nameField.value);
    if (clean.removed) nameField.value = clean.text;
    const name = clean.text.trim();
    if (!name || name === zine.name) return;
    zine.name = name;
    zine.nameLinked = false;
    commit('name');
  });
  nameField.addEventListener('blur', () => {
    history.breakMerge();
    syncHeader(); // an emptied name goes back to the last one
  });
  nameField.addEventListener('keydown', (e) => {
    if (e.key === 'Enter') nameField.blur();
  });
  nameBtn.addEventListener('click', rename);
  const previewBtn = tabbed
    ? h('button', { class: 'btn secondary sm', type: 'button', onClick: () => void leave('preview') }, '3D', h('span', { class: 'bar-word', text: ' preview' }))
    : fab('book', 'Preview in 3D', () => leave('preview'), 'icon-btn');
  previewBtn.dataset.tour = 'editor-preview';
  const undoBtn = fab('undo', 'Undo', () => undo(), 'icon-btn');
  const redoBtn = fab('redo', 'Redo', () => redo(), 'icon-btn');
  undoBtn.title = 'Undo (Ctrl+Z)';
  redoBtn.title = 'Redo (Ctrl+Shift+Z)';
  const exportBtn = h(
    'button',
    { class: 'btn light sm', type: 'button', 'aria-label': 'Export', onClick: () => leave('export') },
    ...(tabbed ? ['Export'] : [icon('share', 18), h('span', { class: 'hide-xs', text: 'Export' })]),
  );
  const header = h(
    'header',
    { class: tabbed ? 'bar tabbed' : 'bar' },
    fab('back', 'Back to library', () => leave('home'), 'icon-btn'),
    ...(tabbed ? [nameField, status] : [h('div', { class: 'bar-titles' }, nameBtn, sub)]),
    h('div', { class: 'bar-actions' }, undoBtn, redoBtn, previewBtn, exportBtn),
  );

  // ------------------------------------------------------------ layout
  const spreadEl = h('div', { class: 'spread', 'data-tour': 'spread' });
  const stageHint = h('p', { class: 'stage-hint' });
  const prevBtn = fab('back', 'Turn back one spread', () => turnTo(spreadIdx - 1), 'fab stage-arrow prev');
  const nextBtn = fab('next', 'Turn to the next spread', () => turnTo(spreadIdx + 1), 'fab stage-arrow next');
  const dots = h('div', { class: 'stage-dots', role: 'group', 'aria-label': 'Spreads' });
  const grip = h('div', { class: 'tb-grip', title: 'Drag to move the toolbar. Double-click to put it back.', 'aria-label': 'Drag handle for the toolbar' }, h('span', { class: 'tb-dots' }));
  const tbItems = h('div', { class: 'tb-items' });
  const toolbar = h('div', { class: 'page-toolbar', role: 'toolbar', 'aria-label': 'Quick tools for the selected page', 'data-testid': 'page-toolbar' }, grip, tbItems);
  const film = h('div', { class: 'film-strip', role: 'group', 'aria-label': 'Photos in this zine' });
  // Phones: turn buttons and "Zoom in on page"; the page strip below moves through the book.
  let zoomed = false;
  const turnBack = h('button', { class: 'pill-btn', type: 'button', text: '‹ Turn back', onClick: () => turnTo(spreadIdx - 1) });
  const turnFwd = h('button', { class: 'pill-btn', type: 'button', text: 'Turn page ›', onClick: () => turnTo(spreadIdx + 1) });
  const zoomBtn = h('button', { class: 'pill-btn', type: 'button', 'aria-pressed': 'false', text: 'Zoom in on page' });
  const phoneBar = h('div', { class: 'phone-bar' }, h('div', { class: 'phone-row' }, turnBack, zoomBtn, turnFwd));
  const stage = h('section', { class: 'stage', 'aria-label': 'Current spread' }, tabbed ? null : toolbar, spreadEl, stageHint, dots, tabbed ? null : film, phoneBar, prevBtn, nextBtn);
  const panel = h('aside', { class: tabbed ? 'panel tabbed' : 'panel', 'aria-label': 'Page settings' });
  const strip = h('nav', { class: 'strip', 'aria-label': 'Pages', 'data-tour': 'strip' });
  const fileInput = h('input', { type: 'file', accept: IMAGES.acceptedTypes, class: 'sr-only', tabindex: '-1', 'aria-hidden': 'true', 'data-testid': 'photo-input' });
  const body = h('div', { class: 'editor-body' }, stage, panel, strip);
  const screen = h('main', { class: 'screen editor' }, header, body, fileInput);
  host.appendChild(screen);

  function syncHeader(): void {
    nameBtn.textContent = zine.name;
    if (nameField.value.trim() !== zine.name) nameField.value = zine.name;
    fmtEl.textContent = formatLabel(zine);
    pagesEl.textContent = `· ${zine.pageCount} pages`;
  }

  function setStatus(s: 'saving' | 'saved' | 'error'): void {
    const mem = storageMode() === 'memory';
    status.textContent = s === 'saving' ? 'Saving…' : s === 'error' ? 'Not saved' : mem ? 'Saved for this session' : 'Saved';
    status.dataset.state = s;
  }

  function syncUndo(): void {
    undoBtn.disabled = !history.canUndo;
    redoBtn.disabled = !history.canRedo;
  }

  // ------------------------------------------------------------ saving
  /** A committed edit: one undo step (merged with the last if `key` matches), then autosave. */
  function commit(key?: string): void {
    // A photo that runs across two pages is kept the same on both.
    const synced = syncSpanPhotos(syncSpanFrame(zine, selected), selected);
    if (synced !== zine) {
      zine = synced;
      const left = spreadLeft(zine, selected);
      redraw(left);
      redraw(left + 1);
    }
    syncTitleInk();
    // A drag can select the other page without rebuilding the panel, whose tools would then change the wrong page.
    if (pageAt(selected) !== panelPage) buildPanel();
    history.record(zine, key);
    syncUndo();
    scheduleSave();
  }
  function scheduleSave(): void {
    dirty = true;
    setStatus('saving');
    clearTimeout(saveTimer);
    saveTimer = setTimeout(flush, AUTOSAVE_MS);
  }
  async function flush(): Promise<void> {
    clearTimeout(saveTimer);
    if (!dirty) return;
    dirty = false;
    zine.updatedAt = Date.now();
    try {
      await app.saveZine(zine);
      if (!destroyed) setStatus('saved');
    } catch (e) {
      console.error(e);
      if (!destroyed) setStatus('error');
      toast('Couldn’t save. Your browser storage may be full.', 'error');
    }
  }

  // ------------------------------------------------------------ page count
  /** The page to select after the page count changes: the back cover stays the back cover. */
  function mapPage(p: number, oldCount: number, newCount: number): number {
    return p === oldCount ? newCount : clamp(p, 1, newCount - 1);
  }

  /** Rebuild everything that depends on the page count. */
  function afterPageCountChange(oldCount: number): void {
    spreads = spreadsOf(zine);
    selected = mapPage(selected, oldCount, zine.pageCount);
    spreadIdx = spreadFor(selected);
    buildStrip();
  }

  async function changePagesHere(): Promise<void> {
    const count = await app.pickPageCount(zine);
    if (!count || destroyed) return;
    const oldCount = zine.pageCount;
    zine = changeFormat(zine, zine.format, count).zine;
    history.breakMerge();
    afterPageCountChange(oldCount);
    syncHeader();
    buildSpread();
    buildPanel();
    commit();
  }

  // ------------------------------------------------------------ undo / redo
  function restore(snapshot: Zine | null): void {
    if (!snapshot) return;
    const oldCount = zine.pageCount;
    zine = snapshot;
    inkSeen = inkSource();
    if (zine.pageCount !== oldCount) afterPageCountChange(oldCount);
    syncHeader();
    buildSpread();
    buildPanel();
    paintThumbs([...thumbs.keys()]);
    syncUndo();
    scheduleSave();
  }
  const undo = () => restore(history.undo());
  const redo = () => restore(history.redo());

  const onUndoKey = (e: KeyboardEvent) => {
    if (e.defaultPrevented || document.querySelector('.backdrop')) return; // a sheet is open, or Escape closed a help note
    if (e.key === 'Escape' && !tabbed && view !== 'page' && !selItem) return setView('page');
    if (!(e.ctrlKey || e.metaKey) || e.altKey) return;
    const k = e.key.toLowerCase();
    if (k === 'z' && !e.shiftKey) {
      e.preventDefault();
      undo();
    } else if ((k === 'z' && e.shiftKey) || k === 'y') {
      e.preventDefault();
      redo();
    }
  };
  document.addEventListener('keydown', onUndoKey);

  async function leave(where: 'home' | 'preview' | 'export'): Promise<void> {
    await flush();
    if (where === 'home') void app.go('home', { focusId: zine.id });
    else if (where === 'preview') void app.go('preview', { id: zine.id, from: 'editor', page: selected });
    else void app.go('export', { id: zine.id, from: 'editor' });
  }

  async function rename(): Promise<void> {
    const v = await promptDialog({
      title: 'Rename zine',
      label: 'Name in your library',
      value: zine.name,
      maxLength: TEXT_LIMITS.name,
      clean: (s) => printableOnly(s).text,
    });
    if (!v) return;
    zine.name = v;
    zine.nameLinked = false;
    syncHeader();
    commit();
  }

  // ------------------------------------------------------------ stage
  function photoCapable(p: number): boolean {
    const r = pageRole(zine, p);
    return r === 'cover' || r === 'photo';
  }

  function pageLabel(p: number): string {
    const r = pageRole(zine, p);
    if (r === 'cover') return 'Front cover';
    if (r === 'back' || p === zine.pageCount) return 'Back cover';
    return `Page ${p}`;
  }

  function buildSpread(): void {
    endFlip?.();
    spreadEl.textContent = '';
    const pages = spreads[spreadIdx]!;
    spreadEl.classList.toggle('single', pages.length === 1);
    // Fingers on the two halves of a photo across both pages make one gesture.
    const shared = isSpanSpread(zine, pages[0]!) ? newTouch() : null;
    views = pages.map((p) => makeView(p, shared ?? newTouch()));
    views.forEach((v) => spreadEl.appendChild(v.wrap));
    sizeSpread();
    stageHint.textContent = hintFor();
  }

  function hintFor(): string {
    const p = selected;
    if (photoCapable(p)) {
      return pageAt(p).photo ? 'Drag to move the photo · pinch or scroll to zoom' : 'Tap the empty slot to add a photo, or drop one on it';
    }
    return 'Tap a page to edit it';
  }

  function makeView(p: number, touch: Touch): View {
    const canvas = h('canvas', { 'aria-hidden': 'true' });
    const badge = h('span', { class: 'dpi-badge', hidden: true });
    const busy = h('div', { class: 'pg-busy', hidden: true }, h('span', { class: 'spinner' }), h('span', { text: 'Adding photo…' }));
    const wrap = h(
      'div',
      { class: 'pg', tabindex: '0', role: 'button', 'data-page': p },
      canvas,
      badge,
      busy,
      h('span', { class: 'pg-num', 'aria-hidden': 'true', text: pageLabel(p) }),
      h('span', { class: 'pg-tag', 'aria-hidden': 'true', text: `Editing ${pageLabel(p).toLowerCase()}` }),
    );
    const v: View = { p, wrap, canvas, badge, busy, cssW: 0 };
    wireView(v, touch);
    return v;
  }

  function sizeSpread(): void {
    const r = stage.getBoundingClientRect();
    // The hint and the row of dots under the spread; phones have neither.
    const hintH = window.innerWidth >= 960 ? 54 : phoneLayout() ? 0 : 30;
    const tbH = (toolbar.offsetHeight ? toolbar.offsetHeight + 10 : 0) + (!tabbed && film.offsetHeight ? film.offsetHeight + 6 : 0) + (phoneBar.offsetHeight ? phoneBar.offsetHeight + 6 : 0);
    const pad = phoneLayout() ? 6 : 12;
    const { widthMm: W, heightMm: H } = size();
    const aspect = W / H;
    const side = prevBtn.offsetWidth ? prevBtn.offsetWidth + 24 : pad; // clear of the arrows
    const availW = Math.max(80, r.width - side * 2);
    const availH = Math.max(80, r.height - pad * 2 - hintH - tbH);
    const pw = zoomed ? Math.floor(availW * 0.94) : Math.floor(Math.min(availW / 2, availH * aspect)); // a cover on its own is as big as the pages inside
    const ph = Math.floor(pw / aspect);
    views.forEach((v) => {
      v.cssW = pw;
      v.wrap.style.width = `${pw}px`;
      v.wrap.style.height = `${ph}px`;
      draw(v);
    });
    placeToolbar();
  }

  function draw(v: View): void {
    if (!v.cssW) return;
    const { info } = renderPageToCanvas(zine, v.p, v.cssW * dprNow(), { target: 'screen', getImage: peekPreview }, v.canvas);
    v.wrap.classList.toggle('selected', v.p === selected);
    v.wrap.setAttribute('aria-pressed', String(v.p === selected));
    v.wrap.setAttribute('aria-label', `${pageLabel(v.p)}, ${pageRole(zine, v.p)} page${v.p === selected ? ', selected' : ''}`);
    const st = info.photo ? dpiStatus(info.photo.dpi) : 'ok';
    v.badge.hidden = st === 'ok';
    if (st !== 'ok' && info.photo) {
      v.badge.className = `dpi-badge ${st}`;
      v.badge.textContent = st === 'low' ? `Low res · ${Math.round(info.photo.dpi)} DPI` : `${Math.round(info.photo.dpi)} DPI`;
      v.badge.title = 'Below 300 DPI at this size';
    }
    if (v.p === selected) updateDpiLine(info);
    syncFrame(v);
  }

  /** Faint centre lines while a dragged box sits on the page's centre (never printed). */
  function showGuides(v: View, vertical: boolean, horizontal: boolean): void {
    for (const [cls, on] of [['v', vertical], ['h', horizontal]] as const) {
      const line = v.wrap.querySelector(`.snap-guide.${cls}`);
      if (on && !line) v.wrap.appendChild(h('div', { class: `snap-guide ${cls}`, 'aria-hidden': 'true' }));
      else if (!on) line?.remove();
    }
  }

  /** The outline and resize handle around the selected item (never printed). */
  function syncFrame(v: View): void {
    const item = selectedItem(v.p);
    let frame = v.wrap.querySelector<HTMLDivElement>('.item-frame');
    if (!item) {
      frame?.remove();
      return;
    }
    if (!frame) {
      frame = h('div', { class: 'item-frame', 'aria-hidden': 'true' }, h('span', { class: 'item-handle' }));
      v.wrap.appendChild(frame);
    }
    Object.assign(frame.style, { left: `${item.x * 100}%`, top: `${item.y * 100}%`, width: `${item.w * 100}%`, height: `${item.h * 100}%` });
  }

  let drawRaf = 0;
  const pendingDraw = new Set<number>();
  function redraw(p = selected): void {
    pendingDraw.add(p);
    if (!drawRaf) {
      drawRaf = requestAnimationFrame(() => {
        drawRaf = 0;
        views.forEach((v) => pendingDraw.has(v.p) && draw(v));
        pendingDraw.clear();
      });
    }
    markThumb(p);
  }

  /** After a change to page p's photo, also while dragging: the other half of a photo across two pages moves with it. */
  function redrawPhoto(p = selected): void {
    if (isSpanSpread(zine, p)) {
      zine = syncSpanPhotos(zine, p);
      redraw(partnerPage(zine, p));
    }
    redraw(p);
  }

  // ------------------------------------------------------------ gestures
  function slotFor(p: number): Box {
    const { widthMm: W, heightMm: H } = size();
    return pageBoxes(pageRole(zine, p), W, H, pageFullBleed(zine, p), boxOptsOf(zine, p)).photo!;
  }

  function clampPhoto(p: number, photo: Photo): void {
    const src = peekPreview(photo.imageId);
    if (!src) return;
    const r = resolvePhoto(slotFor(p), photo, src.w, src.h);
    photo.panX = r.panX;
    photo.panY = r.panY;
  }

  function wireView(v: View, touch: Touch): void {
    const photoOf = () => pageAt(v.p).photo;
    const boxFor = (photo: Photo) => (photo.mode === 'fit' ? fitInnerBox(slotFor(v.p)) : slotFor(v.p));
    const dist = () => {
      const [a, b] = [...touch.pointers.values()];
      return Math.hypot(a!.x - b!.x, a!.y - b!.y) || 1;
    };

    v.wrap.addEventListener('pointerdown', (e) => {
      if (e.pointerType === 'mouse' && e.button !== 0) return;
      try {
        v.wrap.setPointerCapture(e.pointerId);
      } catch {
        // ignore
      }
      touch.pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
      if (touch.pointers.size === 1) {
        const rect = v.wrap.getBoundingClientRect();
        const onHandle = (e.target as HTMLElement).classList.contains('item-handle');
        const hit = onHandle ? selectedItem(v.p) : itemAt(pageAt(v.p).items, (e.clientX - rect.left) / rect.width, (e.clientY - rect.top) / rect.height);
        if (hit) {
          e.preventDefault(); // dragging an item must not start selecting text on the page
          swipe.blocked = true;
          touch.g = { type: onHandle ? 'resize' : 'item', p: v.p, id: hit.id, x: e.clientX, y: e.clientY, from: { x: hit.x, y: hit.y, w: hit.w, h: hit.h }, moved: false };
          return;
        }
        if (selItem) deselectItem();
      }
      const photo = photoOf();
      const canPan = Boolean(photoCapable(v.p) && photo && peekPreview(photo.imageId));
      if (canPan) swipe.blocked = true; // this drag moves the photo, not the page
      if (touch.pointers.size === 1) {
        touch.g = { type: 'tap', x: e.clientX, y: e.clientY, canPan, panX: photo?.panX || 0, panY: photo?.panY || 0 };
      } else if (touch.pointers.size === 2 && canPan && photo) {
        touch.g = { type: 'pinch', d0: dist(), z0: photo.zoom };
      }
    });
    v.wrap.addEventListener('pointermove', (e) => {
      if (!touch.pointers.has(e.pointerId) || !touch.g) return;
      touch.pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
      if (touch.g.type === 'item' || touch.g.type === 'resize') {
        const gi = touch.g;
        if (gi.p !== v.p) return;
        const item = pageAt(v.p).items?.find((it) => it.id === gi.id);
        if (!item) return;
        const dx = e.clientX - gi.x;
        const dy = e.clientY - gi.y;
        if (!gi.moved && Math.hypot(dx, dy) <= 5) return;
        gi.moved = true;
        e.preventDefault();
        if (v.p !== selected) select(v.p, false);
        selItem = gi.id;
        const rect = v.wrap.getBoundingClientRect();
        let next = (gi.type === 'item' ? moveFrac : resizeFrac)(gi.from, dx / rect.width, dy / rect.height, !item.unbound);
        if (gi.type === 'item') {
          const snap = snapToCentre(next, SNAP_PX / rect.width, SNAP_PX / rect.height);
          next = snap.frac;
          showGuides(v, snap.vertical, snap.horizontal);
        }
        Object.assign(item, next);
        delete item.slot; // moved by hand: it sits freely now
        redraw(v.p);
        syncFrame(v);
        return;
      }
      const photo = photoOf();
      if (touch.g.type === 'pinch') {
        if (touch.pointers.size === 2 && photo) {
          photo.zoom = clamp((touch.g.z0 * dist()) / touch.g.d0, PHOTO.zoomMin, PHOTO.zoomMax);
          clampPhoto(v.p, photo);
          refs.zoom?.setValue(photo.zoom);
          refs.pos?.();
          if (v.p !== selected) select(v.p, false);
          redrawPhoto(v.p);
        }
        return;
      }
      const dx = e.clientX - touch.g.x;
      const dy = e.clientY - touch.g.y;
      if (touch.g.type === 'tap' && Math.hypot(dx, dy) > 5) touch.g.type = touch.g.canPan ? 'pan' : 'none';
      if (touch.g.type === 'pan' && photo) {
        e.preventDefault();
        const { widthMm: W } = size();
        const mmPerPx = W / v.cssW;
        const box = boxFor(photo);
        photo.panX = touch.g.panX + (dx * mmPerPx) / box.w;
        photo.panY = touch.g.panY + (dy * mmPerPx) / box.h;
        clampPhoto(v.p, photo);
        if (v.p !== selected) select(v.p, false);
        refs.pos?.();
        redrawPhoto(v.p);
      }
    });
    const end = (e: PointerEvent) => {
      if (!touch.pointers.has(e.pointerId)) return;
      touch.pointers.delete(e.pointerId);
      if (!touch.g) return;
      if (touch.g.type === 'item' || touch.g.type === 'resize') {
        const { id, moved, type } = touch.g;
        if (touch.g.p !== v.p) return;
        touch.g = null;
        showGuides(v, false, false);
        tapItem(v.p, id, !moved && type === 'item' && e.type === 'pointerup');
        if (moved) commit();
        return;
      }
      if (touch.g.type === 'tap' && touch.pointers.size === 0) {
        const r = v.wrap.getBoundingClientRect();
        tapPage(v.p, e.type === 'pointerup' ? { x: (e.clientX - r.left) / r.width, y: (e.clientY - r.top) / r.height } : undefined);
      }
      if ((touch.g.type === 'pan' || touch.g.type === 'pinch') && touch.pointers.size === 0) {
        commit();
        showPhotoView();
      }
      if (touch.pointers.size === 0) touch.g = null;
      else if (touch.g.type === 'pinch') {
        commit();
        touch.g = { type: 'none', x: 0, y: 0, canPan: false, panX: 0, panY: 0 };
      }
    };
    v.wrap.addEventListener('pointerup', end);
    v.wrap.addEventListener('pointercancel', end);

    v.wrap.addEventListener(
      'wheel',
      (e) => {
        const photo = photoOf();
        if (!photo || !photoCapable(v.p) || selItem) return;
        e.preventDefault();
        photo.zoom = clamp(photo.zoom * Math.exp(-e.deltaY * 0.0015), PHOTO.zoomMin, PHOTO.zoomMax);
        clampPhoto(v.p, photo);
        if (v.p !== selected) select(v.p, false);
        refs.zoom?.setValue(photo.zoom);
        refs.pos?.();
        redrawPhoto(v.p);
        clearTimeout(v.wheelT);
        v.wheelT = setTimeout(() => commit(), 250);
      },
      { passive: false },
    );

    v.wrap.addEventListener('keydown', (e) => {
      const item = selectedItem(v.p);
      if (item && !e.ctrlKey && !e.metaKey) {
        const step = e.shiftKey ? 0.1 : 0.01;
        const d = e.key === 'ArrowLeft' ? [-step, 0] : e.key === 'ArrowRight' ? [step, 0] : e.key === 'ArrowUp' ? [0, -step] : e.key === 'ArrowDown' ? [0, step] : null;
        if (d) {
          e.preventDefault();
          Object.assign(item, moveFrac(item, d[0]!, d[1]!, !item.unbound));
          delete item.slot;
          redraw(v.p);
          syncFrame(v);
          commit(`item:${item.id}`);
          return;
        }
        if (e.key === 'Delete' || e.key === 'Backspace') {
          e.preventDefault();
          removeItem();
          return;
        }
        if (e.key === 'Escape') {
          deselectItem();
          return;
        }
      }
      const photo = photoOf();
      if (e.key === 'Enter' || e.key === ' ') {
        e.preventDefault();
        tapPage(v.p);
        return;
      }
      if (!photo || !photoCapable(v.p) || e.ctrlKey || e.metaKey) return;
      const step = e.shiftKey ? 0.1 : 0.02;
      let used = true;
      if (e.key === 'ArrowLeft') photo.panX -= step;
      else if (e.key === 'ArrowRight') photo.panX += step;
      else if (e.key === 'ArrowUp') photo.panY -= step;
      else if (e.key === 'ArrowDown') photo.panY += step;
      else if (e.key === '+' || e.key === '=') photo.zoom = clamp(photo.zoom * 1.1, PHOTO.zoomMin, PHOTO.zoomMax);
      else if (e.key === '-') photo.zoom = clamp(photo.zoom / 1.1, PHOTO.zoomMin, PHOTO.zoomMax);
      else used = false;
      if (!used) return;
      e.preventDefault();
      if (v.p !== selected) select(v.p, false);
      clampPhoto(v.p, photo);
      refs.zoom?.setValue(photo.zoom);
      refs.pos?.();
      redrawPhoto(v.p);
      commit(`nudge:${v.p}`);
    });

    // drag and drop a photo file
    v.wrap.addEventListener('dragover', (e) => {
      if (!photoCapable(v.p)) return;
      e.preventDefault();
      v.wrap.classList.add('drop');
    });
    v.wrap.addEventListener('dragleave', () => v.wrap.classList.remove('drop'));
    v.wrap.addEventListener('drop', (e) => {
      v.wrap.classList.remove('drop');
      if (!photoCapable(v.p)) return;
      e.preventDefault();
      const files = [...(e.dataTransfer?.files || [])];
      const file = files.find((f) => f.type.startsWith('image/')) || files[0];
      if (file) void importPhoto(v.p, file);
    });
  }

  /** A tap opens the view of what is there: the photo, the words, or the page. */
  function tapPage(p: number, at?: { x: number; y: number }): void {
    const empty = photoCapable(p) && !pageAt(p).photo;
    if (p !== selected) select(p);
    const hit = at ? regionAt(p, at.x, at.y) : 'page';
    const next: PanelView = hit === 'photo' && empty ? 'page' : hit;
    if (at && (next !== view || selItem)) setView(next);
    if (empty && (!at || hit === 'photo')) openPicker(p);
  }

  /** What sits at a point of the page (given as fractions of its size). */
  function regionAt(p: number, fx: number, fy: number): 'page' | 'photo' | 'text' {
    const { widthMm: W, heightMm: H } = size();
    const boxes = pageBoxes(pageRole(zine, p), W, H, pageFullBleed(zine, p), boxOptsOf(zine, p));
    const inside = (b?: Box) => Boolean(b && fx * W >= b.x && fx * W <= b.x + b.w && fy * H >= b.y && fy * H <= b.y + b.h);
    const field = wordsField(p);
    const words = field && { title: pageTextLayout(zine, p)?.label ?? boxes.title, caption: boxes.caption, body: boxes.full, backText: boxes.back }[field];
    if (words && inside(words)) return 'text';
    return inside(boxes.photo) ? 'photo' : 'page';
  }

  function showPhotoView(): void {
    if (tabbed ? shownPart() !== 'photo' : view !== 'photo' || selItem) setView('photo', 'crop');
  }

  // ------------------------------------------------------------ photos
  let pickerTarget: number | null = null;
  let pickerItem: string | null = null;
  function openPicker(p: number, itemId: string | null = null): void {
    pickerTarget = p;
    pickerItem = itemId;
    fileInput.value = '';
    fileInput.click();
  }
  fileInput.addEventListener('change', () => {
    const f = fileInput.files?.[0];
    if (f && pickerTarget) void (pickerItem ? importItemPhoto(pickerTarget, pickerItem, f) : importPhoto(pickerTarget, f));
  });

  async function importPhoto(p: number, file: File): Promise<void> {
    const v = views.find((x) => x.p === p);
    if (v) v.busy.hidden = false;
    try {
      const id = await importImageFile(file, zine.id);
      if (destroyed) return;
      const page = pageAt(p);
      const keep = page.photo ? { mode: page.photo.mode } : {};
      // The old photo stays stored until the editor closes, so undo can bring it back (D16b).
      page.photo = { ...newPhoto(id), ...keep };
      select(p);
      redraw(p);
      buildPanel();
      commit();
    } catch (err) {
      toast((err as Error).message || 'Couldn’t add that photo.', 'error');
    } finally {
      if (v) v.busy.hidden = true;
    }
  }

  function removePhoto(): void {
    pageAt(selected).photo = null;
    buildPanel();
    redraw(selected);
    stageHint.textContent = hintFor();
    commit();
  }

  // ------------------------------------------------------------ added items
  function selectedItem(p: number): PageItem | null {
    return (p === selected && selItem && pageAt(p).items?.find((it) => it.id === selItem)) || null;
  }

  function deselectItem(): void {
    selItem = null;
    view = 'page';
    tool = '';
    buildPanel();
    views.forEach((v) => syncFrame(v));
  }

  function tapItem(p: number, id: string, pick: boolean): void {
    const wasSelected = selected === p && selItem === id;
    if (p !== selected) select(p, false);
    if (selItem !== id) tool = '';
    selItem = id;
    buildPanel();
    views.forEach((v) => syncFrame(v));
    const item = selectedItem(p);
    // A tap on an empty photo slot, or a second tap on a text, goes straight to editing it.
    if (pick && item?.kind === 'photo' && !item.photo) openPicker(p, id);
    else if (pick && wasSelected && item?.kind === 'text') panel.querySelector<HTMLTextAreaElement>('#ctl-item-text')?.focus();
  }

  function addItem(kind: PageItem['kind']): void {
    const page = pageAt(selected);
    const item: PageItem = {
      id: uid('x'),
      kind,
      ...freeFrac(kind),
      rotation: 0,
      ...(kind === 'text' ? { text: '', size: 'medium' as TextSize, align: 'center' as BlockAlign } : { photo: null }),
    };
    page.items = [...(page.items ?? []), item];
    selItem = item.id;
    tool = '';
    redraw(selected);
    buildPanel();
    commit();
    if (kind === 'photo') openPicker(selected, item.id);
    else panel.querySelector<HTMLTextAreaElement>('#ctl-item-text')?.focus();
  }

  function removeItem(): void {
    const page = pageAt(selected);
    page.items = (page.items ?? []).filter((it) => it.id !== selItem);
    if (!page.items.length) delete page.items;
    selItem = null;
    view = 'page';
    tool = '';
    buildPanel();
    redraw(selected);
    views.forEach((v) => syncFrame(v));
    commit();
  }

  function clampItemPhoto(item: PageItem): void {
    const src = item.photo && peekPreview(item.photo.imageId);
    if (!item.photo || !src) return;
    const { widthMm: W, heightMm: H } = size();
    const r = resolvePhoto(contentBox(item, W, H), item.photo, src.w, src.h);
    item.photo.panX = r.panX;
    item.photo.panY = r.panY;
  }

  async function importItemPhoto(p: number, itemId: string, file: File): Promise<void> {
    const v = views.find((x) => x.p === p);
    if (v) v.busy.hidden = false;
    try {
      const id = await importImageFile(file, zine.id);
      if (destroyed) return;
      const item = pageAt(p).items?.find((it) => it.id === itemId);
      if (!item) return;
      item.photo = { ...newPhoto(id), mode: item.photo?.mode ?? 'fill' };
      redraw(p);
      buildPanel();
      commit();
    } catch (err) {
      toast((err as Error).message || 'Couldn’t add that photo.', 'error');
    } finally {
      if (v) v.busy.hidden = true;
    }
  }

  function addControls(page: Page): HTMLDivElement {
    if (tabbed) {
      // The page's own photo slot is filled before a second photo gets a box.
      const slotEmpty = photoCapable(selected) && !page.photo;
      const nextPlace = page.photoLayout && page.items?.find((it) => it.kind === 'photo' && !it.photo && !it.parked);
      const photo = h('button', { class: 'btn secondary sm', type: 'button', 'data-testid': 'add-item-photo', 'data-tour': slotEmpty ? 'photo' : null, onClick: () => (slotEmpty ? openPicker(selected) : nextPlace ? openPicker(selected, nextPlace.id) : addItem('photo')) }, 'Add photo');
      const text = h('button', { class: 'btn secondary sm', type: 'button', 'data-testid': 'add-item-text', onClick: () => addItem('text') }, 'Add text');
      return h('div', { class: 'row', 'data-tour': 'add-box' }, photo, text);
    }
    const group = h(
      'div',
      { class: 'group', 'data-tour': 'add-box' },
      h(
        'div',
        { class: 'row' },
        h('button', { class: 'btn secondary sm', type: 'button', 'data-testid': 'add-item-text', onClick: () => addItem('text') }, icon('plus', 18), h('span', { text: 'New text box' })),
        h('button', { class: 'btn secondary sm', type: 'button', 'data-testid': 'add-item-photo', onClick: () => addItem('photo') }, icon('imagePlus', 18), h('span', { text: 'New photo box' })),
        helpTip('Added boxes', 'Tap an added box on the page to move or change it.'),
      ),
    );
    return group;
  }

  /**
   * In the tabs layout a control has its name above it; the other layout names it in the tool row.
   * [help] goes behind a "?" beside the name, so reading it never moves the tools (#252).
   */
  function titled(title: string, el: HTMLElement, help?: string | (() => string)): HTMLElement {
    if (!tabbed && !help) return el;
    const name = h('p', { class: 'field-label', text: title });
    return h('div', { class: 'titled' }, help ? h('div', { class: 'label-row' }, name, helpTip(title, help)) : name, el);
  }

  /** A list of fonts, or in the tabs layout a button for each, set in its own font. `onPick` says whether it was kept. */
  function fontPicker(value: FontId, testid: string, onPick: (id: FontId) => boolean): HTMLElement {
    if (tabbed) {
      const btns = FONT_IDS.map((id) => {
        const b = h('button', { class: 'chip', type: 'button', 'data-font': id, 'aria-pressed': String(id === value), text: FONTS[id].label });
        b.style.fontFamily = `'${FONTS[id].family}', sans-serif`;
        b.addEventListener('click', () => {
          if (onPick(id)) for (const o of btns) o.setAttribute('aria-pressed', String(o === b));
        });
        return b;
      });
      return h('div', { class: 'font-grid', role: 'group', 'aria-label': 'Font', 'data-testid': testid }, ...btns);
    }
    const sel = h('select', { class: 'field style-font', 'aria-label': 'Font', 'data-testid': testid }) as HTMLSelectElement;
    for (const id of FONT_IDS) sel.appendChild(h('option', { value: id, text: FONTS[id].label }));
    sel.value = value;
    sel.addEventListener('change', () => {
      if (onPick(sel.value as FontId)) value = sel.value as FontId;
      else sel.value = value;
    });
    return sel;
  }

  /** The panel for one added box: its words or photo, and one tool row (#122). */
  function itemView(item: PageItem): void {
    const isText = item.kind === 'text';
    viewHead(isText ? 'Text box' : 'Photo box', pageTitle(selected), deselectItem);
    const changed = () => {
      redraw(selected);
      views.forEach((v) => syncFrame(v));
    };
    const tools: Tool[] = isText
      ? [
          { id: 'type', label: 'Type', icon: 'text' },
          { id: 'font', label: 'Font', icon: 'font' },
          { id: 'colour', label: 'Colour', icon: 'palette' },
          { id: 'position', label: 'Position', icon: 'move' },
        ]
      : [
          { id: 'photo', label: 'Photo', icon: 'image' },
          { id: 'position', label: 'Position', icon: 'move' },
        ];
    const on = tools.some((t) => t.id === tool) ? tool : tools[0]!.id;
    const shows = (id: string) => (tabbed ? tools.some((t) => t.id === id) : id === on);
    const body = h('div', { class: 'group' });
    panel.appendChild(body);

    if (isText) {
      const area = h('textarea', { class: 'field', id: 'ctl-item-text', rows: 2, maxlength: TEXT_LIMITS.full, placeholder: 'Your text…', 'aria-label': 'Added text' });
      area.value = item.text ?? '';
      area.addEventListener('input', () => {
        const clean = printableOnly(area.value);
        if (clean.text !== area.value) {
          area.value = clean.text;
          toast(CHARSET_NOTE);
        }
        item.text = area.value;
        redraw(selected);
        commit(`item-text:${item.id}`);
      });
      body.appendChild(area);
    }

    if (shows('type')) {
      const sizes = segmented({
        label: 'Text size',
        options: [
          { value: 'small', label: 'Small' },
          { value: 'medium', label: 'Medium' },
          { value: 'large', label: 'Large' },
        ],
        value: item.size ?? 'medium',
        onChange: (val) => {
          item.size = val as TextSize;
          sizes.setValue(val);
          changed();
          commit();
        },
      });
      const align = segmented({
        label: 'Alignment',
        options: [
          { value: 'left', label: 'Left' },
          { value: 'center', label: 'Centre' },
          { value: 'right', label: 'Right' },
        ],
        value: item.align ?? 'center',
        onChange: (val) => {
          item.align = val as BlockAlign;
          align.setValue(val);
          changed();
          commit();
        },
      });
      body.append(titled('Size', sizes), titled('Align', align));
    }
    if (shows('font')) {
      const fonts = fontPicker(item.font ?? DEFAULT_FONT, 'item-font', (id) => {
        if (id === DEFAULT_FONT) delete item.font;
        else item.font = id;
        changed();
        commit();
        return true;
      });
      body.appendChild(titled('Font', fonts));
    }
    if (shows('colour')) {
      const swatches = h('div', { class: 'swatches', role: 'radiogroup', 'aria-label': 'Text colour' });
      const paint = () =>
        swatches.querySelectorAll<HTMLButtonElement>('.swatch').forEach((b) => b.setAttribute('aria-checked', String(b.dataset.v === (item.color ?? 'ink'))));
      for (const id of ITEM_COLOR_IDS) {
        const b = h('button', { class: 'swatch', type: 'button', role: 'radio', 'data-v': id, title: ITEM_COLORS[id].label, 'aria-label': ITEM_COLORS[id].label });
        b.style.background = ITEM_COLORS[id].hex;
        b.addEventListener('click', () => {
          if (id === 'ink') delete item.color;
          else item.color = id as ItemColor;
          paint();
          changed();
          commit();
        });
        swatches.appendChild(b);
      }
      paint();
      body.appendChild(titled('Colour', swatches));
    }
    if (shows('photo')) {
      const has = Boolean(item.photo);
      body.appendChild(h('div', { class: 'row' }, h('button', { class: 'btn secondary sm', type: 'button', onClick: () => openPicker(selected, item.id) }, icon('imagePlus', 18), h('span', { text: has ? 'Replace photo' : 'Choose photo' }))));
      if (item.photo) {
        const photo = item.photo;
        const mode = segmented({
          label: 'Photo sizing',
          options: [
            { value: 'fill', label: 'Fill' },
            { value: 'fit', label: 'Fit' },
          ],
          value: photo.mode,
          onChange: (val) => {
            photo.mode = val as Photo['mode'];
            photo.panX = 0;
            photo.panY = 0;
            mode.setValue(val);
            changed();
            commit();
          },
        });
        const zoom = slider({
          id: 'ctl-item-zoom',
          label: 'Zoom',
          min: PHOTO.zoomMin,
          max: PHOTO.zoomMax,
          step: 0.01,
          value: photo.zoom,
          format: (x) => `${x.toFixed(2)}×`,
          onInput: (x) => {
            photo.zoom = x;
            clampItemPhoto(item);
            redraw(selected);
          },
          onChange: () => commit(),
        });
        body.append(mode, zoom);
      }
    }
    if (shows('position')) {
      const { widthMm: W, heightMm: H } = size();
      const names: Partial<Record<ItemSlot, string>> = { full: 'Full', top: 'Top', bottom: 'Bottom', left: 'Left', right: 'Right' };
      const position = segmented({
        label: 'Position',
        small: true,
        options: [{ value: 'free', label: 'Free' }, ...ITEM_SLOTS.map((v) => ({ value: v, label: names[v]! }))],
        value: item.slot ?? 'free',
        onChange: (val) => {
          position.setValue(val);
          if (val === 'free') delete item.slot;
          else {
            const slot = val as ItemSlot;
            Object.assign(item, slotFrac(slot, W, H));
            item.slot = slot;
          }
          clampItemPhoto(item);
          changed();
          commit();
        },
      });
      position.classList.add('wrap');
      const bound = segmented({
        label: 'Keep inside the page',
        small: true,
        options: [
          { value: 'inside', label: 'Inside the page' },
          { value: 'past', label: 'Can go past the edge' },
        ],
        value: item.unbound ? 'past' : 'inside',
        onChange: (val) => {
          bound.setValue(val);
          if (val === 'past') item.unbound = true;
          else {
            delete item.unbound;
            Object.assign(item, fitInside(item));
            delete item.slot;
            clampItemPhoto(item);
          }
          changed();
          commit();
        },
      });
      const rotate = h(
        'div',
        { class: 'row rot-row' },
        h('span', { class: 'slider-label', text: 'Rotate' }),
        fab('rotR', 'Rotate 90°', () => {
          item.rotation = nextRotation(item.rotation);
          clampItemPhoto(item);
          changed();
          commit();
        }, 'icon-btn ink'),
      );
      body.append(titled('Place the box', position, 'Drag the box on the page to place it freely, or drag its corner to resize.'), bound, rotate);
    }
    if (tabbed) body.appendChild(h('div', { class: 'row' }, h('button', { class: 'btn secondary sm', type: 'button', 'aria-label': 'Delete this item', onClick: removeItem }, 'Delete box')));
    toolRow(tools, on, { label: 'Delete', icon: 'trash', aria: 'Delete this item', onClick: removeItem });
  }

  // ------------------------------------------------------------ selection
  function select(p: number, rebuild = true): void {
    const prev = selected;
    if (p !== prev) {
      selItem = null;
      if (!(tabbed && view === 'background')) view = 'page';
      tool = '';
    }
    selected = p;
    history.breakMerge();
    const si = spreads[spreadIdx]?.includes(p) ? spreadIdx : spreadFor(p);
    if (si !== spreadIdx) {
      spreadIdx = si;
      buildSpread();
      syncStrip();
    } else {
      views.forEach((v) => {
        if (v.p === prev || v.p === p) redraw(v.p);
      });
    }
    stageHint.textContent = hintFor();
    if (rebuild) buildPanel();
    if (zoomed) scrollToSelected();
  }

  // ------------------------------------------------------------ swipe to turn
  // Touch and pen only: a horizontal swipe on the stage turns to the next or
  // previous spread with a page-turn (the old spread folds away around its
  // spine edge). Page views run first (they are inside the stage) and set
  // swipe.blocked when the finger lands on a photo they will move.
  const swipe = { id: -1, x: 0, y: 0, blocked: false, multi: false };
  stage.addEventListener('pointerdown', (e) => {
    if (e.pointerType === 'mouse') return;
    if (swipe.id !== -1) {
      swipe.multi = true;
      return;
    }
    Object.assign(swipe, { id: e.pointerId, x: e.clientX, y: e.clientY, multi: false });
  });
  const endSwipe = (e: PointerEvent, cancelled: boolean): void => {
    if (e.pointerId !== swipe.id) return;
    const ok = !cancelled && !swipe.blocked && !swipe.multi && !zoomed;
    Object.assign(swipe, { id: -1, blocked: false, multi: false });
    if (!ok) return;
    const dx = e.clientX - swipe.x;
    const dy = e.clientY - swipe.y;
    if (Math.abs(dx) < 56 || Math.abs(dx) < Math.abs(dy) * 1.5) return;
    turnTo(spreadIdx + (dx < 0 ? 1 : -1));
  };
  stage.addEventListener('pointerup', (e) => endSwipe(e, false));
  stage.addEventListener('pointercancel', (e) => endSwipe(e, true));

  /** A page copy for the turning leaf (canvases are drawn already; copy the pixels). */
  function copyCanvas(src: HTMLCanvasElement): HTMLCanvasElement {
    const c = document.createElement('canvas');
    c.width = src.width;
    c.height = src.height;
    c.style.cssText = 'display:block;width:100%;height:100%';
    c.getContext('2d')?.drawImage(src, 0, 0);
    return c;
  }

  function turnTo(i: number): void {
    if (i < 0 || i >= spreads.length || i === spreadIdx) return;
    const dir = i > spreadIdx ? 1 : -1;
    // Zoomed in, a cover stands somewhere else than the pages it opens to, so only two full spreads turn.
    const turns = !reducedMotion() && (!zoomed || (views.length === 2 && spreads[i]!.length === 2));
    const old = turns ? views.map((v) => ({ p: v.p, canvas: copyCanvas(v.canvas) })) : null;
    goSpread(i);
    if (old) flipLeaf(old, dir);
  }

  const onLeft = (v: { p: number }): boolean => v.p % 2 === 0; // the front cover is a right page, the back cover a left one
  let endFlip: (() => void) | null = null;

  /** The leaf turns about the spine in 0.8s (Penpot: page-turn animation). A cover opens and closes the book, which stays centred. */
  function flipLeaf(old: { p: number; canvas: HTMLCanvasElement }[], dir: number): void {
    endFlip?.();
    const fwd = dir > 0;
    const spread = views;
    const lifted = old.find((v) => onLeft(v) !== fwd); // the old page on the leaf's front
    const landing = spread.find((v) => onLeft(v) === fwd); // the new page on its back
    if (!lifted || !landing) return;
    const resting = old.find((v) => onLeft(v) === fwd); // covered when the leaf lands
    const pw = landing.wrap.offsetWidth;
    const { offsetTop: top, offsetHeight: ph } = landing.wrap;
    const spine = landing.wrap.offsetLeft + (fwd ? pw : 0);
    const box = (left: boolean) => `left:${spine - (left ? pw : 0)}px;top:${top}px;width:${pw}px;height:${ph}px;`;
    const face = (c: HTMLCanvasElement, cls: string) => h('div', { class: `lf-face ${cls}` }, c);
    const backCanvas = copyCanvas(landing.canvas);
    const leaf = h('div', { class: 'lf-leaf', style: `${box(!fwd)}transform-origin:${fwd ? 'left' : 'right'} center;` }, face(lifted.canvas, 'front'), face(backCanvas, 'back'));
    const stay = resting ? h('div', { class: 'lf-stay', style: box(fwd) }, face(resting.canvas, 'st')) : null;
    if (!stay) landing.wrap.style.opacity = '0'; // nothing lies there until the leaf lands
    spreadEl.classList.add('flipping');
    spreadEl.style.perspectiveOrigin = `${spine}px 50%`;
    spreadEl.append(...(stay ? [stay] : []), leaf);
    // How far the middle of what is shown lies from the spine; the book slides from the old place to the new one.
    const middle = (shown: { p: number }[]): number => (shown.length === 2 ? 0 : onLeft(shown[0]!) ? -pw / 2 : pw / 2);
    const shift = middle(spread) - middle(old);
    const slide = shift ? spreadEl.animate([{ transform: `translateX(${shift}px)` }, { transform: 'none' }], { duration: 800, easing: 'cubic-bezier(0.45, 0.05, 0.25, 1)' }) : null;
    // Pixels of the new page may land a moment after the build; refresh the back face mid-turn.
    const refresh = setTimeout(() => backCanvas.getContext('2d')?.drawImage(landing.canvas, 0, 0), 300);
    requestAnimationFrame(() => requestAnimationFrame(() => (leaf.style.transform = `rotateY(${fwd ? -180 : 180}deg)`)));
    const end = (): void => {
      clearTimeout(refresh);
      clearTimeout(done);
      slide?.cancel();
      stay?.remove();
      leaf.remove();
      landing.wrap.style.opacity = '';
      spreadEl.classList.remove('flipping');
      spreadEl.style.perspectiveOrigin = '';
      endFlip = null;
    };
    const done = setTimeout(end, 840);
    endFlip = end;
  }

  function goSpread(i: number): void {
    selItem = null;
    if (!(tabbed && view === 'background')) view = 'page';
    tool = '';
    spreadIdx = i;
    const pages = spreads[i]!;
    selected = pages.find((p) => photoCapable(p)) || pages[0]!;
    history.breakMerge();
    buildSpread();
    buildPanel();
    syncStrip();
    if (zoomed) scrollToSelected();
  }

  // ------------------------------------------------------------ panel
  // One view at a time (#122): the page, or the thing tapped on it (its photo,
  // its words or a box), or the background and whole-zine settings.
  function pageTitle(p: number): string {
    return p === zine.pageCount ? 'Back cover' : pageLabel(p);
  }

  /** The words this page holds, if any. */
  function wordsField(p: number): TextField | null {
    const role = pageRole(zine, p);
    const page = pageAt(p);
    if (role === 'cover') return 'title';
    if (role === 'text') return page.textMode === 'caption' ? 'caption' : page.textMode === 'full' ? 'body' : null;
    if (role === 'back') return page.backMode === 'text' ? 'backText' : null;
    return null;
  }

  const WORDS: Record<TextField, string> = { title: 'Cover title', caption: 'Caption', body: 'Page text', backText: 'Back cover line' };

  function setView(next: PanelView, nextTool = ''): void {
    if (phoneLayout()) setPanelOpen(true);
    view = next;
    tool = nextTool;
    selItem = null;
    buildPanel();
    views.forEach((v) => syncFrame(v));
    panel.scrollTop = 0;
  }

  /** The heading of a view that sits below the page view, with the way back. */
  function viewHead(title: string, sub: string, onBack: () => void): void {
    if (tabbed) return; // the tabs are the way back
    panel.appendChild(
      h(
        'div',
        { class: 'panel-head sub-head' },
        h('button', { class: 'panel-back', type: 'button', 'aria-label': 'Back to page settings', 'data-testid': 'panel-back', onClick: onBack }, icon('back', 18)),
        h('h2', { text: title }),
        h('span', { class: 'panel-sub', text: sub }),
        h('button', { class: 'link-btn panel-done', type: 'button', text: 'Done', onClick: onBack }),
      ),
    );
  }

  /**
   * The bottom row. In a view it switches between groups of controls (plus an
   * optional action); on the page view each button opens another view.
   */
  function toolRow(tools: Tool[], current: string, action?: { label: string; icon: string; aria: string; onClick: () => void }): void {
    if (tabbed) return; // everything is shown at once
    const row = h('div', { class: 'tool-row', role: 'toolbar', 'aria-label': 'Tools' });
    for (const t of tools) {
      const b = h('button', { class: 'tool', type: 'button', 'data-tool': t.id }, icon(t.icon, 20), h('span', { text: t.label }));
      if (t.open) b.dataset.testid = `open-${t.open}`;
      else b.setAttribute('aria-pressed', String(t.id === current));
      b.addEventListener('click', () => {
        if (t.open) {
          setView(t.open);
          panel.querySelector<HTMLElement>('.panel-back')?.focus({ preventScroll: true });
        } else {
          tool = t.id;
          buildPanel();
          panel.querySelector<HTMLElement>(`[data-tool="${t.id}"]`)?.focus({ preventScroll: true });
        }
      });
      row.appendChild(b);
    }
    if (action) row.appendChild(h('button', { class: 'tool', type: 'button', 'aria-label': action.aria, onClick: action.onClick }, icon(action.icon, 20), h('span', { text: action.label })));
    panel.appendChild(row);
  }

  /** A row that opens another view, showing what is set there now. */
  function navRow(label: string, value: string, testid: string, onClick: () => void): HTMLButtonElement {
    return h('button', { class: 'nav-row', type: 'button', 'data-testid': testid, onClick }, h('span', { class: 'nav-label', text: label }), h('span', { class: 'nav-value', text: value }), icon('next', 16));
  }

  const phoneLayout = (): boolean => window.matchMedia('(max-width: 759.98px)').matches;
  const panelHandle = h('button', { class: 'panel-handle', type: 'button', 'aria-label': 'Show or hide page tools', 'aria-expanded': 'true' });
  panelHandle.addEventListener('click', () => setPanelOpen(panel.classList.contains('collapsed')));
  /** Phones: the tools sit in a bottom sheet that tucks away so the book gets the room (Penpot: phone, tools collapsed). */
  function setPanelOpen(open: boolean): void {
    panel.classList.toggle('collapsed', !open);
    panelHandle.setAttribute('aria-expanded', String(open));
    if (views.length) requestAnimationFrame(() => sizeSpread());
  }

  function buildPanel(): void {
    hideHelp();
    panel.textContent = '';
    panelPage = pageAt(selected);
    panel.appendChild(tabbed ? tabRow() : panelHandle);
    refs = {};
    const p = selected;
    const role = pageRole(zine, p);
    const item = selectedItem(p);
    if (view === 'photo' && !photoCapable(p)) view = 'page';
    if (view === 'text' && !wordsField(p)) view = 'page';
    if (tabbed && !['background', 'zine'].includes(view)) tabbedPage(role, item);
    else if (item) itemView(item);
    else if (view === 'photo') photoView(pageAt(p));
    else if (view === 'text') textView(pageAt(p));
    else if (view === 'background') backgroundView(pageAt(p));
    else if (view === 'zine') zineView(role);
    else pageView(role);
    const v = views.find((x) => x.p === p);
    if (v) draw(v);
    syncToolbar();
    syncFilm();
  }

  // ------------------------------------------------------------ the panel as tabs (D22)
  /** Page, Background and Whole zine; on phones also the button that tucks the tools away. */
  function tabRow(): HTMLDivElement {
    const row = h('div', { class: 'panel-tabs', role: 'group', 'aria-label': 'Settings for' });
    const tabs: Array<[PanelView, string]> = [
      ['page', 'Page'],
      ['background', 'Background'],
      ['zine', 'Whole zine'],
    ];
    const current = view === 'background' || view === 'zine' ? view : 'page';
    for (const [id, label] of tabs) {
      const b = h('button', { class: 'panel-tab', type: 'button', 'aria-pressed': String(id === current), 'data-testid': `open-${id}`, text: label });
      b.addEventListener('click', () => {
        setView(id);
        panel.querySelector<HTMLElement>(`[data-testid="open-${id}"]`)?.focus({ preventScroll: true });
      });
      row.appendChild(b);
    }
    if (!panelHandle.firstChild) panelHandle.appendChild(icon('next', 20));
    row.appendChild(panelHandle);
    return row;
  }

  /** The part of the page whose tools are open: what was tapped, or else the first thing on the page. */
  function shownPart(): 'photo' | 'text' | 'item' | null {
    if (view === 'background' || view === 'zine') return null;
    if (selectedItem(selected)) return 'item';
    const words = Boolean(wordsField(selected));
    if (view === 'text' && words) return 'text';
    return photoCapable(selected) ? 'photo' : words ? 'text' : null;
  }

  function tabbedPage(role: PageRole, item: PageItem | null): void {
    const page = pageAt(selected);
    const part = shownPart();
    const [title, sub] = pageHeading(role);
    const head = h('div', { class: 'panel-head' }, h('h2', { text: title }), h('span', { class: 'panel-sub', text: sub }));
    if (hasSides(role)) head.appendChild(h('button', { class: 'btn secondary sm', type: 'button', onClick: () => swapSides(true) }, 'Swap sides'));
    panel.appendChild(head);
    if (selected === zine.pageCount) panel.appendChild(titled('This page holds', backKindControls(role)));
    else if (selected > 1) panel.appendChild(pageStyleControls());
    if (role === 'text') panel.appendChild(textControls(page));
    else if (role === 'back') panel.appendChild(backControls(page));

    const chips = h('div', { class: 'chips', role: 'group', 'aria-label': 'On this page' });
    const chip = (id: string, label: string, on: boolean, pick: () => void) => {
      const b = h('button', { class: 'chip', type: 'button', 'aria-pressed': String(on), 'data-testid': id, text: label });
      b.addEventListener('click', () => {
        const scroll = panel.scrollTop;
        pick();
        panel.scrollTop = scroll;
        panel.querySelector<HTMLElement>(`[data-testid="${id}"]`)?.focus({ preventScroll: true });
      });
      chips.appendChild(b);
    };
    const field = wordsField(selected);
    if (photoCapable(selected)) chip('open-photo', 'Photo', part === 'photo', () => setView('photo'));
    if (field) chip('open-text', field === 'title' ? 'Title' : 'Text', part === 'text', () => setView('text'));
    const many = (kind: PageItem['kind']) => (page.items ?? []).filter((it) => it.kind === kind && !it.parked);
    for (const it of page.items ?? []) {
      if (it.parked) continue;
      const same = many(it.kind);
      const name = it.kind === 'text' ? 'Text box' : 'Photo box';
      chip(`item-${it.id}`, same.length > 1 ? `${name} ${same.indexOf(it) + 1}` : name, item === it, () => tapItem(selected, it.id, false));
    }
    const blank = chips.children.length ? null : h('p', { class: 'note', text: 'This page is blank.' });
    panel.appendChild(h('div', { class: 'group' }, h('p', { class: 'field-label', text: 'On this page' }), blank ?? chips, addControls(page)));

    if (item) itemView(item);
    else if (part === 'photo') {
      if (page.photo) photoView(page);
      else panel.appendChild(h('p', { class: 'note', text: 'Tap the empty slot or drop a photo on the page.' }));
      if (!page.photoLayout) panel.appendChild(bleedControls(role === 'cover'));
      if (imageIdsOf(zine).length) panel.appendChild(titled('Photos in this zine', film));
    } else if (part === 'text') panel.appendChild(titled(WORDS[field!], wordsGroup(page, true)));
  }

  function pageHeading(role: PageRole): readonly [string, string] {
    const p = selected;
    const titles = {
      cover: ['Front cover', 'Page 1 · photo and title'],
      photo: [`Page ${p}`, 'Photo page'],
      text: [`Page ${p}`, 'Text page'],
      back: ['Back cover', `Page ${p} · blank or a short line`],
    } as const;
    return p === zine.pageCount && role === 'photo' ? ['Back cover', `Page ${p} · photo page`] : titles[role];
  }

  function pageView(role: PageRole): void {
    const p = selected;
    const page = pageAt(p);
    const [headTitle, headSub] = pageHeading(role);
    panel.appendChild(h('div', { class: 'panel-head' }, h('h2', { text: headTitle }), h('span', { class: 'panel-sub', text: headSub })));
    if (p === zine.pageCount) panel.appendChild(backKindControls(role));
    else if (p > 1) panel.appendChild(pageStyleControls());
    if (role === 'cover') panel.appendChild(wordsGroup(page, false));
    if (photoCapable(p)) panel.append(photoRow(page), page.photoLayout ? '' : bleedControls(role === 'cover'));
    else if (role === 'text') panel.appendChild(textControls(page));
    else panel.appendChild(backControls(page));
    panel.appendChild(addControls(page));
    const open: Tool[] = [];
    if (photoCapable(p) && page.photo) open.push({ id: 'photo', label: 'Photo', icon: 'crop', open: 'photo' });
    const field = wordsField(p);
    if (field) open.push({ id: 'text', label: field === 'title' ? 'Title style' : 'Text style', icon: 'font', open: 'text' });
    open.push({ id: 'background', label: 'Background', icon: 'grid', open: 'background' });
    open.push({ id: 'zine', label: 'Whole zine', icon: 'book', open: 'zine' });
    toolRow(open, '');
  }

  /** The back cover has no facing page, so there is nothing to swap there. */
  const hasSides = (role: PageRole): boolean => (role === 'photo' || role === 'text') && selected !== zine.pageCount;

  function photoRow(page: Page): HTMLDivElement {
    const add = h('button', { class: 'btn secondary sm', type: 'button', onClick: () => openPicker(selected) }, icon('imagePlus', 18), h('span', { text: page.photo ? 'Replace photo' : 'Add photo' }));
    // The tour lights the button itself, not the whole row.
    add.dataset.tour = 'photo';
    return h('div', { class: 'row' }, add);
  }

  /** The ready-made styles for an inner page, each drawn as a small page (#250). */
  function pageStyleControls(): HTMLElement {
    const now = pageStyleOf(zine, selected);
    const grid = h('div', { class: 'page-styles', role: 'group', 'aria-label': 'Page style', 'data-testid': 'page-style', 'data-tour': 'page-kind' });
    for (const id of PAGE_STYLES) {
      const b = h('button', { class: 'page-style', type: 'button', 'aria-pressed': String(id === now), 'data-testid': `style-${id}` }, h('span', { class: 'ps-pic', html: pageStylePicture(id) }), h('span', { text: STYLE_NAMES[id] }));
      b.addEventListener('click', () => pickStyle(id));
      grid.appendChild(b);
    }
    return titled('Page style', grid, 'Pick a style and fill its places with photos or words. Photos that don’t fit a smaller style come back when you pick a bigger one. Across both puts one photo over two pages; keep faces away from the fold.');
  }

  function pickStyle(id: PageStyle): void {
    const next = setPageStyle(zine, selected, id);
    if (next === zine) return;
    const scroll = panel.scrollTop;
    zine = next;
    selItem = null;
    if (view === 'photo' || view === 'text') view = 'page';
    buildSpread();
    buildPanel();
    panel.scrollTop = scroll;
    panel.querySelector<HTMLElement>(`[data-testid="style-${id}"]`)?.focus({ preventScroll: true });
    const left = spreadLeft(zine, selected);
    markThumb(left);
    markThumb(left + 1);
    commit();
  }

  /** Photo or back cover, for the last page. */
  function backKindControls(role: PageRole): HTMLDivElement {
    const seg = segmented({
      label: 'This page holds',
      options: [
        { value: 'photo', label: 'Photo' },
        { value: 'back', label: 'Back cover' },
      ],
      value: role,
      onChange: (val) => {
        if (val === role) return;
        zine = setPageKind(zine, selected, val === 'photo' ? 'photo' : 'text');
        buildSpread();
        buildPanel();
        markThumb(selected);
        commit();
        panel.querySelector<HTMLElement>(`.seg-opt[data-v="${val}"]`)?.focus();
      },
    });
    return h('div', { class: 'group', 'data-testid': 'page-kind' }, seg);
  }

  function photoView(page: Page): void {
    viewHead('Photo', pageTitle(selected), () => setView('page'));
    const has = Boolean(page.photo);
    const tools: Tool[] = [
      { id: 'crop', label: 'Crop', icon: 'crop' },
      { id: 'rotate', label: 'Rotate', icon: 'rotR' },
      { id: 'straighten', label: 'Straighten', icon: 'straighten' },
      { id: 'position', label: 'Position', icon: 'move' },
    ];
    const on = tools.some((t) => t.id === tool) ? tool : 'crop';

    const shows = (id: string) => tabbed || id === on;

    const add = h('button', { class: 'btn secondary sm', type: 'button', 'data-tour': tabbed ? 'photo' : null, onClick: () => openPicker(selected) }, icon('imagePlus', 18), h('span', { text: has ? 'Replace photo' : 'Add photo' }));
    const topRow = h('div', { class: 'row' }, add);
    if (has) {
      const reset = h('button', { class: 'link-btn reset-photo', type: 'button' }, 'Reset');
      reset.addEventListener('click', () => {
        if (!page.photo) return;
        Object.assign(page.photo, { zoom: 1, quarter: 0, fine: 0, panX: 0, panY: 0 });
        buildPanel();
        redraw(selected);
        commit();
      });
      topRow.append(tabbed ? h('button', { class: 'btn secondary sm', type: 'button', 'aria-label': 'Remove photo', onClick: removePhoto }, 'Remove') : fab('trash', 'Remove photo', removePhoto, 'icon-btn ink'), reset);
    }

    const ph = page.photo || newPhoto('');
    const fs = h('fieldset', { class: 'controls', disabled: !has }, h('legend', { class: 'sr-only', text: 'Photo adjustments' }));
    if (shows('crop')) {
      if (!pageFullBleed(zine, selected) || page.photoLayout) {
        const mode = segmented({
          label: 'Photo sizing',
          options: [
            { value: 'fill', label: 'Fill' },
            { value: 'fit', label: 'Fit' },
          ],
          value: ph.mode,
          onChange: (val) => {
            if (!page.photo) return;
            page.photo.mode = val as Photo['mode'];
            page.photo.panX = 0;
            page.photo.panY = 0;
            mode.setValue(val);
            redraw(selected);
            commit();
          },
        });
        fs.append(titled('Photo sizing', mode, 'Fill covers the slot; drag the photo to choose the crop. Fit shows the whole photo with a paper border.'));
      }
      const zoom = slider({
        id: 'ctl-zoom',
        label: 'Zoom',
        min: PHOTO.zoomMin,
        max: PHOTO.zoomMax,
        step: 0.01,
        value: ph.zoom,
        format: (x) => `${x.toFixed(2)}×`,
        onInput: (x) => {
          if (!page.photo) return;
          page.photo.zoom = x;
          clampPhoto(selected, page.photo);
          redrawPhoto(selected);
        },
        onChange: () => commit(),
      });
      refs.zoom = zoom;
      fs.appendChild(zoom);
    }
    if (shows('rotate')) {
      const quarter = (dir: number) => {
        if (!page.photo) return;
        page.photo.quarter = (page.photo.quarter + dir + 4) % 4;
        clampPhoto(selected, page.photo);
        redrawPhoto(selected);
        commit();
      };
      fs.appendChild(
        h('div', { class: 'row rot-row' }, h('span', { class: 'slider-label', text: 'Rotate' }), fab('rotL', 'Rotate left 90°', () => quarter(-1), 'icon-btn ink'), fab('rotR', 'Rotate right 90°', () => quarter(1), 'icon-btn ink')),
      );
    }
    if (shows('straighten')) {
      fs.appendChild(
        slider({
          id: 'ctl-rot',
          label: 'Straighten',
          min: PHOTO.fineRotateMin,
          max: PHOTO.fineRotateMax,
          step: 0.5,
          value: ph.fine,
          format: (x) => `${x > 0 ? '+' : ''}${x}°`,
          onInput: (x) => {
            if (!page.photo) return;
            page.photo.fine = x;
            clampPhoto(selected, page.photo);
            redrawPhoto(selected);
          },
          onChange: () => commit(),
        }),
      );
    }
    if (shows('position')) {
      // Exact position on a 0 to 100 scale (50 is centred).
      const limits = () => {
        const src = page.photo ? peekPreview(page.photo.imageId) : null;
        return src && page.photo ? panLimitFractions(slotFor(selected), page.photo, src.w, src.h) : null;
      };
      const scaleOf = (pan: number, lim: number) => (lim > 1e-6 ? Math.round(clamp(50 + (pan / lim) * 50, 0, 100)) : 50);
      const posSlider = (id: string, label: string, axis: 'x' | 'y') =>
        slider({
          id,
          label,
          min: 0,
          max: 100,
          step: 1,
          value: 50,
          format: (v) => String(v),
          onInput: (v) => {
            const L = limits();
            if (!L || !page.photo) return;
            const pan = ((v - 50) / 50) * (axis === 'x' ? L.x : L.y);
            if (axis === 'x') page.photo.panX = pan;
            else page.photo.panY = pan;
            clampPhoto(selected, page.photo);
            redrawPhoto(selected);
          },
          onChange: () => commit(),
        });
      const posX = posSlider('ctl-posx', 'Left to right', 'x');
      const posY = posSlider('ctl-posy', 'Top to bottom', 'y');
      refs.pos = () => {
        const L = limits();
        const cur = page.photo;
        if (!L || !cur) return;
        posX.setValue(scaleOf(cur.panX, L.x));
        posY.setValue(scaleOf(cur.panY, L.y));
      };
      refs.pos();
      const exact = titled('Move the photo', h('div', {}, posX, posY), '50 is centred; 0 and 100 are the edges of how far the photo can move at this zoom.');
      fs.appendChild(tabbed ? h('details', { class: 'exact' }, h('summary', { text: 'Exact position' }), exact) : exact);
    }
    const dpi = h('p', { class: 'dpi-line' });
    refs.dpi = dpi;
    panel.append(topRow, fs, h('div', { class: 'label-row', hidden: !has }, dpi, helpTip('Print quality', () => dpiHelp)));
    toolRow(tools, on);
  }

  /** Full-bleed: photos run edge to edge with no margin. Applies to every photo page and the cover. */
  function bleedControls(isCover: boolean): HTMLDivElement {
    const on = pageFullBleed(zine, selected);
    const wrap = h('div', { class: 'group', 'data-tour': 'full-bleed' });
    const seg = segmented({
      label: 'Photo frame',
      options: [
        { value: 'margin', label: 'With margins' },
        { value: 'bleed', label: 'Full page' },
      ],
      value: on ? 'bleed' : 'margin',
      onChange: (val) => {
        zine = setPageBleed(zine, selected, val === 'bleed');
        buildSpread();
        buildPanel();
        views.forEach((v) => markThumb(v.p));
        commit();
        panel.querySelector<HTMLElement>(`.seg-opt[data-v="${val}"]`)?.focus();
      },
    });
    wrap.appendChild(titled('Photo reaches', seg, bleedHelp));
    const all = h(
      'button',
      {
        class: 'link-btn',
        type: 'button',
        'data-testid': 'bleed-all',
        onClick: () => reachEveryPage(on),
      },
      on ? 'Use full page on every page' : 'Use margins on every page',
    );
    wrap.appendChild(h('div', { class: 'row' }, all));
    if (on && isCover) wrap.append(...titleOnPhotoControls());
    return wrap;
  }

  const bleedHelp = (): string => {
    const slot = slotFor(selected);
    const good = pixelsFor(slot.w, slot.h, PRINT.goodDpi);
    const low = pixelsFor(slot.w, slot.h, PRINT.lowDpi);
    return (
      'Full page covers the page edge to edge. For a clean print, use borderless printing or a print shop: most home printers leave a thin white edge. ' +
      `For a sharp print ${isSpanSpread(zine, selected) ? 'across both pages' : 'on this page'}, use a photo of at least ${good.w} × ${good.h} pixels (${PRINT.goodDpi} DPI). Below ${low.w} × ${low.h} it will look noticeably soft.`
    );
  };

  /** How a cover title sits on a full-page photo: its style, and black or white when it is written straight on the photo (#249). */
  function titleOnPhotoControls(): HTMLElement[] {
    const style = segmented({
      label: 'Title over the photo',
      small: true,
      options: [
        { value: 'label', label: 'Label' },
        { value: 'outline', label: 'Outline' },
        { value: 'white', label: 'Solid' },
        { value: 'none', label: 'None' },
      ],
      value: titleStyleOf(zine),
      onChange: (val) => {
        style.setValue(val);
        if (val === 'outline') delete zine.titleStyle;
        else zine.titleStyle = val as TitleStyle;
        ink.hidden = !onPhoto();
        redraw(1);
        commit();
      },
    });
    const onPhoto = () => titleStyleOf(zine) === 'outline' || titleStyleOf(zine) === 'white';
    const inkSeg = segmented({
      label: 'Title colour',
      small: true,
      options: [
        { value: 'auto', label: 'Auto' },
        { value: 'black', label: 'Black' },
        { value: 'white', label: 'White' },
      ],
      value: zine.titleInkFixed ? (zine.titleInk ?? 'white') : 'auto',
      onChange: (val) => {
        inkSeg.setValue(val);
        if (val === 'auto') {
          delete zine.titleInkFixed;
          inkSeen = '';
        } else {
          zine.titleInkFixed = true;
          setTitleInk(val as TitleInk);
        }
        redraw(1);
        commit();
      },
    });
    const ink = titled('Title colour', inkSeg, 'Auto looks at the photo behind the title: black on a light photo, white on a dark one. It checks again when you change or move the photo.');
    ink.hidden = !onPhoto();
    return [titled('Title over the photo', style, 'Label is dark words on white, and the easiest to read. Outline is hollow letters you see the photo through. Solid is plain letters. None hides the title.'), ink];
  }

  const setTitleInk = (ink: TitleInk): void => {
    if (ink === 'black') zine.titleInk = ink;
    else delete zine.titleInk;
  };

  /** What the automatic title colour depends on. */
  const inkSource = (): string => JSON.stringify([zine.pages[0]!.photo, pageFullBleed(zine, 1), titleStyleOf(zine), zine.paper, zine.format]);
  /** The source last looked at, so typing a title never recolours an older cover. */
  let inkSeen = inkSource();

  /** After a change to the cover photo: black words on a light photo, white on a dark one (#249). */
  function syncTitleInk(): void {
    const source = inkSource();
    if (source === inkSeen) return;
    if (zine.titleInkFixed || !pageFullBleed(zine, 1)) return void (inkSeen = source);
    const pixels = photoUnderTitle(zine, peekPreview);
    if (!pixels) return;
    inkSeen = source;
    const ink = inkOn(meanLuminance(pixels));
    if (ink === (zine.titleInk ?? 'white')) return;
    setTitleInk(ink);
    redraw(1);
  }

  /** One choice of margins or full page for every photo. */
  function reachEveryPage(bleed: boolean): void {
    zine = withFullBleed(zine, bleed);
    buildSpread();
    buildPanel();
    zine.pages.forEach((_, i) => markThumb(i + 1));
    commit();
  }

  let dpiHelp = '';
  function updateDpiLine(info: DrawInfo): void {
    const el = refs.dpi;
    if (!el) return;
    if (!info?.photo) {
      el.textContent = '';
      el.className = 'dpi-line';
      return;
    }
    const d = Math.round(info.photo.dpi);
    const st = dpiStatus(info.photo.dpi);
    el.className = `dpi-line ${st}`;
    // One short line whatever the photo, so zooming never moves the tools; the rest is in the help.
    el.textContent = `Print quality: ${{ ok: 'good', warn: 'a little soft', low: 'too low' }[st]}`;
    dpiHelp = `About ${d} DPI at this size. ${{ ok: 'That prints sharp.', warn: 'It may print a little soft. Zoom out or use a larger photo.', low: 'That is too low for a sharp print. Use a larger photo or zoom out.' }[st]}`;
  }

  /**
   * A text input whose edits are refused once the page is full, and which
   * drops characters the print font doesn't have (D13f).
   */
  function guardedText({
    id,
    multiline,
    field,
    limit,
    page,
    rows = 3,
    placeholder,
    onAccepted,
    bar = false,
  }: {
    id: string;
    multiline: boolean;
    field: TextField;
    limit: number;
    page: Page;
    rows?: number;
    placeholder: string;
    onAccepted?: (v: string, t: PageTextLayout | null) => void;
    bar?: boolean;
  }): { el: HTMLInputElement | HTMLTextAreaElement; meta: HTMLDivElement } {
    const attrs = { class: 'field', id, maxlength: limit, placeholder, autocomplete: 'off', spellcheck: 'true' };
    const el: HTMLInputElement | HTMLTextAreaElement = multiline ? h('textarea', { ...attrs, rows }) : h('input', { ...attrs, type: 'text' });
    el.value = page[field] || '';
    const counter = h('span', { class: 'counter' });
    const full = h('span', { class: 'full-note', hidden: true });
    let fullT: ReturnType<typeof setTimeout> | undefined;
    const showNote = (text: string) => {
      full.textContent = text;
      full.hidden = false;
      clearTimeout(fullT);
      fullT = setTimeout(() => (full.hidden = true), 2200);
    };
    let lastGood = el.value;
    let caret = 0;
    const showCount = () => {
      counter.textContent = `${el.value.length} / ${limit}`;
      counter.classList.toggle('near', el.value.length >= limit * 0.9);
    };
    showCount();
    el.addEventListener('beforeinput', () => {
      caret = el.selectionStart ?? el.value.length;
    });
    el.addEventListener('input', () => {
      const clean = printableOnly(el.value);
      if (clean.removed) {
        const pos = Math.max(0, (el.selectionStart ?? clean.text.length) - (el.value.length - clean.text.length));
        el.value = clean.text;
        try {
          el.setSelectionRange(pos, pos);
        } catch {
          // ignore
        }
        toast(CHARSET_NOTE);
      }
      const next = el.value.slice(0, limit);
      const nextStyle = withMarks(page.textStyle, field, rebaseMarks(lastGood, next, page.textStyle?.marks?.[field]));
      const t = pageTextLayout(zine, selected, { [field]: next, textStyle: nextStyle });
      if (t && !t.fits) {
        el.value = lastGood;
        try {
          el.setSelectionRange(caret, caret);
        } catch {
          // ignore
        }
        showNote('That’s all that fits on this page.');
        return;
      }
      if (next === lastGood) return;
      lastGood = next;
      page[field] = next;
      if (nextStyle) page.textStyle = nextStyle;
      else delete page.textStyle;
      showCount();
      onAccepted?.(next, t);
      redraw(selected);
      commit(`text:${field}:${selected}`);
    });
    el.addEventListener('blur', () => history.breakMerge());
    const style = bar ? styleBar(page, field, el, showNote) : null;
    return { el, meta: h('div', { class: 'field-meta-wrap' }, h('div', { class: 'field-meta' }, full, counter), style) };
  }

  /** Bold / italic / underline for the selection, block alignment and font. */
  function styleBar(page: Page, field: TextField, el: HTMLInputElement | HTMLTextAreaElement, showNote: (t: string) => void): HTMLDivElement {
    const setStyle = (next: Page['textStyle']): boolean => {
      const clean = cleanTextStyle(next);
      const t = pageTextLayout(zine, selected, { textStyle: clean });
      if (t && !t.fits) {
        showNote('That’s all that fits on this page.');
        return false;
      }
      if (clean) page.textStyle = clean;
      else delete page.textStyle;
      redraw(selected);
      commit();
      return true;
    };
    const labels: Record<MarkFlag, string> = { bold: 'B', italic: 'I', underline: 'U' };
    const names: Record<MarkFlag, string> = { bold: 'Bold', italic: 'Italic', underline: 'Underline' };
    const markBtns = MARK_FLAGS.map((flag) => {
      const b = h('button', { class: `chip style-btn style-${flag}`, type: 'button', 'aria-label': names[flag], title: names[flag], 'data-flag': flag, text: labels[flag] });
      // Keep the text selection when the button is pressed.
      b.addEventListener('mousedown', (e) => e.preventDefault());
      b.addEventListener('click', () => {
        const a = el.selectionStart ?? 0;
        const z = el.selectionEnd ?? a;
        const marks = toggleMark(el.value, page.textStyle?.marks?.[field], a, z, flag);
        setStyle(withMarks(page.textStyle, field, marks));
        sync();
      });
      return b;
    });
    const sync = () => {
      const a = el.selectionStart ?? 0;
      const z = el.selectionEnd ?? a;
      // Cover titles start bold, so a bold mark there means "not bold".
      markBtns.forEach((b, i) => {
        const marked = hasMark(el.value, page.textStyle?.marks?.[field], a, z, MARK_FLAGS[i]!);
        b.setAttribute('aria-pressed', String(MARK_FLAGS[i] === 'bold' && field === 'title' ? !marked : marked));
      });
    };
    el.addEventListener('select', sync);
    el.addEventListener('keyup', sync);
    el.addEventListener('mouseup', sync);
    sync();
    const usual: BlockAlign = field === 'backText' ? 'center' : 'left';
    const align = segmented({
      label: 'Alignment',
      small: true,
      options: [
        { value: 'left', label: 'Left' },
        { value: 'center', label: 'Centre' },
        { value: 'right', label: 'Right' },
        { value: 'justify', label: 'Justify' },
      ],
      value: page.textStyle?.align ?? usual,
      onChange: (val) => {
        const v = val as BlockAlign;
        if (setStyle({ ...page.textStyle, align: v === usual ? undefined : v })) align.setValue(v);
      },
    });
    const fonts = fontPicker(fontOf(page.textStyle), 'page-font', (id) => setStyle({ ...page.textStyle, font: id }));
    const group = (title: string, ...kids: HTMLElement[]) =>
      h('div', { class: 'style-group' }, h('span', { class: 'style-title', text: title }), h('div', { class: 'row' }, ...kids));
    return h('div', { class: 'style-bar' }, group('Style', ...markBtns), group('Font', fonts), h('div', { class: 'style-group wide' }, h('span', { class: 'style-title', text: 'Alignment' }), align));
  }

  /** The page's words. [styled] adds bold/italic/underline, alignment and font. */
  function wordsGroup(page: Page, styled: boolean): HTMLDivElement {
    const field = wordsField(selected)!;
    const id = { title: 'ctl-title', caption: 'ctl-caption', body: 'ctl-body', backText: 'ctl-back' }[field];
    const sizeHelp = () => {
      const t = pageTextLayout(zine, selected);
      const r = fullTextRangePt(size().widthMm, page.textSize);
      return t
        ? `Set at ${t.sizePt.toFixed(1)} pt. Text shrinks to fit, down to ${r.min.toFixed(1)} pt.`
        : `Text starts at ${r.max.toFixed(1)} pt and shrinks to fit, down to ${r.min.toFixed(1)} pt.`;
    };
    const g = guardedText({
      id,
      field,
      page,
      bar: styled,
      multiline: field === 'caption' || field === 'body',
      rows: field === 'body' ? (styled ? 3 : 6) : 2,
      limit: { title: TEXT_LIMITS.title, caption: TEXT_LIMITS.caption, body: TEXT_LIMITS.full, backText: TEXT_LIMITS.back }[field],
      placeholder: { title: 'Your zine’s title', caption: 'A short line at the bottom of the page', body: 'Write as much as the page holds', backText: 'A date, a credit, a thank-you' }[field],
      onAccepted: (v) => {
        if (field === 'title' && zine.nameLinked) {
          zine.name = v.trim() || 'Untitled zine';
          syncHeader();
        }
      },
    });
    const name = h('label', { class: styled ? 'sr-only' : 'field-label', for: id, text: WORDS[field] });
    const wrap = h('div', { class: 'group' }, field === 'body' && !styled ? h('div', { class: 'label-row' }, name, helpTip('Text size', sizeHelp)) : name, g.el, g.meta);
    // In the tabs layout the styles follow, too much for the tour's spotlight: light the field alone.
    if (field === 'title') (tabbed ? g.el : wrap).dataset.tour = 'cover-title';
    if (field === 'body') {
      if (styled) {
        const sizeSeg = segmented({
          label: 'Text size',
          options: [
            { value: 'small', label: 'Small' },
            { value: 'medium', label: 'Medium' },
            { value: 'large', label: 'Large' },
          ],
          value: page.textSize ?? 'medium',
          onChange: (val) => {
            if (val === 'medium') delete page.textSize;
            else page.textSize = val as TextSize;
            sizeSeg.setValue(val);
            redraw(selected);
            commit();
          },
        });
        wrap.appendChild(titled('Text size', sizeSeg, sizeHelp));
      }
    }
    return wrap;
  }

  function textView(page: Page): void {
    viewHead(WORDS[wordsField(selected)!], pageTitle(selected), () => setView('page'));
    panel.appendChild(wordsGroup(page, true));
  }

  function textControls(page: Page): HTMLDivElement {
    const wrap = h('div', { class: 'group' });
    const seg = segmented({
      label: 'Text style',
      options: [
        { value: 'caption', label: 'Caption', icon: 'caption' },
        { value: 'full', label: 'Full page', icon: 'text' },
        { value: 'blank', label: 'Blank', icon: 'blank' },
      ],
      value: page.textMode,
      onChange: (val) => {
        page.textMode = val as TextMode;
        buildPanel();
        redraw(selected);
        commit();
        panel.querySelector<HTMLElement>(`.seg-opt[data-v="${val}"]`)?.focus();
      },
    });
    wrap.appendChild(titled('Text style', seg, 'Caption is a short line at the bottom. Full page fills the page with words. Blank prints empty, good for breathing room.'));
    if (page.textMode !== 'blank' && !tabbed) wrap.appendChild(wordsGroup(page, false));
    return wrap;
  }

  function backControls(page: Page): HTMLDivElement {
    const wrap = h('div', { class: 'group' });
    const seg = segmented({
      label: 'Back cover',
      options: [
        { value: 'blank', label: 'Blank', icon: 'blank' },
        { value: 'text', label: 'Short line', icon: 'text' },
      ],
      value: page.backMode,
      onChange: (val) => {
        page.backMode = val as BackMode;
        buildPanel();
        redraw(selected);
        commit();
        panel.querySelector<HTMLElement>(`.seg-opt[data-v="${val}"]`)?.focus();
      },
    });
    wrap.appendChild(seg);
    if (page.backMode === 'text' && !tabbed) wrap.appendChild(wordsGroup(page, false));
    return wrap;
  }

  function redrawAll(): void {
    views.forEach((v) => redraw(v.p));
    zine.pages.forEach((_, i) => markThumb(i + 1));
  }

  function backgroundView(page: Page): void {
    viewHead('Background', pageTitle(selected), () => setView('page'));
    if (tabbed) {
      const scope = segmented({
        label: 'Change it for',
        options: [
          { value: 'page', label: 'This page' },
          { value: 'zine', label: 'Every page' },
        ],
        value: bgScope,
        onChange: (v) => {
          bgScope = v as 'page' | 'zine';
          buildPanel();
          panel.querySelector<HTMLElement>(`.seg-opt[data-v="${v}"]`)?.focus();
        },
      });
      panel.append(h('div', { class: 'panel-head' }, h('h2', { text: 'Background' }), h('span', { class: 'panel-sub', text: bgScope === 'page' ? pageTitle(selected) : 'Whole zine' })), titled('Change it for', scope));
      if (bgScope === 'zine') return void panel.appendChild(zineBackgroundControls());
    }
    const summary = backgroundSummary(zineBackground(zine));
    const seg = segmented({
      label: 'Background for this page',
      small: true,
      options: patternOptions(app, { withDefault: true, icons: false }),
      value: page.background || 'inherit',
      onChange: (v) => {
        if (v !== 'inherit' && !canUsePattern(app, v)) return;
        page.background = v as PageBackground;
        seg.setValue(v);
        redraw(selected);
        commit();
      },
    });
    panel.append(
      titled('Pattern', seg, `Same as zine follows the zine background (${summary}). Plain shows no pattern on this page.`),
      tabbed ? '' : h('div', { class: 'nav-rows' }, navRow('Zine background', summary, 'open-zine', () => setView('zine'))),
    );
  }

  /** The pattern, spacing, ink and strength used on every page. */
  function zineBackgroundControls(): HTMLDivElement {
    const controls = backgroundSettingsControls({
      app,
      zine,
      onChange: (bg, live) => {
        zine.background = bg;
        redrawAll();
        if (!live) commit();
      },
      hasOverrides: () => hasPageOverrides(zine),
      onResetPages: () => {
        zine.pages.forEach((pg) => (pg.background = 'inherit'));
        redrawAll();
        commit();
      },
    });
    return h('div', { class: 'group bg-fine' }, ...controls);
  }

  function zineView(role: PageRole): void {
    viewHead('Whole zine', `${zine.pageCount} pages`, () => setView('page'));
    const pages = canChangePages(zine) ? navRow('Number of pages', `${zine.pageCount} pages`, 'open-pages', () => void changePagesHere()) : '';
    if (tabbed) {
      // Chosen when the zine is made and shown here for reference (#282).
      const format = h('div', { class: 'nav-row fixed' }, h('span', { class: 'nav-label', text: 'Format' }), h('span', { class: 'nav-value', 'data-testid': 'format-label', text: formatLabel(zine) }));
      const reach = (label: string, bleed: boolean) => 
        h('button', { class: 'chip', type: 'button', 'aria-pressed': String(zine.pages.every((_, i) => pageFullBleed(zine, i + 1) === bleed)), text: label, onClick: () => reachEveryPage(bleed) });
      panel.append(
        h('div', { class: 'panel-head' }, h('h2', { text: 'Whole zine' }), h('span', { class: 'panel-sub', text: `${zine.pageCount} pages` })),
        h('div', { class: 'nav-rows' }, format, pages),
        titled('Every photo reaches', h('div', { class: 'chips' }, reach('The page edge', true), reach('The margins', false))),
      );
      if (hasSides(role)) panel.appendChild(proControls());
      return;
    }
    if (pages) panel.appendChild(h('div', { class: 'nav-rows' }, pages));
    if (hasSides(role)) panel.appendChild(proControls());
    panel.appendChild(zineBackgroundControls());
  }

  function proControls(): HTMLDivElement {
    const item = (feature: string, ic: string, label: string, onUse: () => void) => {
      const b = h('button', { class: 'chip pro-chip', type: 'button' }, icon(ic, 16), h('span', { text: label }));
      b.addEventListener('click', onUse);
      return b;
    };
    const soon = () => toast('Coming soon');
    return h(
      'div',
      { class: 'group pro-group' },
      h('p', { class: 'field-label', text: 'Layout' }),
      h(
        'div',
        { class: 'chips wrap' },
        item('layout.swap', 'swap', 'Swap photo/text sides', () => swapSides(false)),
        item('layout.swap', 'swap', 'Swap just this spread', () => swapSides(true)),
        item('layout.custom', 'custom', 'Custom layout', soon),
      ),
    );
  }

  /**
   * Swap sides, then follow the content to its new page, so the panel keeps the
   * same controls and scroll position and only the preview changes (#41).
   */
  function swapSides(spreadOnly: boolean): void {
    const scroll = panel.scrollTop;
    const keep = view;
    const chip = spreadOnly ? 'Swap just this spread' : 'Swap photo/text sides';
    zine = spreadOnly ? swapSpread(zine, selected) : swapLayout(zine);
    selected = partnerPage(zine, selected);
    view = keep;
    buildSpread();
    buildPanel();
    panel.scrollTop = scroll;
    [...panel.querySelectorAll<HTMLButtonElement>('.pro-group button')].find((b) => b.textContent === chip)?.focus({ preventScroll: true });
    zine.pages.forEach((_, i) => markThumb(i + 1));
    commit();
    toast(spreadOnly ? 'This spread’s sides swapped' : 'Photo and text sides swapped');
  }

  // ------------------------------------------------------------ strip
  function buildStrip(): void {
    strip.textContent = '';
    thumbs.clear();
    spreads.forEach((sp, i) => {
      const label = sp.length > 1 ? `${sp[0]}–${sp[1]}` : i ? 'Back' : 'Cover';
      const pages = h('span', { class: 'thumb-pages' });
      sp.forEach((p) => {
        const c = h('canvas', { 'aria-hidden': 'true' });
        thumbs.set(p, c);
        pages.appendChild(c);
      });
      const b = h(
        'button',
        { class: 'thumb', type: 'button', 'aria-label': sp.length > 1 ? `Pages ${label}` : pageLabel(sp[0]!) },
        pages,
        h('span', { class: 'thumb-label', text: label }),
      );
      b.addEventListener('click', () => goSpread(i));
      strip.appendChild(b);
    });
    paintThumbs([...thumbs.keys()]);
    syncStrip();
  }

  // ------------------------------------------------------------ floating toolbar
  // Quick tools above the book, as wide as its buttons. It moves only by its grip
  // (left edge), so dragging never fights the page gestures.
  let tbPos: { x: number; y: number } | null = null;
  let lastTbH = 0;
  let lastFilmH = 0;

  function tbButton(label: string, text: string | Node, onClick: () => void, pressed?: boolean): HTMLButtonElement {
    const b = h('button', { class: 'tb-btn', type: 'button', 'aria-label': label, title: label, 'aria-pressed': pressed === undefined ? null : String(pressed) }, text);
    b.addEventListener('click', onClick);
    return b;
  }

  function syncToolbar(): void {
    if (tabbed) return;
    tbItems.textContent = '';
    const page = pageAt(selected);
    if (photoCapable(selected)) {
      const ph = page.photo;
      if (ph) {
        const bleed = pageFullBleed(zine, selected);
        const setMode = (m: Photo['mode']) => {
          if (!page.photo) return;
          page.photo.mode = m;
          page.photo.panX = 0;
          page.photo.panY = 0;
          redraw(selected);
          commit();
          buildPanel();
        };
        if (!bleed) tbItems.append(tbButton('Fill the slot', 'Fill', () => setMode('fill'), ph.mode === 'fill'), tbButton('Fit the whole photo', 'Fit', () => setMode('fit'), ph.mode === 'fit'));
        const zoomBy = (d: number) => {
          if (!page.photo) return;
          page.photo.zoom = clamp(page.photo.zoom + d, PHOTO.zoomMin, PHOTO.zoomMax);
          clampPhoto(selected, page.photo);
          redrawPhoto(selected);
          refs.zoom?.setValue(page.photo.zoom);
          commit();
        };
        const quarter = (dir: number) => {
          if (!page.photo) return;
          page.photo.quarter = (page.photo.quarter + dir + 4) % 4;
          clampPhoto(selected, page.photo);
          redrawPhoto(selected);
          commit();
        };
        tbItems.append(
          h('span', { class: 'tb-sep', 'aria-hidden': 'true' }),
          tbButton('Zoom out', icon('minus', 16), () => zoomBy(-0.2)),
          tbButton('Zoom in', icon('plus', 16), () => zoomBy(0.2)),
          tbButton('Rotate left 90°', icon('rotL', 16), () => quarter(-1)),
          tbButton('Rotate right 90°', icon('rotR', 16), () => quarter(1)),
          tbButton('Quick: remove photo', icon('trash', 16), removePhoto),
        );
      }
    }
    const field = wordsField(selected);
    if (field) {
      const usual: BlockAlign = field === 'backText' ? 'center' : 'left';
      const setStyle = (next: Page['textStyle']): boolean => {
        const clean = cleanTextStyle(next);
        const t = pageTextLayout(zine, selected, { textStyle: clean });
        if (t && !t.fits) {
          toast('That’s all that fits on this page.');
          return false;
        }
        if (clean) page.textStyle = clean;
        else delete page.textStyle;
        redraw(selected);
        commit();
        buildPanel();
        return true;
      };
      const fontSel = h('select', { class: 'tb-select', 'aria-label': 'Quick: font' }) as HTMLSelectElement;
      for (const id of FONT_IDS) fontSel.appendChild(h('option', { value: id, text: FONTS[id].label }));
      fontSel.value = fontOf(page.textStyle);
      fontSel.addEventListener('change', () => {
        if (!setStyle({ ...page.textStyle, font: fontSel.value as FontId })) fontSel.value = fontOf(page.textStyle);
      });
      const cur = page.textStyle?.align ?? usual;
      const alignBtn = (v: BlockAlign, label: string, letter: string) =>
        tbButton(`Quick: align ${label}`, letter, () => setStyle({ ...page.textStyle, align: v === usual ? undefined : v }), cur === v);
      if (tbItems.children.length) tbItems.append(h('span', { class: 'tb-sep', 'aria-hidden': 'true' }));
      tbItems.append(fontSel, alignBtn('left', 'left', 'L'), alignBtn('center', 'centre', 'C'), alignBtn('right', 'right', 'R'));
    }
    if (tbItems.children.length) tbItems.append(h('span', { class: 'tb-sep', 'aria-hidden': 'true' }));
    tbItems.append(
      tbButton('Edit the words', h('span', {}, icon('text', 16), ' Text'), () => setView('text')),
      tbButton('Page background', icon('palette', 16), () => setView('background')),
    );
    placeToolbar();
    if (views.length && toolbar.offsetHeight !== lastTbH) {
      lastTbH = toolbar.offsetHeight;
      sizeSpread(); // the book makes room for a toolbar that wrapped to two rows
    }
  }

  function placeToolbar(): void {
    if (tbPos) {
      const sr = stage.getBoundingClientRect();
      const w = toolbar.offsetWidth;
      tbPos.x = clamp(tbPos.x, 4, Math.max(4, sr.width - w - 4));
      tbPos.y = clamp(tbPos.y, 4, Math.max(4, sr.height - toolbar.offsetHeight - 4));
      toolbar.classList.add('free');
      toolbar.style.left = `${tbPos.x}px`;
      toolbar.style.top = `${tbPos.y}px`;
    } else {
      toolbar.classList.remove('free');
      toolbar.style.left = '';
      toolbar.style.top = '';
    }
  }

  {
    let drag: { dx: number; dy: number } | null = null;
    grip.addEventListener('pointerdown', (e) => {
      const r = toolbar.getBoundingClientRect();
      const sr = stage.getBoundingClientRect();
      drag = { dx: e.clientX - r.left, dy: e.clientY - r.top };
      tbPos = { x: r.left - sr.left, y: r.top - sr.top };
      grip.setPointerCapture(e.pointerId);
      e.preventDefault();
      e.stopPropagation();
      placeToolbar();
    });
    grip.addEventListener('pointermove', (e) => {
      if (!drag) return;
      const sr = stage.getBoundingClientRect();
      tbPos = { x: e.clientX - sr.left - drag.dx, y: e.clientY - sr.top - drag.dy };
      placeToolbar();
    });
    const end = () => (drag = null);
    grip.addEventListener('pointerup', end);
    grip.addEventListener('pointercancel', end);
    grip.addEventListener('dblclick', () => {
      tbPos = null;
      placeToolbar();
    });
  }

  // ------------------------------------------------------------ photo film strip
  // Every photo already in the zine; tap one to put it on the selected page.
  function syncFilm(): void {
    const ids = imageIdsOf(zine);
    film.textContent = '';
    for (const id of ids) {
      const c = h('canvas', { width: 72, height: 54, 'aria-hidden': 'true' });
      const src = peekPreview(id);
      const g = c.getContext('2d');
      if (src && g) {
        const k = Math.max(72 / src.w, 54 / src.h);
        g.drawImage(src.img, (72 - src.w * k) / 2, (54 - src.h * k) / 2, src.w * k, src.h * k);
      }
      const b = h('button', { class: 'film-ph', type: 'button', 'aria-label': 'Put this photo on the selected page', title: 'Put on the selected page' }, c);
      b.addEventListener('click', () => placeExisting(id));
      film.appendChild(b);
    }
    film.hidden = !ids.length;
    if (!tabbed && views.length && film.offsetHeight !== lastFilmH) {
      lastFilmH = film.offsetHeight;
      sizeSpread();
    }
  }

  function placeExisting(id: string): void {
    if (!photoCapable(selected)) {
      toast('Pick a photo page first.');
      return;
    }
    const page = pageAt(selected);
    const keep = page.photo ? { mode: page.photo.mode } : {};
    page.photo = { ...newPhoto(id), ...keep };
    redraw(selected);
    buildPanel();
    stageHint.textContent = hintFor();
    commit();
  }

  function setZoomed(on: boolean): void {
    zoomed = on;
    stage.classList.toggle('zoomed', on);
    zoomBtn.setAttribute('aria-pressed', String(on));
    zoomBtn.textContent = on ? 'Show whole spread' : 'Zoom in on page';
    if (on && phoneLayout()) setPanelOpen(false); // the sheet tucks away so the page gets the room
    sizeSpread();
    scrollToSelected();
  }

  /** In the zoomed view, bring the selected page into the window. */
  function scrollToSelected(): void {
    if (!zoomed) return void (stage.scrollLeft = 0);
    const left = spreads[spreadIdx]?.[0] === selected;
    stage.scrollTo({ left: left ? 0 : stage.scrollWidth, behavior: reducedMotion() ? 'auto' : 'smooth' });
  }

  zoomBtn.addEventListener('click', () => setZoomed(!zoomed));

  function syncDots(): void {
    turnBack.disabled = spreadIdx === 0;
    turnFwd.disabled = spreadIdx === spreads.length - 1;
    if (dots.children.length !== spreads.length) {
      dots.textContent = '';
      spreads.forEach((_, i) => dots.appendChild(h('button', { class: 'stage-dot', type: 'button', 'aria-label': `Spread ${i + 1} of ${spreads.length}`, onClick: () => turnTo(i) })));
    }
    [...dots.children].forEach((d, i) => d.classList.toggle('on', i === spreadIdx));
    prevBtn.disabled = spreadIdx === 0;
    nextBtn.disabled = spreadIdx === spreads.length - 1;
  }

  function syncStrip(): void {
    syncDots();
    [...strip.children].forEach((b, i) => {
      if (i === spreadIdx) b.setAttribute('aria-current', 'true');
      else b.removeAttribute('aria-current');
    });
    strip.children[spreadIdx]?.scrollIntoView({ block: 'nearest', inline: 'nearest' });
  }

  function paintThumbs(pages: number[]): void {
    const { widthMm: W, heightMm: H } = size();
    const thumbH = 54;
    const tw = Math.round(thumbH * (W / H));
    pages.forEach((p) => {
      const c = thumbs.get(p);
      if (!c) return;
      c.style.width = `${tw}px`;
      c.style.height = `${thumbH}px`;
      renderPageToCanvas(zine, p, tw * dprNow(), { target: 'thumb', getImage: peekPreview }, c);
    });
  }

  function markThumb(p: number): void {
    dirtyThumbs.add(p);
    clearTimeout(thumbTimer);
    thumbTimer = setTimeout(() => {
      paintThumbs([...dirtyThumbs]);
      dirtyThumbs.clear();
    }, 280);
  }

  // ------------------------------------------------------------ boot
  syncHeader();
  setStatus('saved');
  syncUndo();
  await preloadPreviews(zine.pages.map((p) => p.photo?.imageId));
  if (destroyed) return { destroy() {} };
  buildSpread();
  buildPanel();
  buildStrip();

  const ro = new ResizeObserver(() => sizeSpread());
  ro.observe(stage);
  const offPreview = onPreviewLoaded(() => {
    views.forEach((v) => redraw(v.p));
    paintThumbs([...thumbs.keys()]);
    syncFilm();
  });
  const onHide = () => {
    if (document.visibilityState === 'hidden') void flush();
  };
  document.addEventListener('visibilitychange', onHide);
  // Typing in a field: keep the native undo out of the way of ours.
  const onBeforeInput = (e: InputEvent) => {
    if ((e.inputType === 'historyUndo' || e.inputType === 'historyRedo') && closestOf(e.target, '.panel')) e.preventDefault();
  };
  panel.addEventListener('beforeinput', onBeforeInput);

  setEditorPage((p, target) => {
    selItem = null;
    view = tabbed && target === 'cover-title' ? 'text' : 'page';
    tool = '';
    if (p === selected) buildPanel();
    else select(p);
  });

  return {
    onProChange() {
      buildPanel();
    },
    async beforeLeave() {
      await flush();
    },
    destroy() {
      destroyed = true;
      hideHelp();
      setEditorPage(null);
      ro.disconnect();
      offPreview();
      document.removeEventListener('visibilitychange', onHide);
      document.removeEventListener('keydown', onUndoKey);
      clearTimeout(thumbTimer);
      const done = dirty ? flush() : Promise.resolve();
      // Photos this visit replaced or removed can go now that undo is gone (D16b).
      void done.then(() => app.collectPhotos(zine.id));
    },
  };
}
