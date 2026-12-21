// App shell: state, URL routing between screens, shared sheets.
// Ported from the demo's app.js; routing (D16a) and photo clean-up (D16b) are new.
import { h, icon, toast, openSheet, closeAllSheets, confirmDialog, promptDialog, reducedMotion } from '../ui/dom.ts';
import * as store from './storage.ts';
import { isAllowed, isProFeature, APP, FORMATS, TEXT_LIMITS, EMAIL_SIGN_IN, FREE_ZINE_LIMIT, FREE_EXPORTS_PER_MONTH, type FormatKey } from '../core/config.ts';
import { changeFormat, duplicateZine, imageIdsOf, formatLabel, type Zine } from '../core/model.ts';
import { printableOnly } from '../core/charset.ts';
import { copyImage, removeImage, useImageStore } from '../images/images.ts';
import { ensureFonts } from '../render/fonts.ts';
import { seedSamples, SAMPLE_NAMES } from './samples.ts';
import { loadProStatus, redeemKey, savedProKey } from './pro.ts';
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
import { THEMES, applyTheme, currentTheme } from './theme.ts';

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
let tourPending = false; // first visit: the tour starts when the library first opens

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

  openRedeem(): void {
    const id = `k-${Math.random().toString(36).slice(2, 7)}`;
    const input = h('input', { class: 'field', id, type: 'text', maxlength: 40, autocomplete: 'off', autocapitalize: 'characters', spellcheck: false, placeholder: 'ZM-XXXX-XXXX-XXXX-XXXX' });
    // Hyphens go in as the key is typed; pastes with or without them are reformatted.
    input.addEventListener('input', () => {
      const atEnd = input.selectionStart === input.value.length;
      const v = formatProKey(input.value);
      if (v !== input.value) {
        input.value = v;
        if (atEnd) input.setSelectionRange(v.length, v.length);
      }
    });
    const msg = h('p', { class: 'note', role: 'status' });
    const ok = h('button', { class: 'btn primary', type: 'submit' }, 'Unlock Pro');
    const cancel = h('button', { class: 'btn secondary', type: 'button' }, 'Cancel');
    const form = h(
      'form',
      { class: 'dialog-form' },
      h('p', { class: 'sheet-lede', text: 'Got a Pro key from a friend? Enter it here. One key works on two devices.' }),
      h('label', { class: 'field-label', for: id, text: 'Pro key' }),
      input,
      msg,
      h('div', { class: 'dialog-actions' }, cancel, ok),
    );
    const sheet = openSheet({ title: 'Enter a Pro key', className: 'dialog', body: form });
    cancel.addEventListener('click', () => sheet.close());
    form.addEventListener('submit', async (e) => {
      e.preventDefault();
      if (!input.value.trim()) return input.focus();
      ok.disabled = true;
      msg.textContent = 'Checking…';
      const r = await redeemKey(input.value);
      ok.disabled = false;
      if (!r.ok) {
        msg.textContent = r.message;
        return;
      }
      sheet.close();
      app.setPro(true);
      // Signed in already: link the new key to the account.
      void account.loadAccount().then((a) => a && account.refreshEntitlement());
      toast(`Pro unlocked (${r.devicesUsed} of ${r.maxDevices} devices used on this key)`);
    });
    input.focus();
  },

  /** True if another zine of the user's own may be made; otherwise says why. */
  createOrUpgrade(): boolean {
    if (app.isAllowed('zines.unlimited') || state.zinesCreated < FREE_ZINE_LIMIT) return true;
    toast(`Free includes ${FREE_ZINE_LIMIT} zine of your own, and it’s been used. Pro makes as many as you like.`, 'error');
    app.openUpgrade();
    return false;
  },

  /** The New buttons. */
  openNew(): void {
    if (tourActive() || app.createOrUpgrade()) void app.go('new');
  },

  /** The samples keep their layout on the free tier (D19). */
  sampleLayoutOrUpgrade(zine: Zine): boolean {
    if (!zine.sample || state.pro) return true;
    toast('Samples keep their layout on the free tier.');
    app.openUpgrade();
    return false;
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
        'This removes the zine and its photos from this device. It can’t be undone.' +
        (zine.sample || app.isAllowed('zines.unlimited') ? '' : ` Deleting doesn’t free your slot: free AmaaZine includes ${FREE_ZINE_LIMIT} zine of your own, ever.`),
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
    if (!app.createOrUpgrade()) return;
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
      let format: FormatKey = zine.format;
      let pageCount = zine.pageCount;
      let picked: { format: FormatKey; pageCount: number } | null = null;
      const card = (key: FormatKey, title: string, text: string) => {
        const b = h(
          'button',
          { class: 'list-item', type: 'button', 'data-format': key },
          h('span', { class: 'li-ic' }, icon(key === 'mini' ? 'fold' : 'book', 20)),
          h('span', { class: 'li-copy' }, h('span', { class: 'li-title', text: title }), h('span', { class: 'li-sub', text })),
        );
        b.addEventListener('click', () => {
          format = key;
          if (key === 'mini') pageCount = 8;
          sync();
        });
        return b;
      };
      const cards = [
        card('mini', 'Mini-zine', 'One sheet, 8 small pages. Fold it, make one cut, no staples.'),
        card('booklet', 'Stapled booklet', 'Sheets folded in half and stapled on the fold. Pages come in fours.'),
      ];
      const chips = FORMATS.booklet.pageCounts.map((n) => {
        const feature = `pages.${n}`;
        const b = h('button', { class: 'chip', type: 'button', 'aria-pressed': 'false' }, h('span', { text: `${n} pages` }));
        if (isProFeature(feature)) b.appendChild(h('span', { class: 'lock-ic' }, icon('lock', 14)));
        b.addEventListener('click', () => {
          if (!app.isAllowed(feature)) return app.openUpgrade();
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
        cards.forEach((c) => c.setAttribute('aria-pressed', String(c.dataset.format === format)));
        cards.forEach((c) => c.classList.toggle('selected', c.dataset.format === format));
        countRow.hidden = format !== 'booklet';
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
    if (!app.sampleLayoutOrUpgrade(zine)) return;
    const choice = await app.pickFormat(zine);
    if (!choice) return;
    const next = changeFormat(zine, choice.format, choice.pageCount).zine;
    await app.saveZine({ ...next, updatedAt: Date.now() });
    toast(choice.format === 'mini' ? 'Now a mini-zine' : `Now a ${choice.pageCount}-page booklet`);
    current?.api?.refresh?.(zine.id);
  },

  openMore(zine: Zine): void {
    const item = (ic: string, label: string, sub: string | null, fn: () => void) =>
      h(
        'button',
        { class: 'list-item', type: 'button', onClick: () => (sheet.close(), fn()) },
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
        item('pages', 'Change format', `${zine.format === 'mini' ? 'Mini-zine' : 'Booklet'} · ${zine.pageCount} pages`, () => app.changeFormatFlow(zine)),
        item('copy', 'Duplicate', 'Copies pages and photos', () => app.duplicateFlow(zine)),
        item('fold', 'How to fold', zine.format === 'mini' ? 'Step by step in 3D' : null, () => app.openFoldHelp(zine.format, zine)),
      ),
    });
  },

  // ---------------------------------------------------------- sheets
  openUpgrade(): void {
    const feat = (ic: string, title: string, text: string) =>
      h(
        'li',
        { class: 'feat' },
        h('span', { class: 'feat-ic' }, icon(ic, 20)),
        h('span', { class: 'li-copy' }, h('span', { class: 'li-title', text: title }), h('span', { class: 'li-sub', text })),
      );
    const upgrade = h('button', { class: 'btn primary wide', type: 'button' }, icon('sparkle', 18), h('span', { text: 'Upgrade' }));
    upgrade.addEventListener('click', () => toast('Buying Pro is coming soon'));
    const haveKey = h('button', { class: 'btn secondary wide', type: 'button', text: 'I have a Pro key' });
    haveKey.addEventListener('click', () => (sheet.close(), app.openRedeem()));
    const later = h('button', { class: 'btn secondary wide', type: 'button', text: 'Not now' });
    const sheet = openSheet({
      title: `${APP.name} Pro`,
      className: 'upgrade',
      body: [
        h('p', { class: 'sheet-lede', text: 'More room for bigger ideas.' }),
        h(
          'ul',
          { class: 'feats' },
          feat('plus', 'Unlimited zines and exports', `Free includes ${FREE_ZINE_LIMIT} zine of your own and ${FREE_EXPORTS_PER_MONTH} PDFs a month`),
          feat('book', 'Longer booklets', '12, 16 and 20 pages'),
          feat('layout', 'More layouts', 'Alternate photo and text arrangements (coming soon)'),
          feat('custom', 'Custom layouts', 'Resize and move photo and text slots (coming soon)'),
          feat('pages', 'A3 and A5 sheets', 'Big-format zines and pocket sizes'),
          feat('dots', 'Dot grid and paper controls', 'Dot backgrounds, grid spacing, ink colour and strength'),
        ),
        h('div', { class: 'stack' }, upgrade, ...(state.pro ? [] : [haveKey]), later),
      ],
    });
    later.addEventListener('click', () => sheet.close());
  },

  openMenu(): void {
    const memory = store.storageMode() === 'memory';
    // The redeemed friend key, with a copy button (filled in once read).
    const keyRow = h('div', { class: 'list-item key-row', hidden: true });
    if (state.pro) {
      void savedProKey().then((key) => {
        if (!key) return;
        const copy = h('button', { class: 'btn secondary sm', type: 'button', 'aria-label': 'Copy Pro key' }, icon('copy', 16), h('span', { text: 'Copy' }));
        copy.addEventListener('click', async () => {
          try {
            await navigator.clipboard.writeText(key);
            toast('Pro key copied');
          } catch {
            toast('Couldn’t copy. Select the key and copy it instead.', 'error');
          }
        });
        keyRow.append(
          h('span', { class: 'li-ic' }, icon('lock', 20)),
          h('span', { class: 'li-copy' }, h('span', { class: 'li-title', text: 'Your Pro key' }), h('span', { class: 'li-sub key-code', text: key })),
          copy,
        );
        keyRow.hidden = false;
      });
    }
    const acctTitle = h('span', { class: 'li-title', text: 'Sign in to your Pro account' });
    const acctSub = h('span', { class: 'li-sub', text: `${EMAIL_SIGN_IN ? 'Email or Google' : 'With Google'}. Free use needs no account.` });
    void account.loadAccount().then((a) => {
      if (!a) return;
      acctTitle.textContent = 'Your account';
      acctSub.textContent = a.email;
    });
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
                h('span', { class: 'theme-sw', 'aria-hidden': 'true' }, ...t.swatch.map((c) => h('i', { style: { background: c } }))),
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
        h(
          'div',
          { class: 'list' },
          h(
            'button',
            { class: 'list-item', type: 'button', onClick: () => (sheet.close(), app.openUpgrade()) },
            h('span', { class: 'li-ic' }, icon('lock', 20)),
            h('span', { class: 'li-copy' }, h('span', { class: 'li-title', text: 'What’s in Pro' })),
          ),
          h(
            'button',
            { class: 'list-item', type: 'button', onClick: () => (sheet.close(), app.openRedeem()) },
            h('span', { class: 'li-ic' }, icon('sparkle', 20)),
            h('span', { class: 'li-copy' }, h('span', { class: 'li-title', text: state.pro ? 'Pro is unlocked' : 'Enter a Pro key' }), h('span', { class: 'li-sub', text: state.pro ? 'Thanks for supporting AmaaZine' : 'Got one from a friend?' })),
          ),
          keyRow,
          h(
            'button',
            { class: 'list-item', type: 'button', 'data-testid': 'account-row', onClick: () => (sheet.close(), void app.openAccount()) },
            h('span', { class: 'li-ic' }, icon('shield', 20)),
            h('span', { class: 'li-copy' }, acctTitle, acctSub),
          ),
          replay,
          restore,
        ),
        h(
          'div',
          { class: 'privacy-card' },
          h('span', { class: 'li-ic' }, icon('shield', 20)),
          h(
            'div',
            {},
            h('p', { class: 'li-title', text: 'Private by design' }),
            h('p', { class: 'li-sub', text: 'Your zines and photos are stored in this browser only. Nothing is uploaded, and PDFs are made on this device.' }),
            memory ? h('p', { class: 'li-sub warn-text', text: 'This browser isn’t letting the app save, so your zines last only until you close this page.' }) : null,
          ),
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
    if (format === 'mini' && zine) {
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
      title: format === 'mini' ? 'How to fold a mini-zine' : 'How to fold a booklet',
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

function titleFor(name: ScreenName, p: Params): string {
  const z = app.zine(p.id);
  const label: Record<ScreenName, string> = { landing: '', home: 'Library', new: 'New zine', editor: 'Edit', preview: 'Preview', export: 'Export' };
  if (name === 'landing') return `${APP.name}: make a printable zine`;
  if (name === 'home') return `Library · ${APP.name}`;
  return [z?.name, label[name], APP.name].filter(Boolean).join(' · ');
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
  let firstRun = false;
  if (!zines.length && !seeded) {
    firstRun = true;
    loading.querySelector('.boot-text')!.textContent = 'Setting up three sample zines…';
    try {
      zines = await seedSamples();
      await store.setMeta('seeded', true);
    } catch (e) {
      console.error('seeding failed', e);
    }
  }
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
  void app.collectPhotos();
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
