// The first-run tour (D19): a spotlight over the real screens, 17 steps from
// the library to the exported PDF. Tapping the highlighted spot or "Next" does
// the same thing. The Android twin is app/lib/ui/tour/tour.dart: keep the
// steps the same. Targets are elements marked data-tour="<id>".
import { h, icon, openSheet } from './dom.ts';
import * as store from '../app/storage.ts';
import { FREE_ZINE_LIMIT, FREE_EXPORTS_PER_MONTH } from '../core/config.ts';
import type { App, Params, ScreenName } from '../app/app.ts';

type Screen = 'home' | 'soft' | 'new' | 'editor' | 'preview' | 'export';

interface Step {
  screen: Screen;
  target: string;
  title: string;
  text: string;
  page?: number; // editor page the step is about
  cardTop?: boolean; // keep the card at the top (the spotlight is big)
}

export const TOUR_STEPS: readonly Step[] = [
  { screen: 'home', target: 'library', title: 'Your library', text: 'Every zine you make lives here. Here are two samples. Open the one in front.' },
  { screen: 'soft', target: 'book', title: 'Flip through it', text: 'This is a flip-through preview of Soft Geometry. Use both arrows, swipe or the arrow keys to turn pages, then Next.', cardTop: true },
  { screen: 'home', target: 'new', title: 'Start a zine', text: 'Press New. We’ll make a third one together.' },
  { screen: 'new', target: 'format', title: 'Format and paper', text: 'A mini-zine is one sheet, 8 pages and one cut. The form is filled in for you.' },
  { screen: 'new', target: 'create', title: 'Create it', text: 'Press Create. It opens Field Notes, already filled in.' },
  { screen: 'editor', target: 'photo', title: 'The cover photo', text: 'Replace the photo here. This is optional.' },
  { screen: 'editor', target: 'cover-title', title: 'The cover title', text: 'Type here to change the words on the cover.' },
  { screen: 'editor', target: 'spread', title: 'Tap to edit', text: 'Tap the photo, the title or a box on the page and its tools show up in the settings. Done brings you back.' },
  { screen: 'editor', target: 'strip', title: 'Other pages', text: 'Pick a page in this strip to add photos and words to it.', page: 5 },
  { screen: 'editor', target: 'page-kind', title: 'Photo or text', text: 'Any inside page can hold a photo or words. The back cover can take a photo too.', page: 5 },
  { screen: 'editor', target: 'full-bleed', title: 'Margins or full page', text: 'Choose for each page, or use one choice on every page.', page: 4 },
  { screen: 'editor', target: 'add-box', title: 'Add your own boxes', text: 'Put extra text or photo boxes on any page, and give text its own font and colour. While you drag a box, guide lines show the page centre.', page: 4 },
  { screen: 'editor', target: 'editor-preview', title: 'Preview it', text: 'Press the book to flip through your zine.', page: 4 },
  { screen: 'preview', target: 'fold', title: 'How to fold', text: 'Press How to fold to watch it. Close it to come back to the tour.' },
  { screen: 'preview', target: 'to-export', title: 'Export', text: 'Happy with it? Press Export PDF.' },
  { screen: 'export', target: 'file-type', title: 'Pick a file type', text: 'PDF is best for printing. JPEG or PNG saves the same printable sheet as a picture.' },
  { screen: 'export', target: 'export-pdf', title: 'Save it', text: 'Press Export to save it. The tour’s export doesn’t use a free one. Next finishes without one.' },
];

const stepOf = (target: string): number => TOUR_STEPS.findIndex((s) => s.target === target);
const CREATE_STEP = stepOf('create');
const FOLD_STEP = stepOf('fold');
/** What covers the screen: sheets, dialogs and the fold tutorial. */
const COVERS = '.backdrop, .fold3d';

let app: App;
let step = -1;
let softId = '';
let fieldId = '';
let moving = false;
let foldOpen = false;
let raf = 0;
let layer: HTMLElement | null = null;
let shown = -1;

/** Set by the open editor so the tour can show a given page. */
let editorPage: ((page: number) => void) | null = null;
export const setEditorPage = (show: ((page: number) => void) | null): void => {
  editorPage = show;
};

export const tourActive = (): boolean => step >= 0;
export const onExportStep = (): boolean => step === TOUR_STEPS.length - 1;
/** Field Notes stays out of the library until the tour "creates" it. */
export const tourHiddenId = (): string => (tourActive() && step <= CREATE_STEP ? fieldId : '');
export const tourFocusId = (): string => (tourActive() && step <= 2 ? softId : '');
/** Field Notes: what Create opens during the tour. */
export const tourCreateTarget = (): string => (tourActive() ? fieldId : '');

export async function startTour(host: App): Promise<void> {
  app = host;
  await app.addMissingSamples();
  await store.setMeta('tourSeen', true);
  const zines = app.state.zines;
  const named = (name: string) => zines.find((z) => z.sample && z.name === name);
  const soft = named('Soft Geometry') || zines[0];
  const field = named('Field Notes') || zines[zines.length - 1];
  if (!soft || !field) return;
  softId = soft.id;
  fieldId = field.id;
  app.state.search = '';
  step = 0;
  shown = -1;
  foldOpen = false;
  await move('home', { focusId: softId });
  build();
}

const ROUTES: Record<Screen, ScreenName> = { home: 'home', soft: 'preview', new: 'new', editor: 'editor', preview: 'preview', export: 'export' };

async function move(screen: Screen, params: Params = {}): Promise<void> {
  moving = true;
  try {
    await app.go(ROUTES[screen], params);
  } finally {
    moving = false;
  }
}

/** Moves to step [i]; the screen is only reopened when it changes (or [reopen]). */
async function goTo(i: number, reopen = false): Promise<void> {
  const to = TOUR_STEPS[i]!;
  const from = TOUR_STEPS[step]!;
  step = i;
  if (!reopen && from.screen === to.screen) {
    if (to.screen === 'editor') editorPage?.(to.page ?? 1);
    return draw();
  }
  const params: Params =
    to.screen === 'home' ? { focusId: tourFocusId() || fieldId }
    : to.screen === 'soft' ? { id: softId }
    : to.screen === 'new' ? {}
    : { id: fieldId, ...(to.page ? { page: to.page } : {}) };
  await move(to.screen, params);
  draw();
}

function next(): void {
  if (step === FOLD_STEP) return void showFold();
  if (step === TOUR_STEPS.length - 1) return finish();
  void goTo(step + 1);
}

async function showFold(): Promise<void> {
  const zine = app.zine(fieldId);
  if (!zine) return void goTo(FOLD_STEP + 1);
  foldOpen = true;
  await app.openFoldHelp(zine.format, zine);
}

/** The app changed screens: follow what the person did. */
export function tourWentTo(name: ScreenName, fromPop: boolean): void {
  if (!tourActive() || moving) return;
  if (fromPop) return void goTo(Math.max(0, step - 1), true); // browser Back
  const expected: Record<number, ScreenName> = {
    [stepOf('library')]: 'preview',
    [stepOf('new')]: 'new',
    [CREATE_STEP]: 'editor',
    [stepOf('editor-preview')]: 'preview',
    [stepOf('to-export')]: 'export',
  };
  if (expected[step] === name) {
    step += 1;
    draw();
  } else if (ROUTES[TOUR_STEPS[step]!.screen] !== name) {
    void goTo(step, true); // wandered off
  }
}

/** Whether the tour's export may skip the monthly allowance (once ever). */
export const takeFreeExport = async (): Promise<boolean> => !(await store.getMeta('tourExportUsed', false));

export async function tourExported(): Promise<void> {
  await store.setMeta('tourExportUsed', true);
  finish();
}

export function skipTour(): void {
  end();
}

export function finish(): void {
  end();
  showEndCard();
}

function end(): void {
  if (!tourActive()) return;
  step = -1;
  cancelAnimationFrame(raf);
  layer?.remove();
  layer = null;
  void app.go('home', { focusId: fieldId });
}

// ---------------------------------------------------------------- overlay
let blocks: HTMLElement[] = [];
let shades: HTMLElement[] = [];
let ring: HTMLElement;
let card: HTMLElement;
let titleEl: HTMLElement;
let textEl: HTMLElement;
let countEl: HTMLElement;
let backBtn: HTMLButtonElement;
let nextLabel: HTMLElement;

function build(): void {
  layer?.remove();
  blocks = [0, 1, 2, 3].map(() => h('div', { class: 'tour-block' }));
  // Dim the rest of a scrolling panel around the target. They let touches through, so the panel still scrolls.
  shades = [0, 1, 2, 3].map(() => h('div', { class: 'tour-shade' }));
  ring = h('div', { class: 'tour-ring' });
  titleEl = h('p', { class: 'li-title' });
  textEl = h('p', { class: 'li-sub' });
  countEl = h('span', { class: 'tour-count' });
  backBtn = h('button', { class: 'tour-back', type: 'button', 'aria-label': 'Previous step', onClick: () => step > 0 && void goTo(step - 1) }, icon('back', 16));
  nextLabel = h('span', { text: 'Next' });
  card = h(
    'div',
    { class: 'tour-card', role: 'dialog', 'aria-label': 'Tour', 'data-testid': 'tour-card' },
    h('div', { 'aria-live': 'polite' }, titleEl, textEl),
    h(
      'div',
      { class: 'tour-row' },
      h('button', { class: 'link-btn tour-skip', type: 'button', text: 'Skip', onClick: skipTour }),
      countEl,
      backBtn,
      h('button', { class: 'btn primary sm', type: 'button', 'data-testid': 'tour-next', onClick: next }, nextLabel),
    ),
  );
  layer = h('div', { class: 'tour-layer' }, ...blocks, ...shades, ring, card);
  document.body.appendChild(layer);
  draw();
  cancelAnimationFrame(raf);
  follow();
}

function draw(): void {
  if (!tourActive() || !layer) return;
  const s = TOUR_STEPS[step]!;
  titleEl.textContent = s.title;
  textEl.textContent = s.text;
  countEl.textContent = `${step + 1}/${TOUR_STEPS.length}`;
  backBtn.disabled = step === 0;
  nextLabel.textContent = step === TOUR_STEPS.length - 1 ? 'Finish' : 'Next';
}

const px = (el: HTMLElement, x: number, y: number, w: number, hgt: number): void => {
  el.style.cssText = `left:${x}px;top:${y}px;width:${Math.max(0, w)}px;height:${Math.max(0, hgt)}px`;
};

/** Every frame: follow the target as the screen scrolls and animates. */
function follow(): void {
  if (!tourActive() || !layer) return;
  raf = requestAnimationFrame(follow);
  const covered = Boolean(document.querySelector(COVERS));
  layer.hidden = covered;
  if (foldOpen && step === FOLD_STEP) {
    // Wait for the tutorial (or its picture steps) to open, then to close.
    if (covered) foldSeen = true;
    else if (foldSeen) {
      foldOpen = foldSeen = false;
      void goTo(FOLD_STEP + 1);
    }
    return;
  }
  if (step === FOLD_STEP && covered) {
    foldOpen = foldSeen = true; // the person pressed How to fold
    return;
  }
  if (covered) return;
  // A step can mark several elements (the book and its arrows): the spotlight covers them all.
  const els = [...document.querySelectorAll<HTMLElement>(`.screen-host:not(.leave) [data-tour="${TOUR_STEPS[step]!.target}"]`)].filter(
    (el) => el.getClientRects().length > 0,
  );
  const W = window.innerWidth;
  const H = window.innerHeight;
  if (!els.length) {
    px(blocks[0]!, 0, 0, W, H);
    [...blocks.slice(1), ...shades].forEach((b) => px(b, 0, 0, 0, 0));
    ring.hidden = true;
    return;
  }
  if (shown !== step) {
    shown = step;
    els[0]!.scrollIntoView({ block: 'center', inline: 'nearest' });
  }
  let rect = union(els.map((el) => el.getBoundingClientRect()));
  // Inside a scrolling area (the editor's settings): the whole area stays reachable so it
  // can be scrolled, but only the part of the target that is in view is lit (#103).
  const area = scrollArea(els[0]!);
  let ringRect: Rect | null = rect;
  if (area) {
    const v = area.getBoundingClientRect();
    ringRect = clip(rect, v);
    rect = v;
  }
  const x = Math.max(0, rect.left - 6);
  const y = Math.max(0, rect.top - 6);
  const x2 = Math.min(W, rect.right + 6);
  const y2 = Math.min(H, rect.bottom + 6);
  px(blocks[0]!, 0, 0, W, y);
  px(blocks[1]!, 0, y2, W, H - y2);
  px(blocks[2]!, 0, y, x, y2 - y);
  px(blocks[3]!, x2, y, W - x2, y2 - y);
  ring.hidden = !ringRect;
  // Within a scrolling area, shade everything around the target (all of it when the target is out of view).
  if (area) {
    const lit = ringRect ?? { left: x, top: y, right: x, bottom: y };
    const lx = Math.max(x, lit.left - 6);
    const ly = Math.max(y, lit.top - 6);
    const lx2 = ringRect ? Math.min(x2, lit.right + 6) : x;
    const ly2 = ringRect ? Math.min(y2, lit.bottom + 6) : y;
    px(shades[0]!, x, y, x2 - x, ly - y);
    px(shades[1]!, x, ly2, x2 - x, y2 - ly2);
    px(shades[2]!, x, ly, lx - x, ly2 - ly);
    px(shades[3]!, lx2, ly, x2 - lx2, ly2 - ly);
  } else shades.forEach((s) => px(s, 0, 0, 0, 0));
  if (ringRect) px(ring, Math.max(0, ringRect.left - 6), Math.max(0, ringRect.top - 6), Math.min(W, ringRect.right + 6) - Math.max(0, ringRect.left - 6), Math.min(H, ringRect.bottom + 6) - Math.max(0, ringRect.top - 6));
  // The card keeps to the half of the screen the spotlight isn't in.
  card.classList.toggle('top', Boolean(TOUR_STEPS[step]!.cardTop) || (y + y2) / 2 > H / 2);
}

interface Rect {
  left: number;
  top: number;
  right: number;
  bottom: number;
}
const union = (rs: Rect[]): Rect => ({
  left: Math.min(...rs.map((r) => r.left)),
  top: Math.min(...rs.map((r) => r.top)),
  right: Math.max(...rs.map((r) => r.right)),
  bottom: Math.max(...rs.map((r) => r.bottom)),
});
/** The part of [r] inside [v], or null when none is in view. */
function clip(r: Rect, v: Rect): Rect | null {
  const c = { left: Math.max(r.left, v.left), top: Math.max(r.top, v.top), right: Math.min(r.right, v.right), bottom: Math.min(r.bottom, v.bottom) };
  return c.right - c.left > 8 && c.bottom - c.top > 8 ? c : null;
}
/** The nearest ancestor that scrolls vertically, if [el] sits inside one. */
function scrollArea(el: HTMLElement): HTMLElement | null {
  for (let p = el.parentElement; p && p !== document.body; p = p.parentElement) {
    const o = getComputedStyle(p).overflowY;
    if ((o === 'auto' || o === 'scroll') && p.scrollHeight > p.clientHeight + 1) return p;
  }
  return null;
}
let foldSeen = false;

// ---------------------------------------------------------------- end card
// Add to these lists as features arrive; `soon` marks what isn't built yet.
const FREE: Array<[string, boolean?]> = [
  ['Edit the 3 sample zines (their layout stays)'],
  [`${FREE_ZINE_LIMIT} zine of your own`],
  [`${FREE_EXPORTS_PER_MONTH} PDF exports a month`],
  ['3 built-in layouts plus 1 custom layout', true],
];
const PRO: Array<[string, boolean?]> = [
  ['Unlimited zines and exports'],
  ['12, 16 and 20 page booklets'],
  ['A3 and A5 paper'],
  ['Pro fonts'],
  ['Dot grid and paper controls'],
  ['More layouts and free-form layout', true],
  ['Saved templates, synced across devices', true],
  ['No ads', true],
];

function showEndCard(): void {
  const list = (title: string, lines: Array<[string, boolean?]>) =>
    h(
      'section',
      { class: 'tour-list' },
      h('p', { class: 'li-title', text: title }),
      h('ul', {}, lines.map(([text, soon]) => h('li', {}, h('span', { text }), soon ? h('span', { class: 'tour-soon', text: 'Coming soon' }) : null))),
    );
  const done = h('button', { class: 'btn primary wide', type: 'button', text: 'Start making', onClick: () => sheet.close() });
  const pro = h('button', { class: 'btn secondary wide', type: 'button', text: 'See Pro', onClick: () => app.openUpgrade() });
  // Opened after the move home, which closes any open sheets.
  let sheet: ReturnType<typeof openSheet>;
  setTimeout(() => {
    sheet = openSheet({
      title: 'That’s a zine',
      body: [
        list('Free', FREE),
        list('Pro', PRO),
        h('p', { class: 'note', text: 'Your own zine uses your one free slot, and deleting it doesn’t give the slot back.' }),
        h('p', { class: 'note', text: 'Get Pro any time: Menu, then What’s in Pro. Buying is coming soon.' }),
        h('div', { class: 'stack' }, done, pro),
      ],
    });
  }, 300);
}
