// Home / Library: 3D carousel of the user's zines.
import { h, icon, fab, reducedMotion } from './dom.js';
import { buildZineObject, paintCover, spineColor } from './zine3d.js';
import { formatLabel, zinePageSize } from '../model.js';
import { preloadPreviews, onPreviewLoaded } from '../images.js';
import { APP } from '../config.js';

export async function mount(host, params, app) {
  let items = [];
  let views = []; // { zine, el, canvas, edit, w, painted }
  let pos = 0;
  let centerIdx = -1;
  let slotW = 200;
  let cardH = 360;
  let raf = 0;
  let searchOpen = false;

  // ------------------------------------------------------------ top bar
  const searchInput = h('input', {
    class: 'search-input',
    type: 'search',
    placeholder: 'Search your zines',
    'aria-label': 'Search your zines',
    autocomplete: 'off',
    id: 'home-search',
  });
  const brand = h(
    'div',
    { class: 'brand' },
    h('span', { class: 'logo', 'aria-hidden': 'true' }, icon('logo', 22)),
    h('span', { class: 'brand-name', text: APP.name }),
  );
  const searchBtn = fab('search', 'Search', () => toggleSearch(true), 'icon-btn');
  const closeSearchBtn = fab('close', 'Close search', () => toggleSearch(false), 'icon-btn');
  const searchBox = h('div', { class: 'search-box', hidden: true }, icon('search', 18), searchInput, closeSearchBtn);
  const menuBtn = fab('menu', 'Menu', () => app.openMenu(), 'icon-btn');
  const topbar = h('header', { class: 'topbar' }, brand, searchBox, h('div', { class: 'top-actions' }, searchBtn, menuBtn));

  // ------------------------------------------------------------ title
  const titleEl = h('h1', { class: 'home-title', id: 'home-title' });
  const metaText = h('span');
  const sampleChip = h('span', { class: 'chip-sample', text: 'Sample' });
  const metaEl = h('p', { class: 'home-meta' }, icon('pages', 16), metaText, sampleChip);
  const titleWrap = h('div', { class: 'home-head', 'aria-live': 'polite' }, titleEl, metaEl);

  // ------------------------------------------------------------ carousel
  const stage = h('div', { class: 'c-stage' });
  const track = h('div', { class: 'c-track' });
  const scroller = h(
    'div',
    {
      class: 'c-scroller',
      tabindex: '0',
      role: 'group',
      'aria-roledescription': 'carousel',
      'aria-label': 'Your zines. Use left and right arrow keys to browse, Enter to open.',
    },
    track,
  );
  const empty = h('div', { class: 'c-empty', hidden: true });
  const carousel = h('section', { class: 'carousel' }, stage, scroller, empty);

  // ------------------------------------------------------------ actions
  const moreBtn = actionBtn('more', 'More', () => current() && app.openMore(current()));
  const exportBtn = actionBtn('share', 'Export', () => current() && app.go('export', { id: current().id, from: 'home' }));
  const deleteBtn = actionBtn('trash', 'Delete', () => current() && app.deleteZineFlow(current()));
  const newBtn = actionBtn('plus', 'New', () => app.go('new'));
  const actions = h('div', { class: 'home-actions' }, moreBtn, exportBtn, deleteBtn, newBtn);

  const privacy = h(
    'p',
    { class: 'privacy' },
    icon('shield', 16),
    h('span', { text: 'Your photos stay on this device. Nothing is uploaded.' }),
  );

  const screen = h('main', { class: 'screen home' }, topbar, titleWrap, carousel, actions, privacy);
  host.appendChild(screen);

  function actionBtn(name, label, onClick) {
    return h(
      'div',
      { class: 'action' },
      h('button', { class: 'fab', type: 'button', 'aria-label': label, onClick }, icon(name)),
      h('span', { class: 'action-label', 'aria-hidden': 'true', text: label }),
    );
  }

  const current = () => items[centerIdx] || null;

  // ------------------------------------------------------------ build
  function filtered() {
    const q = (app.state.search || '').trim().toLowerCase();
    const all = app.state.zines.slice().sort((a, b) => a.createdAt - b.createdAt);
    return q ? all.filter((z) => z.name.toLowerCase().includes(q)) : all;
  }

  function build(focusId) {
    items = filtered();
    stage.textContent = '';
    track.textContent = '';
    views = [];
    const hasAny = app.state.zines.length > 0;
    empty.hidden = items.length > 0;
    scroller.hidden = items.length === 0;
    [moreBtn, exportBtn, deleteBtn].forEach((a) => (a.querySelector('button').disabled = items.length === 0));
    titleWrap.hidden = !hasAny;
    if (!items.length) {
      renderEmpty(hasAny);
      titleEl.textContent = hasAny ? 'No matches' : 'Your zines';
      metaText.textContent = hasAny ? 'Try another word' : 'Nothing here yet';
      sampleChip.hidden = true;
      centerIdx = -1;
      return;
    }
    items.forEach((zine, i) => {
      const v = buildZineObject(zine, { onEdit: (z) => app.go('editor', { id: z.id }) });
      v.zine = zine;
      v.el.style.setProperty('--spine', spineColor(zine));
      stage.appendChild(v.el);
      views.push(v);
      track.appendChild(h('div', { class: 'c-slot', 'data-i': i, 'aria-hidden': 'true' }));
    });
    layout();
    let start = items.length - 1;
    const want = focusId || params.focusId;
    if (want) {
      const i = items.findIndex((z) => z.id === want);
      if (i >= 0) start = i;
    } else if (items.every((z) => z.sample)) {
      start = Math.floor(items.length / 2); // first visit: sit in the middle of the samples
    } else {
      // most recently edited
      let best = 0;
      items.forEach((z, i) => {
        if (z.updatedAt > items[best].updatedAt) best = i;
      });
      start = best;
    }
    scroller.scrollLeft = start * slotW;
    pos = start;
    update(true);
    preloadPreviews(items.map((z) => z.pages[0]?.photo?.imageId)).then(() => repaintAll());
  }

  function renderEmpty(hasAny) {
    empty.textContent = '';
    if (hasAny) {
      empty.append(h('p', { class: 'empty-text', text: 'No zines match that search.' }));
      return;
    }
    empty.append(
      h('div', { class: 'empty-zine', 'aria-hidden': 'true' }, icon('plus', 28)),
      h('p', { class: 'empty-title', text: 'No zines yet' }),
      h('p', { class: 'empty-text', text: 'Pick a format, add photos and a few words, then print and fold.' }),
      h('button', { class: 'btn light', type: 'button', onClick: () => app.go('new') }, icon('plus', 18), 'Make a zine'),
    );
  }

  function layout() {
    const rect = carousel.getBoundingClientRect();
    cardH = Math.max(180, Math.min(rect.height * 0.8, 460, rect.width * 1.05));
    const baseW = cardH * 0.707;
    slotW = Math.round(baseW * 1.06);
    const pad = Math.max(0, (rect.width - slotW) / 2);
    track.style.paddingLeft = `${pad}px`;
    track.style.paddingRight = `${pad}px`;
    track.querySelectorAll('.c-slot').forEach((s) => (s.style.width = `${slotW}px`));
    views.forEach((v) => {
      const { widthMm, heightMm } = zinePageSize(v.zine);
      const w = Math.round(cardH * (widthMm / heightMm));
      v.el.style.width = `${w}px`;
      v.el.style.height = `${Math.round(cardH)}px`;
      v.el.style.marginLeft = `${-w / 2}px`;
      if (v.w !== w) {
        v.w = w;
        v.painted = false;
      }
    });
  }

  function repaintAll() {
    views.forEach((v) => {
      v.painted = false;
      v.el.style.setProperty('--spine', spineColor(v.zine));
    });
    update(true);
  }

  // x offset for an item d slots from the centre
  function offsetX(d) {
    const a = Math.abs(d);
    const s = Math.sign(d);
    const near = slotW;
    const far = slotW * 0.86;
    return s * (a <= 1 ? a * near : near + (a - 1) * far);
  }

  function update(force = false) {
    raf = 0;
    if (!items.length || !views.length) return;
    const motion = !reducedMotion();
    views.forEach((v, i) => {
      const d = i - pos;
      const a = Math.abs(d);
      if (a > 3.6) {
        if (v.visible !== false) {
          v.el.style.visibility = 'hidden';
          v.visible = false;
        }
        return;
      }
      if (v.visible === false) {
        v.el.style.visibility = '';
        v.visible = true;
      }
      if (!v.painted) {
        paintCover(v.zine, v.canvas, v.w);
        v.painted = true;
      }
      const scale = 1 - 0.14 * Math.min(a, 2.5);
      const ry = motion ? Math.max(-2, Math.min(2, -d)) * 9 : 0;
      v.el.style.transform = `translateX(${offsetX(d).toFixed(2)}px) rotateY(${ry.toFixed(2)}deg) scale(${scale.toFixed(4)})`;
      v.el.style.zIndex = String(100 - Math.round(a * 10));
      v.el.style.setProperty('--dim', Math.min(a, 2) * 0.14);
      v.el.style.opacity = a > 2.6 ? String(Math.max(0, 1 - (a - 2.6))) : '1';
    });
    const ci = Math.max(0, Math.min(items.length - 1, Math.round(pos)));
    if (ci !== centerIdx || force) {
      centerIdx = ci;
      views.forEach((v, i) => {
        v.el.classList.toggle('is-center', i === ci);
        if (v.edit) v.edit.tabIndex = i === ci ? 0 : -1;
      });
      const z = items[ci];
      titleEl.textContent = z.name;
      metaText.textContent = `${z.pageCount} pages · ${formatLabel(z)}`;
      sampleChip.hidden = !z.sample;
      titleWrap.classList.remove('swap');
      void titleWrap.offsetWidth;
      titleWrap.classList.add('swap');
    }
  }

  const schedule = () => {
    if (!raf) raf = requestAnimationFrame(() => update());
  };

  function goTo(i, smooth = true) {
    if (!items.length) return;
    const t = Math.max(0, Math.min(items.length - 1, i));
    scroller.scrollTo({ left: t * slotW, behavior: smooth && !reducedMotion() ? 'smooth' : 'auto' });
  }

  scroller.addEventListener('scroll', () => {
    pos = scroller.scrollLeft / slotW;
    schedule();
  });

  // Tap: centre opens the 3D preview, a side zine scrolls to it.
  let suppressClick = false;
  scroller.addEventListener('click', (e) => {
    if (suppressClick) {
      suppressClick = false;
      return;
    }
    const v = views[centerIdx];
    if (!v) return;
    const r = v.el.getBoundingClientRect();
    if (e.clientX >= r.left && e.clientX <= r.right && e.clientY >= r.top && e.clientY <= r.bottom) {
      app.go('preview', { id: v.zine.id, from: 'home' });
      return;
    }
    const cx = r.left + r.width / 2;
    goTo(centerIdx + (e.clientX < cx ? -1 : 1));
  });

  scroller.addEventListener('keydown', (e) => {
    if (e.key === 'ArrowRight') {
      e.preventDefault();
      goTo(centerIdx + 1);
    } else if (e.key === 'ArrowLeft') {
      e.preventDefault();
      goTo(centerIdx - 1);
    } else if (e.key === 'Home') {
      e.preventDefault();
      goTo(0);
    } else if (e.key === 'End') {
      e.preventDefault();
      goTo(items.length - 1);
    } else if (e.key === 'Enter' || e.key === ' ') {
      e.preventDefault();
      if (current()) app.go('preview', { id: current().id, from: 'home' });
    }
  });

  // Mouse drag (touch and trackpads scroll natively).
  let drag = null;
  scroller.addEventListener('pointerdown', (e) => {
    if (e.pointerType !== 'mouse' || e.button !== 0) return;
    drag = { x: e.clientX, left: scroller.scrollLeft, moved: 0, lastX: e.clientX, lastT: performance.now(), v: 0 };
  });
  window.addEventListener('pointermove', onDragMove);
  window.addEventListener('pointerup', onDragEnd);
  function onDragMove(e) {
    if (!drag) return;
    const dx = e.clientX - drag.x;
    drag.moved = Math.max(drag.moved, Math.abs(dx));
    if (drag.moved > 4) {
      scroller.classList.add('dragging');
      scroller.scrollLeft = drag.left - dx;
      const now = performance.now();
      drag.v = (e.clientX - drag.lastX) / Math.max(1, now - drag.lastT);
      drag.lastX = e.clientX;
      drag.lastT = now;
    }
  }
  function onDragEnd() {
    if (!drag) return;
    const d = drag;
    drag = null;
    if (d.moved > 4) {
      suppressClick = true;
      setTimeout(() => (suppressClick = false), 50);
      const fling = -d.v * 6; // px/ms -> slots
      const target = Math.round(scroller.scrollLeft / slotW + fling / 10);
      scroller.classList.remove('dragging');
      goTo(target);
    }
  }

  // Mouse wheel: one notch, one zine.
  let wheelLock = 0;
  scroller.addEventListener(
    'wheel',
    (e) => {
      if (Math.abs(e.deltaX) > Math.abs(e.deltaY)) return; // trackpad sideways: native
      e.preventDefault();
      const now = performance.now();
      if (now < wheelLock || Math.abs(e.deltaY) < 4) return;
      wheelLock = now + 260;
      goTo(centerIdx + (e.deltaY > 0 ? 1 : -1));
    },
    { passive: false },
  );

  // ------------------------------------------------------------ search
  function toggleSearch(open) {
    searchOpen = open;
    searchBox.hidden = !open;
    brand.hidden = open;
    searchBtn.hidden = open;
    if (open) setTimeout(() => searchInput.focus(), 20);
    else {
      searchInput.value = '';
      if (app.state.search) {
        app.state.search = '';
        build(current()?.id);
      }
    }
  }
  searchInput.addEventListener('input', () => {
    app.state.search = searchInput.value;
    build();
  });
  searchInput.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') toggleSearch(false);
  });
  if (app.state.search) {
    searchInput.value = app.state.search;
    toggleSearch(true);
  }

  // Arrow keys browse from anywhere on this screen (not while typing or in a sheet).
  const onDocKey = (e) => {
    if (e.defaultPrevented || document.querySelector('.backdrop')) return;
    const t = e.target;
    if (t === scroller || t.closest?.('input, textarea, [contenteditable]')) return;
    if (e.key === 'ArrowRight') {
      e.preventDefault();
      goTo(centerIdx + 1);
    } else if (e.key === 'ArrowLeft') {
      e.preventDefault();
      goTo(centerIdx - 1);
    }
  };
  document.addEventListener('keydown', onDocKey);

  const ro = new ResizeObserver(() => {
    const keep = pos;
    layout();
    scroller.scrollLeft = Math.round(keep) * slotW;
    pos = Math.round(keep);
    update(true);
  });
  ro.observe(carousel);
  const offPreview = onPreviewLoaded(() => repaintAll());

  build(params.focusId);

  return {
    refresh(focusId) {
      build(focusId || current()?.id);
    },
    destroy() {
      ro.disconnect();
      offPreview();
      document.removeEventListener('keydown', onDocKey);
      window.removeEventListener('pointermove', onDragMove);
      window.removeEventListener('pointerup', onDragEnd);
      cancelAnimationFrame(raf);
    },
  };
}
