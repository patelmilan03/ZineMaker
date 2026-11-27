// Editor: spreads on a stage, a contextual panel, and a page strip.
import { h, icon, fab, toast, segmented, slider, promptDialog } from './dom.js';
import { renderPageToCanvas, pageTextLayout } from '../render.js';
import { pageBoxes, fitInnerBox, resolvePhoto, dpiStatus, fullTextRangePt } from '../layout.js';
import {
  pageRole,
  zinePageSize,
  spreadsOf,
  formatLabel,
  newPhoto,
  swapLayout,
  zineBackground,
  backgroundSummary,
  hasPageOverrides,
} from '../model.js';
import { openBackgroundSheet, patternOptions, canUsePattern } from './background.js';
import { importImageFile, peekPreview, preloadPreviews, onPreviewLoaded, removeImage } from '../images.js';
import { TEXT_LIMITS, PHOTO, AUTOSAVE_MS, IMAGES } from '../config.js';
import { storageMode } from '../storage.js';

const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));
const dprNow = () => Math.min(window.devicePixelRatio || 1, 2);

export async function mount(host, params, app) {
  const source = app.zine(params.id);
  if (!source) {
    app.go('home');
    return { destroy() {} };
  }
  let zine = JSON.parse(JSON.stringify(source));
  let spreads = spreadsOf(zine);
  let selected = clamp(params.page || 1, 1, zine.pageCount);
  let spreadIdx = spreads.findIndex((s) => s.includes(selected));
  let views = []; // { p, wrap, canvas, badge, busy, cssW }
  const thumbs = new Map(); // page -> canvas
  let refs = {}; // panel controls that live updates touch
  let saveTimer = 0;
  let thumbTimer = 0;
  let dirty = false;
  let destroyed = false;
  const dirtyThumbs = new Set();

  const size = () => zinePageSize(zine);

  // ------------------------------------------------------------ header
  const nameBtn = h('button', { class: 'name-btn', type: 'button', title: 'Rename' });
  const status = h('span', { class: 'save-status', 'aria-live': 'polite' });
  const sub = h('p', { class: 'bar-sub' }, h('span', { class: 'fmt' }), h('span', { class: 'pages hide-xs' }), status);
  nameBtn.addEventListener('click', rename);
  const header = h(
    'header',
    { class: 'bar' },
    fab('back', 'Back to library', () => leave('home'), 'icon-btn'),
    h('div', { class: 'bar-titles' }, nameBtn, sub),
    h(
      'div',
      { class: 'bar-actions' },
      fab('book', 'Preview in 3D', () => leave('preview'), 'icon-btn'),
      h('button', { class: 'btn light sm', type: 'button', onClick: () => leave('export') }, icon('share', 18), h('span', { class: 'hide-xs', text: 'Export' })),
    ),
  );

  // ------------------------------------------------------------ layout
  const spreadEl = h('div', { class: 'spread' });
  const stageHint = h('p', { class: 'stage-hint' });
  const stage = h('section', { class: 'stage', 'aria-label': 'Current spread' }, spreadEl, stageHint);
  const panel = h('aside', { class: 'panel', 'aria-label': 'Page settings' });
  const strip = h('nav', { class: 'strip', 'aria-label': 'Pages' });
  const fileInput = h('input', { type: 'file', accept: IMAGES.acceptedTypes, class: 'sr-only', tabindex: '-1', 'aria-hidden': 'true' });
  const body = h('div', { class: 'editor-body' }, stage, panel, strip);
  const screen = h('main', { class: 'screen editor' }, header, body, fileInput);
  host.appendChild(screen);

  function syncHeader() {
    nameBtn.textContent = zine.name;
    sub.querySelector('.fmt').textContent = formatLabel(zine);
    sub.querySelector('.pages').textContent = `· ${zine.pageCount} pages`;
  }

  function setStatus(s) {
    const mem = storageMode() === 'memory';
    status.textContent =
      s === 'saving' ? 'Saving…' : s === 'error' ? 'Not saved' : mem ? 'Saved for this session' : 'Saved';
    status.dataset.state = s;
  }

  // ------------------------------------------------------------ saving
  function commit() {
    dirty = true;
    setStatus('saving');
    clearTimeout(saveTimer);
    saveTimer = setTimeout(flush, AUTOSAVE_MS);
  }
  async function flush() {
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

  async function leave(where) {
    await flush();
    if (where === 'home') app.go('home', { focusId: zine.id });
    else if (where === 'preview') app.go('preview', { id: zine.id, from: 'editor', page: selected });
    else app.go('export', { id: zine.id, from: 'editor' });
  }

  async function rename() {
    const v = await promptDialog({ title: 'Rename zine', label: 'Name in your library', value: zine.name, maxLength: TEXT_LIMITS.name });
    if (!v) return;
    zine.name = v;
    zine.nameLinked = false;
    syncHeader();
    commit();
  }

  // ------------------------------------------------------------ stage
  function photoCapable(p) {
    const r = pageRole(zine, p);
    return r === 'cover' || r === 'photo';
  }

  function pageLabel(p) {
    const r = pageRole(zine, p);
    if (r === 'cover') return 'Front cover';
    if (r === 'back') return 'Back cover';
    return `Page ${p}`;
  }

  function buildSpread() {
    spreadEl.textContent = '';
    const pages = spreads[spreadIdx];
    spreadEl.classList.toggle('single', pages.length === 1);
    views = pages.map((p) => makeView(p));
    views.forEach((v) => spreadEl.appendChild(v.wrap));
    sizeSpread();
    stageHint.textContent = hintFor();
  }

  function hintFor() {
    const p = selected;
    if (photoCapable(p)) {
      return zine.pages[p - 1].photo
        ? 'Drag to move the photo · pinch or scroll to zoom'
        : 'Tap the empty slot to add a photo, or drop one on it';
    }
    return 'Tap a page to edit it';
  }

  function makeView(p) {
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
    );
    const v = { p, wrap, canvas, badge, busy, cssW: 0 };
    wireView(v);
    return v;
  }

  function sizeSpread() {
    const r = stage.getBoundingClientRect();
    const hintH = window.innerWidth >= 960 ? 54 : 30;
    const pad = 12;
    const { widthMm: W, heightMm: H } = size();
    const aspect = W / H;
    const availW = Math.max(80, r.width - pad * 2);
    const availH = Math.max(80, r.height - pad * 2 - hintH);
    const single = views.length === 1;
    const pw = Math.floor(single ? Math.min(availW * 0.72, availH * aspect) : Math.min(availW / 2, availH * aspect));
    const ph = Math.floor(pw / aspect);
    views.forEach((v) => {
      v.cssW = pw;
      v.wrap.style.width = `${pw}px`;
      v.wrap.style.height = `${ph}px`;
      draw(v);
    });
  }

  function imageFor(id) {
    return peekPreview(id);
  }

  function draw(v) {
    if (!v.cssW) return;
    const { info } = renderPageToCanvas(zine, v.p, v.cssW * dprNow(), { target: 'screen', getImage: imageFor }, v.canvas);
    v.wrap.classList.toggle('selected', v.p === selected);
    v.wrap.setAttribute('aria-pressed', String(v.p === selected));
    v.wrap.setAttribute('aria-label', `${pageLabel(v.p)}, ${pageRole(zine, v.p)} page${v.p === selected ? ', selected' : ''}`);
    const st = info.photo ? dpiStatus(info.photo.dpi) : 'ok';
    v.badge.hidden = st === 'ok';
    if (st !== 'ok') {
      v.badge.className = `dpi-badge ${st}`;
      v.badge.textContent = st === 'low' ? `Low res · ${Math.round(info.photo.dpi)} DPI` : `${Math.round(info.photo.dpi)} DPI`;
      v.badge.title = 'Below 300 DPI at this size';
    }
    if (v.p === selected) updateDpiLine(info);
  }

  let drawRaf = 0;
  const pendingDraw = new Set();
  function redraw(p = selected) {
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

  // ------------------------------------------------------------ gestures
  function wireView(v) {
    const pointers = new Map();
    let g = null;

    const photoOf = () => zine.pages[v.p - 1].photo;
    const boxFor = (photo) => {
      const { widthMm: W, heightMm: H } = size();
      const slot = pageBoxes(pageRole(zine, v.p), W, H).photo;
      return photo.mode === 'fit' ? fitInnerBox(slot) : slot;
    };
    const applyClamp = (photo) => {
      const src = peekPreview(photo.imageId);
      if (!src) return;
      const { widthMm: W, heightMm: H } = size();
      const slot = pageBoxes(pageRole(zine, v.p), W, H).photo;
      const r = resolvePhoto(slot, photo, src.w, src.h);
      photo.panX = r.panX;
      photo.panY = r.panY;
    };
    const dist = () => {
      const [a, b] = [...pointers.values()];
      return Math.hypot(a.x - b.x, a.y - b.y) || 1;
    };

    v.wrap.addEventListener('pointerdown', (e) => {
      if (e.pointerType === 'mouse' && e.button !== 0) return;
      try {
        v.wrap.setPointerCapture(e.pointerId);
      } catch {}
      pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
      const photo = photoOf();
      const canPan = photoCapable(v.p) && photo && peekPreview(photo.imageId);
      if (pointers.size === 1) {
        g = { type: 'tap', x: e.clientX, y: e.clientY, canPan, panX: photo?.panX || 0, panY: photo?.panY || 0 };
      } else if (pointers.size === 2 && canPan) {
        g = { type: 'pinch', d0: dist(), z0: photo.zoom };
      }
    });
    v.wrap.addEventListener('pointermove', (e) => {
      if (!pointers.has(e.pointerId) || !g) return;
      pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
      const photo = photoOf();
      if (g.type === 'pinch' && pointers.size === 2 && photo) {
        photo.zoom = clamp((g.z0 * dist()) / g.d0, PHOTO.zoomMin, PHOTO.zoomMax);
        applyClamp(photo);
        refs.zoom?.setValue(photo.zoom);
        if (v.p !== selected) select(v.p, false);
        redraw(v.p);
        return;
      }
      const dx = e.clientX - g.x;
      const dy = e.clientY - g.y;
      if (g.type === 'tap' && Math.hypot(dx, dy) > 5) g.type = g.canPan ? 'pan' : 'none';
      if (g.type === 'pan' && photo) {
        e.preventDefault();
        const { widthMm: W } = size();
        const mmPerPx = W / v.cssW;
        const box = boxFor(photo);
        photo.panX = g.panX + (dx * mmPerPx) / box.w;
        photo.panY = g.panY + (dy * mmPerPx) / box.h;
        applyClamp(photo);
        if (v.p !== selected) select(v.p, false);
        redraw(v.p);
      }
    });
    const end = (e) => {
      if (!pointers.has(e.pointerId)) return;
      pointers.delete(e.pointerId);
      if (!g) return;
      if (g.type === 'tap' && pointers.size === 0) tapPage(v.p);
      if ((g.type === 'pan' || g.type === 'pinch') && pointers.size === 0) commit();
      if (pointers.size === 0) g = null;
      else if (g.type === 'pinch') g = { type: 'none' };
    };
    v.wrap.addEventListener('pointerup', end);
    v.wrap.addEventListener('pointercancel', end);

    v.wrap.addEventListener(
      'wheel',
      (e) => {
        const photo = photoOf();
        if (!photo || !photoCapable(v.p)) return;
        e.preventDefault();
        photo.zoom = clamp(photo.zoom * Math.exp(-e.deltaY * 0.0015), PHOTO.zoomMin, PHOTO.zoomMax);
        applyClamp(photo);
        if (v.p !== selected) select(v.p, false);
        refs.zoom?.setValue(photo.zoom);
        redraw(v.p);
        clearTimeout(v.wheelT);
        v.wheelT = setTimeout(commit, 250);
      },
      { passive: false },
    );

    v.wrap.addEventListener('keydown', (e) => {
      const photo = photoOf();
      if (e.key === 'Enter' || e.key === ' ') {
        e.preventDefault();
        tapPage(v.p);
        return;
      }
      if (!photo || !photoCapable(v.p)) return;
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
      applyClamp(photo);
      refs.zoom?.setValue(photo.zoom);
      redraw(v.p);
      commit();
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
      const file = [...(e.dataTransfer?.files || [])].find((f) => f.type.startsWith('image/')) || e.dataTransfer?.files?.[0];
      if (file) importPhoto(v.p, file);
    });
  }

  function tapPage(p) {
    const empty = photoCapable(p) && !zine.pages[p - 1].photo;
    if (p !== selected) select(p);
    if (empty) openPicker(p);
  }

  // ------------------------------------------------------------ photos
  let pickerTarget = null;
  function openPicker(p) {
    pickerTarget = p;
    fileInput.value = '';
    fileInput.click();
  }
  fileInput.addEventListener('change', () => {
    const f = fileInput.files?.[0];
    if (f && pickerTarget) importPhoto(pickerTarget, f);
  });

  async function importPhoto(p, file) {
    const v = views.find((x) => x.p === p);
    if (v) v.busy.hidden = false;
    try {
      const id = await importImageFile(file, zine.id);
      if (destroyed) return;
      const page = zine.pages[p - 1];
      const old = page.photo?.imageId;
      const keep = page.photo ? { mode: page.photo.mode } : {};
      page.photo = { ...newPhoto(id), ...keep };
      if (old && !zine.pages.some((pg) => pg.photo?.imageId === old)) removeImage(old).catch(() => {});
      select(p);
      redraw(p);
      commit();
    } catch (err) {
      toast(err.message || 'Couldn’t add that photo.', 'error');
    } finally {
      if (v) v.busy.hidden = true;
    }
  }

  function removePhoto() {
    const page = zine.pages[selected - 1];
    const old = page.photo?.imageId;
    page.photo = null;
    if (old && !zine.pages.some((pg) => pg.photo?.imageId === old)) removeImage(old).catch(() => {});
    buildPanel();
    redraw(selected);
    stageHint.textContent = hintFor();
    commit();
  }

  // ------------------------------------------------------------ selection
  function select(p, rebuild = true) {
    const prev = selected;
    selected = p;
    const si = spreads.findIndex((s) => s.includes(p));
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
  }

  function goSpread(i) {
    spreadIdx = i;
    const pages = spreads[i];
    selected = pages.find((p) => photoCapable(p)) || pages[0];
    buildSpread();
    buildPanel();
    syncStrip();
  }

  // ------------------------------------------------------------ panel
  function buildPanel() {
    panel.textContent = '';
    refs = {};
    const p = selected;
    const role = pageRole(zine, p);
    const page = zine.pages[p - 1];
    const titles = {
      cover: ['Front cover', 'Page 1 · photo and title'],
      photo: [`Page ${p}`, 'Photo page'],
      text: [`Page ${p}`, 'Text page'],
      back: ['Back cover', `Page ${p} · blank or a short line`],
    };
    panel.appendChild(
      h('div', { class: 'panel-head' }, h('h2', { text: titles[role][0] }), h('span', { class: 'panel-sub', text: titles[role][1] })),
    );
    if (role === 'cover') {
      panel.appendChild(titleControls(page));
      panel.appendChild(photoControls(page));
    } else if (role === 'photo') {
      panel.appendChild(photoControls(page));
    } else if (role === 'text') {
      panel.appendChild(textControls(page));
    } else {
      panel.appendChild(backControls(page));
    }
    panel.appendChild(backgroundControls(page));
    if (role === 'photo' || role === 'text') panel.appendChild(proControls());
    const v = views.find((x) => x.p === p);
    if (v) draw(v);
  }

  function photoControls(page) {
    const has = Boolean(page.photo);
    const add = h(
      'button',
      { class: 'btn secondary sm', type: 'button', onClick: () => openPicker(selected) },
      icon('imagePlus', 18),
      h('span', { text: has ? 'Replace photo' : 'Add photo' }),
    );
    const topRow = h('div', { class: 'row' }, add);
    if (has) topRow.appendChild(fab('trash', 'Remove photo', removePhoto, 'icon-btn ink'));

    const ph = page.photo || newPhoto(null);
    const mode = segmented({
      label: 'Photo sizing',
      options: [
        { value: 'fill', label: 'Fill' },
        { value: 'fit', label: 'Fit' },
      ],
      value: ph.mode,
      onChange: (val) => {
        if (!page.photo) return;
        page.photo.mode = val;
        page.photo.panX = 0;
        page.photo.panY = 0;
        mode.setValue(val);
        modeNote.textContent = modeText(val);
        redraw(selected);
        commit();
      },
    });
    const modeText = (m) => (m === 'fill' ? 'Covers the slot; drag to choose the crop.' : 'Shows the whole photo with a paper border.');
    const modeNote = h('p', { class: 'note', text: modeText(ph.mode) });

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
        clampSelected();
        redraw(selected);
      },
      onChange: () => commit(),
    });
    refs.zoom = zoom;

    const fine = slider({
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
        clampSelected();
        redraw(selected);
      },
      onChange: () => commit(),
    });
    const quarter = (dir) => {
      if (!page.photo) return;
      page.photo.quarter = (page.photo.quarter + dir + 4) % 4;
      clampSelected();
      redraw(selected);
      commit();
    };
    const reset = h('button', { class: 'link-btn', type: 'button' }, 'Reset');
    reset.addEventListener('click', () => {
      if (!page.photo) return;
      Object.assign(page.photo, { zoom: 1, quarter: 0, fine: 0, panX: 0, panY: 0 });
      zoom.setValue(1);
      fine.setValue(0);
      redraw(selected);
      commit();
    });
    const rotRow = h(
      'div',
      { class: 'row rot-row' },
      h('span', { class: 'slider-label', text: 'Rotate' }),
      fab('rotL', 'Rotate left 90°', () => quarter(-1), 'icon-btn ink'),
      fab('rotR', 'Rotate right 90°', () => quarter(1), 'icon-btn ink'),
      reset,
    );
    const dpi = h('p', { class: 'dpi-line' });
    refs.dpi = dpi;
    const fs = h('fieldset', { class: 'controls', disabled: !has }, h('legend', { class: 'sr-only', text: 'Photo adjustments' }), mode, modeNote, zoom, rotRow, fine);
    return h('div', { class: 'group' }, topRow, fs, dpi);
  }

  function clampSelected() {
    const page = zine.pages[selected - 1];
    const photo = page.photo;
    if (!photo) return;
    const src = peekPreview(photo.imageId);
    if (!src) return;
    const { widthMm: W, heightMm: H } = size();
    const slot = pageBoxes(pageRole(zine, selected), W, H).photo;
    const r = resolvePhoto(slot, photo, src.w, src.h);
    photo.panX = r.panX;
    photo.panY = r.panY;
  }

  function updateDpiLine(info) {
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
    el.textContent =
      st === 'ok'
        ? `Print quality: good (about ${d} DPI at this size).`
        : st === 'warn'
          ? `About ${d} DPI at this size: may print a little soft. Zoom out or use a larger photo.`
          : `About ${d} DPI at this size: too low for a sharp print. Use a larger photo or zoom out.`;
  }

  /** A text input whose edits are refused once the page is full. */
  function guardedText({ id, multiline, field, limit, page, rows = 3, placeholder, onAccepted }) {
    const el = h(multiline ? 'textarea' : 'input', {
      class: 'field',
      id,
      maxlength: limit,
      placeholder,
      rows: multiline ? rows : null,
      type: multiline ? null : 'text',
      autocomplete: 'off',
      spellcheck: 'true',
    });
    el.value = page[field] || '';
    const counter = h('span', { class: 'counter' });
    const full = h('span', { class: 'full-note', hidden: true, text: 'That’s all that fits on this page.' });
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
      const next = el.value.slice(0, limit);
      const t = pageTextLayout(zine, selected, { [field]: next });
      if (t && !t.fits) {
        el.value = lastGood;
        try {
          el.setSelectionRange(caret, caret);
        } catch {}
        full.hidden = false;
        clearTimeout(full.t);
        full.t = setTimeout(() => (full.hidden = true), 2200);
        return;
      }
      lastGood = next;
      page[field] = next;
      showCount();
      onAccepted?.(next, t);
      redraw(selected);
      commit();
    });
    return { el, meta: h('div', { class: 'field-meta' }, full, counter) };
  }

  function titleControls(page) {
    const g = guardedText({
      id: 'ctl-title',
      multiline: false,
      field: 'title',
      limit: TEXT_LIMITS.title,
      page,
      placeholder: 'Your zine’s title',
      onAccepted: (v) => {
        if (zine.nameLinked) {
          zine.name = v.trim() || 'Untitled zine';
          syncHeader();
        }
      },
    });
    return h('div', { class: 'group' }, h('label', { class: 'field-label', for: 'ctl-title', text: 'Cover title' }), g.el, g.meta);
  }

  function textControls(page) {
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
        page.textMode = val;
        buildPanel();
        redraw(selected);
        commit();
        panel.querySelector(`.seg-opt[data-v="${val}"]`)?.focus();
      },
    });
    wrap.appendChild(seg);
    if (page.textMode === 'caption') {
      const g = guardedText({ id: 'ctl-caption', multiline: true, rows: 3, field: 'caption', limit: TEXT_LIMITS.caption, page, placeholder: 'A short line at the bottom of the page' });
      wrap.append(h('label', { class: 'field-label', for: 'ctl-caption', text: 'Caption' }), g.el, g.meta);
    } else if (page.textMode === 'full') {
      const sizeNote = h('p', { class: 'note' });
      const showSize = (t) => {
        const r = fullTextRangePt(size().widthMm);
        sizeNote.textContent = t
          ? `Set at ${t.sizePt.toFixed(1)} pt. Text shrinks to fit, down to ${r.min.toFixed(1)} pt.`
          : `Text starts at ${r.max.toFixed(1)} pt and shrinks to fit, down to ${r.min.toFixed(1)} pt.`;
      };
      showSize(pageTextLayout(zine, selected));
      const g = guardedText({ id: 'ctl-body', multiline: true, rows: 7, field: 'body', limit: TEXT_LIMITS.full, page, placeholder: 'Write as much as the page holds', onAccepted: (_, t) => showSize(t) });
      wrap.append(h('label', { class: 'field-label', for: 'ctl-body', text: 'Page text' }), g.el, g.meta, sizeNote);
    } else {
      wrap.appendChild(h('p', { class: 'note', text: 'This page prints empty. Good for breathing room.' }));
    }
    return wrap;
  }

  function backControls(page) {
    const wrap = h('div', { class: 'group' });
    const seg = segmented({
      label: 'Back cover',
      options: [
        { value: 'blank', label: 'Blank', icon: 'blank' },
        { value: 'text', label: 'Short line', icon: 'text' },
      ],
      value: page.backMode,
      onChange: (val) => {
        page.backMode = val;
        buildPanel();
        redraw(selected);
        commit();
        panel.querySelector(`.seg-opt[data-v="${val}"]`)?.focus();
      },
    });
    wrap.appendChild(seg);
    if (page.backMode === 'text') {
      const g = guardedText({ id: 'ctl-back', multiline: false, field: 'backText', limit: TEXT_LIMITS.back, page, placeholder: 'A date, a credit, a thank-you' });
      wrap.append(h('label', { class: 'field-label', for: 'ctl-back', text: 'Back cover line' }), g.el, g.meta);
    }
    return wrap;
  }

  function redrawAll() {
    views.forEach((v) => redraw(v.p));
    zine.pages.forEach((_, i) => markThumb(i + 1));
  }

  function backgroundControls(page) {
    const note = h('p', { class: 'note bg-note' });
    const showNote = () => {
      note.textContent = `Zine default: ${backgroundSummary(zineBackground(zine))}`;
    };
    showNote();
    const seg = segmented({
      label: 'Background for this page',
      small: true,
      options: patternOptions(app, { withDefault: true, icons: false }),
      value: page.background || 'inherit',
      onChange: (v) => {
        if (v !== 'inherit' && !canUsePattern(app, v)) return;
        page.background = v;
        seg.setValue(v);
        redraw(selected);
        commit();
      },
    });
    const open = h('button', { class: 'btn secondary sm', type: 'button' }, icon('paper', 18), h('span', { text: 'Zine background' }));
    open.addEventListener('click', () =>
      openBackgroundSheet({
        app,
        zine,
        onChange: (bg) => {
          zine.background = bg;
          showNote();
          redrawAll();
          commit();
        },
        hasOverrides: () => hasPageOverrides(zine),
        onResetPages: () => {
          zine.pages.forEach((pg) => (pg.background = 'inherit'));
          seg.setValue('inherit');
          redrawAll();
          commit();
        },
        drawPreview: (canvas, bg) => {
          const sample = { ...zine, background: bg };
          renderPageToCanvas(sample, selected, 132 * dprNow(), { target: 'screen', getImage: imageFor }, canvas);
          const { widthMm: W, heightMm: H } = size();
          canvas.style.width = '132px';
          canvas.style.height = `${Math.round((132 * H) / W)}px`;
        },
      }),
    );
    return h(
      'div',
      { class: 'group' },
      h('p', { class: 'field-label', text: 'Background' }),
      seg,
      h('div', { class: 'row bg-row' }, note, open),
    );
  }

  function proControls() {
    const item = (feature, ic, label, onUse) => {
      const b = h('button', { class: 'chip pro-chip', type: 'button' }, icon(ic, 16), h('span', { text: label }));
      if (!app.isAllowed(feature)) {
        b.classList.add('locked');
        b.appendChild(h('span', { class: 'lock-ic' }, icon('lock', 14)));
      }
      b.addEventListener('click', () => (app.isAllowed(feature) ? onUse() : app.openUpgrade()));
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
        item('layout.change', 'layout', 'Change layout', soon),
        item('layout.swap', 'swap', 'Swap photo/text sides', () => {
          zine = swapLayout(zine);
          buildSpread();
          buildPanel();
          zine.pages.forEach((_, i) => markThumb(i + 1));
          commit();
          toast('Photo and text sides swapped');
        }),
        item('layout.custom', 'custom', 'Custom layout', soon),
      ),
    );
  }

  // ------------------------------------------------------------ strip
  function buildStrip() {
    strip.textContent = '';
    thumbs.clear();
    spreads.forEach((sp, i) => {
      const label = sp.length === 1 ? (sp[0] === 1 ? 'Cover' : 'Back') : `${sp[0]}–${sp[1]}`;
      const pages = h('span', { class: 'thumb-pages' });
      sp.forEach((p) => {
        const c = h('canvas', { 'aria-hidden': 'true' });
        thumbs.set(p, c);
        pages.appendChild(c);
      });
      const b = h(
        'button',
        { class: 'thumb', type: 'button', 'aria-label': sp.length === 1 ? (sp[0] === 1 ? 'Front cover' : 'Back cover') : `Pages ${label}` },
        pages,
        h('span', { class: 'thumb-label', text: label }),
      );
      b.addEventListener('click', () => goSpread(i));
      strip.appendChild(b);
    });
    paintThumbs([...thumbs.keys()]);
    syncStrip();
  }

  function syncStrip() {
    [...strip.children].forEach((b, i) => {
      if (i === spreadIdx) b.setAttribute('aria-current', 'true');
      else b.removeAttribute('aria-current');
    });
    strip.children[spreadIdx]?.scrollIntoView({ block: 'nearest', inline: 'nearest' });
  }

  function paintThumbs(pages) {
    const { widthMm: W, heightMm: H } = size();
    const thumbH = 54;
    const tw = Math.round(thumbH * (W / H));
    pages.forEach((p) => {
      const c = thumbs.get(p);
      if (!c) return;
      c.style.width = `${tw}px`;
      c.style.height = `${thumbH}px`;
      renderPageToCanvas(zine, p, tw * dprNow(), { target: 'thumb', getImage: imageFor }, c);
    });
  }

  function markThumb(p) {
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
  });
  const onHide = () => {
    if (document.visibilityState === 'hidden') flush();
  };
  document.addEventListener('visibilitychange', onHide);

  return {
    onProChange() {
      buildPanel();
    },
    async beforeLeave() {
      await flush();
    },
    destroy() {
      destroyed = true;
      ro.disconnect();
      offPreview();
      document.removeEventListener('visibilitychange', onHide);
      clearTimeout(thumbTimer);
      if (dirty) flush();
    },
  };
}
