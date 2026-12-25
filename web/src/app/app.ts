// App shell: state, URL routing between screens, shared sheets.
// Ported from the demo's app.js; routing (D16a) and photo clean-up (D16b) are new.
import { h, icon, toast, openSheet, closeAllSheets, confirmDialog, promptDialog, reducedMotion, segmented } from '../ui/dom.ts';
import * as store from './storage.ts';
import { isAllowed, isProFeature, APP, FORMATS, TEXT_LIMITS, type FormatKey } from '../core/config.ts';
import { changeFormat, duplicateZine, imageIdsOf, formatLabel, type Zine } from '../core/model.ts';
import { printableOnly } from '../core/charset.ts';
import { copyImage, removeImage, useImageStore } from '../images/images.ts';
import { ensureFonts } from '../render/fonts.ts';
import { seedSamples, SAMPLE_NAMES } from './samples.ts';
import { loadProStatus } from './pro.ts';
import * as account from './account.ts';
import { openAccount, openSignIn, welcome } from '../ui/account.ts';
import { formatProKey } from '../core/prokey.ts';
import { foldSteps } from '../ui/diagrams.ts';
import { formatRoute, parseRoute, type From, type Route } from './router.ts';
import * as landing from '../ui/landing.ts';
import * as home from '../ui/home.ts';
import * as newZine from '../ui/newzine.ts';
import * as editor from '../ui/editor.ts';
import * as preview from '../ui/preview.ts';
import * as exporter from '../ui/export.ts';
import { startTour, tourActive, tourWentTo } from '../ui/tour.ts';
import { THEMES, applyMode, applyTheme, currentMode, currentTheme, type Mode, type Theme } from './theme.ts';
import { applyToolbar, currentToolbar, type ToolbarStyle } from './toolbar.ts';
import { count } from './analytics.ts';
import { usageStatsNotice, usageStatsSwitch } from '../ui/usagestats.ts';
import { RELEASES, SEEN_KEY, unseenReleases, type Release } from './whatsnew.ts';
import { openWhatsNew } from '../ui/whatsnew.ts';

export type ScreenName = Route['name'];

export interface Params {
  id?: string;
  page?: number;
  from?: From;
  focusId?: string; // library: which zine to centre (not part of the URL)
}

export interface ScreenApi {
  refresh?: (focusId?: string) => void;
  onProChange?: () => void;
  beforeLeave?: () => Promise<void>;
  destroy: () => void;
}

export interface ScreenModule {
  mount: (host: HTMLElement, params: Params, app: App) => Promise<ScreenApi>;
}

export interface GoOptions {
  replace?: boolean; // replace the history entry instead of adding one
  fromPop?: boolean; // the browser already changed the URL (Back/Forward)
}

/** How deep a screen sits in the flow, to pick the slide direction. */
const DEPTH: Record<ScreenName, number> = { landing: 0, home: 1, new: 2, editor: 2, preview: 3, export: 4 };

const screens: Record<ScreenName, ScreenModule> = { landing, home, new: newZine, editor, preview, export: exporter };

interface State {
  zines: Zine[];
  pro: boolean;
  search: string;
  zinesCreated: number; // zines of the user's own ever made here (samples don't count)
}

// Pro is true only when a signed Pro pass for this browser is stored
// (app/pro.ts). The demo's "Unlock Pro" switch was removed before the site
// went live (D17).
const state: State = { zines: [], pro: false, search: '', zinesCreated: 0 };
let root: HTMLElement;
let current: { name: ScreenName; host: HTMLElement; api: ScreenApi | null } | null = null;
let navToken = 0;
let samplesPending = false; // first visit: the samples are drawn when the app first opens, so the front page shows at once
let tourPending = false; // first visit: the tour starts when the library first opens
let news: readonly Release[] = []; // told when the front page or the library next opens

function routeFor(name: ScreenName, p: Params): Route {
  switch (name) {
    case 'landing':
      return { name: 'landing' };
    case 'home':
      return { name: 'home' };
    case 'new':
      return { name: 'new' };
    case 'editor':
      return p.page && p.page > 1 ? { name: 'editor', id: p.id!, page: p.page } : { name: 'editor', id: p.id! };
    case 'preview': {
      const r: Route = { name: 'preview', id: p.id! };
      if (p.page && p.page > 1) r.page = p.page;
      if (p.from && p.from !== 'home') r.from = p.from;
      return r;
    }
    case 'export':
      return p.from && p.from !== 'home' ? { name: 'export', id: p.id!, from: p.from } : { name: 'export', id: p.id! };
  }
}

function paramsFor(r: Route): Params {
  if (r.name === 'landing' || r.name === 'home' || r.name === 'new') return {};
  return { ...r };
}

export const app = {
  state,

  zine(id: string | undefined): Zine | null {
    return state.zines.find((z) => z.id === id) || null;
  },

  isAllowed(feature: string): boolean {
    return isAllowed(feature, state.pro);
  },

  /** Pro just changed (a key was redeemed): redraw the open screen. */
  setPro(pro: boolean): void {
    state.pro = pro;
    current?.api?.onProChange?.();
  },

  /** Pro from a friend key on this browser, or from the signed-in account. */
  async syncPro(): Promise<void> {
    const [device, acct] = await Promise.all([loadProStatus(), account.loadAccount()]);
    const pro = device.pro || Boolean(acct?.pro);
    if (pro !== state.pro) app.setPro(pro);
  },

  async openAccount(): Promise<void> {
    const current = await account.loadAccount();
    const changed = () => app.syncPro();
    if (current) openAccount(current, changed);
    else openSignIn(changed);
  },

  /** The New buttons. */
  openNew(): void {
    void app.go('new');
  },

  /** Only what is missing, so there are never more than three samples. */
  async addMissingSamples(): Promise<Zine[]> {
    const have = state.zines.filter((z) => z.sample);
    const names = new Set(have.map((z) => z.name));
    const missing = SAMPLE_NAMES.filter((n) => !names.has(n)).slice(0, Math.max(0, SAMPLE_NAMES.length - have.length));
    if (!missing.length) return [];
    const made = await seedSamples(undefined, missing);
    state.zines.push(...made);
    return made;
  },

  async addZine(zine: Zine): Promise<void> {
    state.zines.push(zine);
    await store.putZine(zine);
    if (!zine.sample) {
      state.zinesCreated += 1;
      await store.setMeta('zinesCreated', state.zinesCreated);
    }
    void store.requestPersistence();
  },

  async saveZine(zine: Zine): Promise<void> {
    const copy = JSON.parse(JSON.stringify(zine)) as Zine;
    const i = state.zines.findIndex((z) => z.id === zine.id);
    if (i >= 0) state.zines[i] = copy;
    else state.zines.push(copy);
    await store.putZine(copy);
  },

  async go(name: ScreenName, params: Params = {}, opts: GoOptions = {}): Promise<void> {
    const token = ++navToken;
    if (current?.api?.beforeLeave) {
      try {
        await current.api.beforeLeave();
      } catch {
        // keep going
      }
    }
    if (token !== navToken) return;
    closeAllSheets();
    if (!opts.fromPop) {
      const url = formatRoute(routeFor(name, params));
      const here = location.pathname + location.search;
      if (opts.replace || !current) history.replaceState(null, '', url);
      else if (url !== here) history.pushState(null, '', url);
    }
    const prev = current;
    // Forward slides in from the right; going back slides the old screen out to the right (Penpot: motion, screen forward).
    const back = Boolean(prev) && DEPTH[name] < DEPTH[prev!.name];
    const host = h('div', { class: `screen-host enter ${back ? 'is-back' : 'is-fwd'}` });
    root.appendChild(host);
    if (prev) {
      try {
        prev.api?.destroy?.();
      } catch (e) {
        console.error(e);
      }
      prev.host.classList.add('leave', back ? 'to-right' : 'to-left');
      setTimeout(() => prev.host.remove(), reducedMotion() ? 100 : 260);
    }
    current = { name, host, api: null };
    if (prev?.name !== name) count({ name: 'screen', screen: name });
    usageStatsNotice(name);
    if (name !== 'landing') await firstSamples();
    let api: ScreenApi | null = null;
    try {
      api = await screens[name].mount(host, params, app);
    } catch (e) {
      console.error(e);
      toast('Something went wrong opening that screen.', 'error');
    }
    if (token !== navToken) {
      api?.destroy?.();
      host.remove();
      return;
    }
    current = { name, host, api };
    tourWentTo(name, Boolean(opts.fromPop));
    if (name === 'home' && tourPending) {
      tourPending = false;
      await startTour(app);
    }
    document.title = titleFor(name, params);
    requestAnimationFrame(() => host.classList.remove('enter'));
    // Not over a zine someone came to edit, preview or export.
    if (news.length && (name === 'home' || name === 'landing')) {
      openWhatsNew(news);
      news = [];
      void store.setMeta(SEEN_KEY, RELEASES[0]!.id);
    }
  },

  /** Delete stored photos that no zine uses any more (D16b). */
  async collectPhotos(zineId?: string): Promise<void> {
    try {
      const owners = await store.listImageOwners();
      const used = new Map(state.zines.map((z) => [z.id, new Set(imageIdsOf(z))]));
      for (const { id, zineId: owner } of owners) {
        if (zineId && owner !== zineId) continue;
        if (owner === 'pending') continue; // a Duplicate in progress
        if (!used.get(owner)?.has(id)) await removeImage(id);
      }
    } catch (e) {
      console.warn('[storage] photo clean-up failed', e);
    }
  },

  // ---------------------------------------------------------- library actions
  async deleteZineFlow(zine: Zine): Promise<void> {
    const ok = await confirmDialog({
      title: `Delete “${zine.name}”?`,
      message:
        'This removes the zine and its photos from this device. It can’t be undone.',
      confirmLabel: 'Delete',
      danger: true,
    });
    if (!ok) return;
    const i = state.zines.findIndex((z) => z.id === zine.id);
    const neighbour = state.zines.slice().sort((a, b) => a.createdAt - b.createdAt);
    const pos = neighbour.findIndex((z) => z.id === zine.id);
    const next = neighbour[pos + 1] || neighbour[pos - 1];
    if (i >= 0) state.zines.splice(i, 1);
    try {
      await store.deleteZine(zine.id);
    } catch (e) {
      console.error(e);
    }
    toast('Zine deleted');
    current?.api?.refresh?.(next?.id);
  },

  async duplicateFlow(zine: Zine): Promise<void> {
    const map: Record<string, string> = {};
    for (const id of imageIdsOf(zine)) {
      const copy = await copyImage(id, 'pending');
      if (copy) map[id] = copy;
    }
    const copy = duplicateZine(zine, map);
    delete copy.sample; // a copy is the user's own zine and uses a creation
    // re-point copied images at the new zine id
    for (const newId of Object.values(map)) {
      const rec = await store.getImage(newId);
      if (rec) await store.putImage({ ...rec, zineId: copy.id });
    }
    await app.addZine(copy);
    toast('Duplicated');
    current?.api?.refresh?.(copy.id);
  },

  async renameFlow(zine: Zine): Promise<void> {
    const v = await promptDialog({
      title: 'Rename zine',
      label: 'Name in your library',
      value: zine.name,
      maxLength: TEXT_LIMITS.name,
      clean: (s) => printableOnly(s).text,
    });
    if (!v) return;
    await app.saveZine({ ...zine, name: v, nameLinked: false, updatedAt: Date.now() });
    current?.api?.refresh?.(zine.id);
  },

  /**
   * Asks for a new format and page count. When pages with content would not
   * fit, names them and asks to confirm. Null when cancelled or unchanged.
   */
  pickFormat(zine: Zine): Promise<{ format: FormatKey; pageCount: number } | null> {
    return new Promise((resolve) => {
      // A single folio is a booklet of four pages; people pick it by name.
      let format: FormatKey = zine.format;
      let pageCount = zine.pageCount;
      let picked: { format: FormatKey; pageCount: number } | null = null;
      const isFolio = () => format === 'booklet' && pageCount === 4;
      const card = (key: FormatKey | 'folio', ic: string, title: string, text: string) => {
        const b = h(
          'button',
          { class: 'list-item', type: 'button', 'data-format': key },
          h('span', { class: 'li-ic' }, icon(ic, 20)),
          h('span', { class: 'li-copy' }, h('span', { class: 'li-title', text: title }), h('span', { class: 'li-sub', text })),
        );
        b.addEventListener('click', () => {
          if (key === 'folio') {
            format = 'booklet';
            pageCount = 4;
          } else {
            if (key !== 'booklet' || isFolio()) pageCount = 8;
            format = key;
          }
          sync();
        });
        return b;
      };
      const cards = [
        card('mini', 'fold', 'Mini-zine', 'One sheet, 8 small pages. Fold it, make one cut, no staples.'),
        card('booklet', 'book', 'Stapled booklet', 'Sheets folded in half and stapled on the fold. Pages come in fours.'),
        card('folio', 'book', 'Single folio', 'One sheet folded in half: four pages, printed on both sides.'),
        card('accordion', 'pages', 'Accordion', 'Eight tall panels in one long strip, folded back and forth.'),
        card('poster', 'image', 'Poster zine', 'A mini-zine with a big poster of your cover photo on the back.'),
      ];
      const chips = FORMATS.booklet.pageCounts.filter((n) => n >= 8).map((n) => {
        const feature = `pages.${n}`;
        const b = h('button', { class: 'chip', type: 'button', 'aria-pressed': 'false' }, h('span', { text: `${n} pages` }));
        if (isProFeature(feature)) b.appendChild(h('span', { class: 'lock-ic' }, icon('lock', 14)));
        b.addEventListener('click', () => {
          pageCount = n;
          sync();
        });
        b.dataset.n = String(n);
        return b;
      });
      const countRow = h('div', { class: 'group' }, h('p', { class: 'field-label', text: 'Pages' }), h('div', { class: 'chips wrap' }, chips));
      const apply = h('button', { class: 'btn primary wide', type: 'button', 'data-testid': 'apply-format', text: 'Change format' });
      apply.addEventListener('click', () => {
        picked = { format, pageCount };
        sheet.close();
      });
      const sync = () => {
        const chosen = isFolio() ? 'folio' : format;
        cards.forEach((c) => c.setAttribute('aria-pressed', String(c.dataset.format === chosen)));
        cards.forEach((c) => c.classList.toggle('selected', c.dataset.format === chosen));
        countRow.hidden = chosen !== 'booklet';
        chips.forEach((c) => {
          c.setAttribute('aria-pressed', String(Number(c.dataset.n) === pageCount));
          c.classList.toggle('locked', !app.isAllowed(`pages.${c.dataset.n}`));
        });
        apply.disabled = format === zine.format && pageCount === zine.pageCount;
      };
      const sheet = openSheet({
        title: 'Change format',
        body: [
          h('div', { class: 'list' }, cards),
          countRow,
          h('p', { class: 'note', text: 'The cover and back cover stay. Inner pages keep their order; extra pages are added blank before the back cover.' }),
          apply,
        ],
        onClose: async () => {
          if (!picked) return resolve(null);
          const lost = changeFormat(zine, picked.format, picked.pageCount).lostPages;
          if (lost.length) {
            const list = lost.length === 1 ? `Page ${lost[0]}` : `Pages ${lost.slice(0, -1).join(', ')} and ${lost[lost.length - 1]}`;
            const ok = await confirmDialog({
              title: 'Some pages won’t fit',
              message: `${list} ${lost.length === 1 ? 'has' : 'have'} content and will be removed.`,
              confirmLabel: 'Remove and change',
              danger: true,
            });
            if (!ok) return resolve(null);
          }
          resolve(picked);
        },
      });
      sync();
    });
  },

  /** Change format from the library (not undoable; the sheet asks first). */
  async changeFormatFlow(zine: Zine): Promise<void> {
    const choice = await app.pickFormat(zine);
    if (!choice) return;
    const next = changeFormat(zine, choice.format, choice.pageCount).zine;
    await app.saveZine({ ...next, updatedAt: Date.now() });
    toast(`Now ${formatName(next)}`);
    current?.api?.refresh?.(zine.id);
  },

  openMore(zine: Zine): void {
    const item = (ic: string, label: string, sub: string | null, fn: () => void, cls = '') =>
      h(
        'button',
        { class: `list-item ${cls}`, type: 'button', onClick: () => (sheet.close(), fn()) },
        h('span', { class: 'li-ic' }, icon(ic, 20)),
        h('span', { class: 'li-copy' }, h('span', { class: 'li-title', text: label }), sub ? h('span', { class: 'li-sub', text: sub }) : null),
      );
    const sheet = openSheet({
      title: zine.name,
      body: h(
        'div',
        { class: 'list' },
        item('edit', 'Edit pages', formatLabel(zine), () => app.go('editor', { id: zine.id })),
        item('book', 'Preview in 3D', null, () => app.go('preview', { id: zine.id, from: 'home' })),
        item('rename', 'Rename', null, () => app.renameFlow(zine)),
        item('pages', 'Change format', `${formatLabel(zine).split(' · ')[0]} · ${zine.pageCount} pages`, () => app.changeFormatFlow(zine)),
        item('copy', 'Duplicate', 'Copies pages and photos', () => app.duplicateFlow(zine)),
        item('fold', 'How to fold', zine.format === 'mini' || zine.format === 'poster' ? 'Step by step in 3D' : 'Step by step', () => app.openFoldHelp(zine.format, zine)),
        item('trash', 'Delete', 'Removes the zine and its photos from this device', () => void app.deleteZineFlow(zine), 'danger'),
      ),
    });
  },

  // ---------------------------------------------------------- sheets
  openMenu(): void {
    const memory = store.storageMode() === 'memory';
    const restore = h(
      'button',
      { class: 'list-item', type: 'button' },
      h('span', { class: 'li-ic' }, icon('copy', 20)),
      h('span', { class: 'li-copy' }, h('span', { class: 'li-title', text: 'Add the sample zines again' }), h('span', { class: 'li-sub', text: 'Three examples to explore' })),
    );
    const replay = h(
      'button',
      { class: 'list-item', type: 'button' },
      h('span', { class: 'li-ic' }, icon('book', 20)),
      h('span', { class: 'li-copy' }, h('span', { class: 'li-title', text: 'Replay the tour' }), h('span', { class: 'li-sub', text: 'Make a zine, step by step' })),
    );
    replay.addEventListener('click', () => (sheet.close(), void startTour(app)));
    const front = h(
      'button',
      { class: 'list-item', type: 'button', onClick: () => (sheet.close(), void app.go('landing')) },
      h('span', { class: 'li-ic' }, icon('fold', 20)),
      h('span', { class: 'li-copy' }, h('span', { class: 'li-title', text: 'Front page' }), h('span', { class: 'li-sub', text: 'What AmaaZine does, and the Android app' })),
    );
    const whatsNew = h(
      'button',
      { class: 'list-item', type: 'button', onClick: () => (sheet.close(), openWhatsNew()) },
      h('span', { class: 'li-ic' }, icon('sparkle', 20)),
      h('span', { class: 'li-copy' }, h('span', { class: 'li-title', text: 'What’s new' }), h('span', { class: 'li-sub', text: 'The latest changes to AmaaZine' })),
    );
    const modes = segmented({
      label: 'Day or night',
      options: [
        { value: 'auto', label: 'Match my device' },
        { value: 'day', label: 'Day' },
        { value: 'night', label: 'Night' },
      ],
      value: currentMode(),
      onChange: (v) => {
        modes.setValue(v);
        applyMode(v as Mode);
      },
    });
    const tools = segmented({
      label: 'Editor tools',
      options: [
        { value: 'tabs', label: 'Side panel' },
        { value: 'floating', label: 'Floating toolbar' },
      ],
      value: currentToolbar(),
      onChange: (v) => {
        tools.setValue(v);
        applyToolbar(v as ToolbarStyle);
      },
    });
    const sheet = openSheet({
      title: 'Menu',
      body: [
        h(
          'div',
          { class: 'theme-block' },
          h('p', { class: 'li-title', text: 'Colour theme' }),
          h(
            'div',
            { class: 'theme-grid', role: 'group', 'aria-label': 'Colour theme' },
            ...THEMES.map((t) => {
              const btn = h(
                'button',
                { class: 'theme-tile', type: 'button', 'aria-pressed': String(t.id === currentTheme().id), 'data-theme-id': t.id },
                matSwatch(t),
                h('span', { text: t.name }),
              );
              btn.addEventListener('click', () => {
                applyTheme(t.id, true);
                for (const b of document.querySelectorAll('.theme-tile')) b.setAttribute('aria-pressed', String(b === btn));
              });
              return btn;
            }),
          ),
        ),
        h('div', { class: 'theme-block' }, h('p', { class: 'li-title', text: 'Day or night' }), modes),
        h('div', { class: 'theme-block' }, h('p', { class: 'li-title', text: 'Editor tools' }), tools),
        h('div', { class: 'list' }, whatsNew, replay, restore, front),
        h(
          'div',
          { class: 'privacy-card' },
          h('span', { class: 'li-ic' }, icon('shield', 20)),
          h(
            'div',
            {},
            h('p', { class: 'li-title', text: 'Private by design' }),
            h('p', { class: 'li-sub', text: 'Your zines and photos are stored in this browser only. Nothing is uploaded, and PDFs are made on this device.' }),
            h('p', { class: 'li-sub', text: 'Clearing this browser’s data deletes your zines. Export a PDF of anything you want to keep.' }),
            memory ? h('p', { class: 'li-sub warn-text', text: 'This browser isn’t letting the app save, so your zines last only until you close this page.' }) : null,
          ),
        ),
        usageStatsSwitch(),
        h(
          'p',
          { class: 'version' },
          h('a', { href: '/privacy', target: '_blank', rel: 'noopener', text: 'Privacy policy' }),
          ' · ',
          h('a', { href: '/terms', target: '_blank', rel: 'noopener', text: 'Terms of use' }),
        ),
        h('p', { class: 'version', text: `${APP.name} · ${APP.version}` }),
      ],
    });
    restore.addEventListener('click', async () => {
      sheet.close();
      toast('Adding samples…');
      const made = await app.addMissingSamples();
      if (!made.length) return void toast('All three samples are already here');
      current?.api?.refresh?.(made[made.length - 1]?.id);
    });
  },

  /** Mini-zines get the 3D walkthrough; booklets (and fallbacks) get pictures. */
  async openFoldHelp(format: FormatKey, zine?: Zine): Promise<void> {
    if ((format === 'mini' || format === 'poster') && zine) {
      try {
        const mod = await import('../tutorial/foldsheet.ts');
        await mod.openFoldTutorial(app, zine);
        return;
      } catch (e) {
        console.error('[fold3d]', e);
      }
    }
    app.openFoldSteps2D(format);
  },

  openFoldSteps2D(format: FormatKey, note?: string): void {
    const steps = foldSteps(format);
    openSheet({
      title: format === 'mini' || format === 'poster' ? 'How to fold a mini-zine' : format === 'accordion' ? 'How to fold an accordion' : 'How to fold a booklet',
      className: 'fold-help',
      body: [
        note ? h('p', { class: 'note', text: note }) : null,
        h(
          'ol',
          { class: 'fold-steps' },
          steps.map((s, i) =>
            h(
              'li',
              { class: 'fold-step' },
              h('div', { class: 'diagram', html: s.svg }),
              h(
                'div',
                { class: 'fold-copy' },
                h('span', { class: 'step-n', text: String(i + 1) }),
                h('div', {}, h('p', { class: 'li-title', text: s.title }), h('p', { class: 'li-sub', text: s.text })),
              ),
            ),
          ),
        ),
      ],
    });
  },
};

export type App = typeof app;

/** A small mat in this theme's colours, with a sheet and two buttons on it. */
function matSwatch(t: Theme): HTMLElement {
  const [mat, ...rest] = t.swatch;
  return h('span', { class: 'theme-sw', 'aria-hidden': 'true', style: { background: mat } }, rest.map((c) => h('i', { style: { background: c } })));
}

/** "a mini-zine", "an accordion", "a 12-page booklet" */
function formatName(zine: Zine): string {
  if (zine.format === 'mini') return 'a mini-zine';
  if (zine.format === 'accordion') return 'an accordion';
  if (zine.format === 'poster') return 'a poster zine';
  return zine.pageCount === 4 ? 'a single folio' : `a ${zine.pageCount}-page booklet`;
}

function titleFor(name: ScreenName, p: Params): string {
  const z = app.zine(p.id);
  const label: Record<ScreenName, string> = { landing: '', home: 'Library', new: 'New zine', editor: 'Edit', preview: 'Preview', export: 'Export' };
  if (name === 'landing') return `${APP.name}: make a printable zine`;
  if (name === 'home') return `Library · ${APP.name}`;
  return [z?.name, label[name], APP.name].filter(Boolean).join(' · ');
}

let seeding: Promise<void> | null = null;

/** Draws and stores the sample zines, once, before the first screen of the app. */
function firstSamples(): Promise<void> {
  if (!samplesPending) return Promise.resolve();
  return (seeding ??= (async () => {
    const wait = h('div', { class: 'boot' }, h('span', { class: 'spinner light' }), h('p', { class: 'boot-text', text: 'Setting up three sample zines…' }));
    root.appendChild(wait);
    try {
      state.zines.push(...(await seedSamples()));
      await store.setMeta('seeded', true);
    } catch (e) {
      console.error('seeding failed', e);
    }
    samplesPending = false;
    wait.remove();
  })());
}

// ------------------------------------------------------------ boot
export async function boot(el: HTMLElement): Promise<void> {
  root = el;
  const loading = h('div', { class: 'boot' }, h('span', { class: 'spinner light' }), h('p', { class: 'boot-text', text: 'Opening your zines…' }));
  root.appendChild(loading);
  await store.initStorage();
  useImageStore(store.imageStore);
  await Promise.race([ensureFonts(), new Promise((r) => setTimeout(r, 2500))]);
  let zines: Zine[] = [];
  try {
    zines = await store.getAllZines();
  } catch (e) {
    console.error(e);
  }
  const seeded = await store.getMeta('seeded', false);
  const firstRun = !zines.length && !seeded;
  samplesPending = firstRun;
  state.zines = zines;
  // Installs from before the limit start from the zines they still have.
  const created = await store.getMeta<number | null>('zinesCreated', null);
  state.zinesCreated = created ?? zines.filter((z) => !z.sample).length;
  if (created === null) await store.setMeta('zinesCreated', state.zinesCreated);
  // Coming back from Google: finish before the router rewrites the address.
  let returned: Awaited<ReturnType<typeof account.finishRedirect>> = null;
  try {
    returned = await account.finishRedirect(location.href, (path) => history.replaceState(null, '', path));
    const device = await loadProStatus();
    state.pro = device.pro || Boolean((await account.loadAccount())?.pro);
  } catch (e) {
    console.warn('[pro] status check failed', e);
  }
  // Nothing to clean up on a first visit, and the samples' photos are about to come in.
  if (!firstRun) void app.collectPhotos();
  // A first visit has nothing to catch up on. Coming back from Google has its own message; the news waits.
  if (firstRun) await store.setMeta(SEEN_KEY, RELEASES[0]!.id);
  else if (!returned) news = unseenReleases(await store.getMeta<string | null>(SEEN_KEY, null));
  loading.remove();
  window.addEventListener('popstate', () => {
    const r = parseRoute(location.pathname, location.search);
    void app.go(r.name, paramsFor(r), { fromPop: true });
  });
  let r = parseRoute(location.pathname, location.search);
  if (returned && r.name === 'landing') r = { name: 'home' }; // back from Google: land in the library, not on the landing page
  await app.go(r.name, paramsFor(r), { replace: true });
  // First visit: the tour starts by itself (e2e tests switch it off).
  tourPending = firstRun && !localStorage.getItem('zm-no-tour');
  if (tourPending && r.name === 'home') {
    tourPending = false;
    await startTour(app);
  }
  if (returned) {
    if (returned.ok) welcome(returned);
    else toast(returned.message, 'error');
  }
  // Renew the account's pass once a day, without holding up the app.
  const renew = async () => {
    if (!(await account.refreshDue())) return;
    await account.refreshEntitlement();
    await app.syncPro();
  };
  void renew();
  window.addEventListener('online', () => void renew());
}

window.addEventListener('unhandledrejection', (e) => console.error('[zinemaker]', e.reason));
