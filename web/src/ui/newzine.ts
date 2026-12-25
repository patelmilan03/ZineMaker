// New zine: start empty or from a starter, choose format, paper and paper
// style, and watch the printed sheet change beside the choices.
import { h, icon, fab } from './dom.ts';
import { miniCardDiagram, bookletCardDiagram, soonDiagram } from './diagrams.ts';
import { FORMATS, ACCORDION, POSTER, PAPERS, DEFAULT_PAPER, TEXT_LIMITS, BACKGROUND, isProFeature, type FormatKey, type PaperKey, type PatternKey } from '../core/config.ts';
import { patternSwatch, canUsePattern } from './background.ts';
import { impose, pageSize, sheetSize, sheetCount } from '../core/imposition.ts';
import { count } from '../app/analytics.ts';
import { createZine, photoTemplate, type Zine } from '../core/model.ts';
import { renderPageToCanvas } from '../render/render.ts';
import { ensureFonts } from '../render/fonts.ts';
import { drawSide } from './sheetview.ts';
import { artImage, dropArt, keepArt, readyArt, startWith, STARTERS, type Starter } from '../art/zines.ts';
import { printableOnly } from '../core/charset.ts';
import { tourCreateTarget } from './tour.ts';
import type { App, Params, ScreenApi } from '../app/app.ts';

const fmtMm = (v: number) => (Math.round(v * 10) / 10).toString();

export async function mount(host: HTMLElement, _params: Params, app: App): Promise<ScreenApi> {
  const choice: { format: FormatKey; pageCount: number; paper: PaperKey; background: PatternKey } = {
    format: 'mini',
    pageCount: 8,
    paper: DEFAULT_PAPER,
    background: 'none',
  };
  let photosOnly = false; // the "Full-screen photos" template

  const back = fab('back', 'Back', () => app.go('home'), 'icon-btn');
  const header = h('header', { class: 'bar' }, back);

  // ---------------------------------------------------------- start from
  let starter: Starter | null = null;
  const startCard = (s: Starter | null) => {
    const picture = s ? h('canvas', { width: 180, height: 255, 'aria-hidden': 'true' }) : h('span', { class: 'start-blank', 'aria-hidden': 'true' }, icon('plus', 26));
    const b = h(
      'button',
      { class: 'start', type: 'button', 'aria-pressed': 'false', 'data-start': s?.id ?? 'empty' },
      picture,
      h('span', { class: 'start-name', text: s?.name ?? 'Empty pages' }),
      h('span', { class: 'start-about', text: s?.about ?? 'Your photos, your words, from scratch.' }),
    );
    b.addEventListener('click', () => {
      starter = s;
      if (s) photosOnly = s.photos;
      sync();
    });
    return b;
  };
  const startCards = [startCard(null), ...STARTERS.map(startCard)];

  // ---------------------------------------------------------- formats
  const miniCard = formatCard({ key: 'mini', title: 'Mini-zine', text: 'One sheet, 8 small pages. Fold it, make one cut, no staples.', diagram: miniCardDiagram() });
  const bookletCard = formatCard({
    key: 'booklet',
    title: 'Stapled booklet',
    text: 'Sheets folded in half and stapled on the fold. Pages come in fours.',
    diagram: bookletCardDiagram(),
  });

  const accordionCard = formatCard({ key: 'accordion', title: ACCORDION.label, text: 'Eight tall panels in one long strip, folded zigzag like a fan. Two sheets, glued end to end.', diagram: soonDiagram('accordion') });
  const posterCard = formatCard({ key: 'poster', title: POSTER.label, text: 'A mini-zine on one side of the sheet and a big poster of your cover photo on the other.', diagram: soonDiagram('poster') });
  const folioCard = formatCard({ key: 'folio', title: 'Single folio', text: 'One sheet folded in half: a cover, two inside pages and a back. Print on both sides.', diagram: soonDiagram('folio') });

  function formatCard({ key, title, text, diagram }: { key: FormatKey | 'folio'; title: string; text: string; diagram: string }): HTMLButtonElement {
    const b = h(
      'button',
      { class: 'format-card', type: 'button', 'aria-pressed': 'false', 'data-format': key },
      h('div', { class: 'diagram', html: diagram }),
      h('div', { class: 'format-copy' }, h('span', { class: 'format-title', text: title }), h('span', { class: 'format-text', text })),
      h('span', { class: 'check', 'aria-hidden': 'true' }, icon('check', 16)),
    );
    b.addEventListener('click', () => {
      if (key === 'folio') {
        choice.format = 'booklet';
        choice.pageCount = 4;
      } else {
        choice.format = key;
        if (key !== 'booklet' || choice.pageCount === 4) choice.pageCount = 8;
      }
      sync();
    });
    return b;
  }

  // page counts (booklet only)
  const countChips = FORMATS.booklet.pageCounts.filter((n) => n >= 8).map((n) => {
    const feature = `pages.${n}`;
    const b = h('button', { class: 'chip', type: 'button', 'aria-pressed': 'false' }, h('span', { text: `${n} pages` }));
    if (isProFeature(feature)) b.appendChild(h('span', { class: 'lock-ic' }, icon('lock', 14)));
    b.addEventListener('click', () => {
      choice.pageCount = n;
      sync();
    });
    b.dataset.n = String(n);
    b.dataset.feature = feature;
    return b;
  });
  const countRow = h(
    'div',
    { class: 'count-row' },
    h('p', { class: 'field-label', id: 'count-label', text: 'Pages' }),
    h('div', { class: 'chips', role: 'group', 'aria-labelledby': 'count-label' }, countChips),
  );

  // ---------------------------------------------------------- template
  const templateChips = ([['standard', 'Photos and text'], ['photos', 'Full-screen photos']] as const).map(([key, label]) => {
    const b = h('button', { class: 'chip', type: 'button', 'aria-pressed': 'false', 'data-template': key }, h('span', { text: label }));
    b.addEventListener('click', () => {
      photosOnly = key === 'photos';
      if (starter && starter.photos !== photosOnly) starter = null;
      sync();
    });
    return b;
  });
  const templateNote = h('p', { class: 'note' });

  // ---------------------------------------------------------- paper
  const paperChips = Object.values(PAPERS).map((p) => {
    const feature = `paper.${p.key}`;
    const b = h('button', { class: 'chip paper', type: 'button', 'aria-pressed': 'false' }, h('span', { class: 'chip-main', text: p.label }), h('span', { class: 'chip-sub', text: p.detail }));
    if (isProFeature(feature)) b.appendChild(h('span', { class: 'lock-ic' }, icon('lock', 14)));
    b.addEventListener('click', () => {
      choice.paper = p.key;
      sync();
    });
    b.dataset.paper = p.key;
    b.dataset.feature = feature;
    return b;
  });
  const sizeNote = h('p', { class: 'note' });

  // ---------------------------------------------------------- paper style
  const bgChips = Object.values(BACKGROUND.patterns).map((pt) => {
    const b = h('button', { class: 'chip bg-chip', type: 'button', 'aria-pressed': 'false' }, patternSwatch(pt.key), h('span', { text: pt.label }));
    if (pt.feature && isProFeature(pt.feature)) b.appendChild(h('span', { class: 'lock-ic' }, icon('lock', 14)));
    b.dataset.pattern = pt.key;
    b.dataset.feature = pt.feature || '';
    b.addEventListener('click', () => {
      if (!canUsePattern(app, pt.key)) return;
      choice.background = pt.key;
      sync();
    });
    return b;
  });

  // ---------------------------------------------------------- name
  const nameInput = h('input', { class: 'field', id: 'new-name', type: 'text', maxlength: TEXT_LIMITS.title, placeholder: 'Untitled zine', autocomplete: 'off' });
  const nameNote = h('p', { class: 'note', text: 'Printed on the cover. You can change it later.' });
  nameInput.addEventListener('input', () => {
    const r = printableOnly(nameInput.value);
    if (r.removed) {
      nameInput.value = r.text;
      nameNote.textContent = 'Some characters can’t be printed with the zine’s typewriter font, so they were left out.';
    }
  });

  const create = h('button', { class: 'btn primary big', type: 'button' }, icon('plus', 18), h('span', { text: 'Create zine' }));

  create.dataset.tour = 'create';

  miniCard.dataset.tour = 'format';

  // The tour fills the form in the way Field Notes was made.

  if (tourCreateTarget()) choice.paper = 'letter';
  create.addEventListener('click', async () => {
    // In the tour, Create opens the ready-made Field Notes: nothing is made
    // and the free zine slot stays free.
    const tourZine = tourCreateTarget();
    if (tourZine) return void app.go('editor', { id: tourZine });
    create.disabled = true;
    try {
      await ensureFonts();
      const made = build();
      await readyArt(made.pages);
      const zine = await keepArt(made);
      await app.addZine(zine);
      count({ name: 'zine started' });
      await app.go('editor', { id: zine.id }, { replace: true });
    } catch (e) {
      console.error(e);
      create.disabled = false;
    }
  });

  /** The zine these choices make. */
  function build(): Zine {
    const made = createZine({ ...choice, name: nameInput.value.trim() || starter?.title || '' });
    if (starter) return startWith(made, starter);
    return photosOnly ? photoTemplate(made) : made;
  }

  // ---------------------------------------------------------- live preview
  const sideTitle = h('h2', { id: 'side-h' });
  const sideNote = h('p', { class: 'side-note' });
  const sheetBox = h('div', { class: 'new-sheet' });
  const spreadBox = h('div', { class: 'new-spread' });
  const side = h('section', { class: 'new-side', 'aria-labelledby': 'side-h' }, sideTitle, sideNote, sheetBox, h('p', { class: 'side-note', text: 'And two pages, side by side:' }), spreadBox);
  let dead = false;
  let turn = 0;
  let timer: ReturnType<typeof setTimeout> | undefined;
  /** Draws the printed sheet and one spread; the newest call wins. */
  async function drawPreview(): Promise<void> {
    const mine = ++turn;
    const zine = build();
    await ensureFonts();
    await readyArt(zine.pages);
    if (dead || mine !== turn) return;
    const plan = impose(zine.format, zine.pageCount, zine.paper);
    const cssWidth = sheetBox.clientWidth || 480;
    const look = { target: 'thumb', getImage: artImage } as const;
    sheetBox.replaceChildren(drawSide(zine, plan, plan.sides[0]!, { cssWidth, ...look }));
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    spreadBox.replaceChildren(...[2, 3].map((p) => renderPageToCanvas(zine, p, 220 * dpr, look).canvas));
  }
  const redraw = () => {
    clearTimeout(timer);
    timer = setTimeout(() => void drawPreview(), 60);
  };
  nameInput.addEventListener('input', redraw);

  const section = (id: string, title: string, ...children: Array<Node | null>) => h('section', { class: 'block', 'aria-labelledby': id }, h('h2', { id, text: title }), ...children);
  const group = (id: string, chips: Node[]) => h('div', { class: 'chips wrap', role: 'group', 'aria-labelledby': id }, chips);
  const body = h(
    'div',
    { class: 'scroll-area' },
    h(
      'div',
      { class: 'wrap' },
      h('h1', { class: 'screen-title', text: 'New zine' }),
      h(
        'div',
        { class: 'two' },
        h(
          'div',
          { class: 'paper-card' },
          h('section', { class: 'block', 'aria-labelledby': 'name-h' }, h('h2', { id: 'name-h' }, h('label', { for: 'new-name', text: 'Title' })), nameInput, nameNote),
          section('start-h', 'Start from', h('div', { class: 'starts', role: 'group', 'aria-labelledby': 'start-h' }, startCards)),
          section('fmt-h', 'Format', h('div', { class: 'format-grid' }, miniCard, bookletCard, folioCard, accordionCard, posterCard), countRow),
          section('tpl-h', 'Page style', group('tpl-h', templateChips), templateNote),
          section('paper-h', 'Paper', group('paper-h', paperChips), sizeNote),
          section('bg-h', 'Background', group('bg-h', bgChips), h('p', { class: 'note', text: 'Prints faintly behind your pages. You can change it per page later.' })),
        ),
        side,
      ),
    ),
  );
  if (tourCreateTarget()) nameInput.value = 'Field Notes';
  const summary = h('p', { class: 'cta-sum' });
  const footer = h('footer', { class: 'cta-bar' }, h('div', { class: 'cta-in' }, summary, create));
  const screen = h('main', { class: 'screen new' }, header, body, footer);
  host.appendChild(screen);
  void (async () => {
    // Starter covers, one at a time so the page stays smooth.
    await ensureFonts();
    for (const [i, s] of STARTERS.entries()) {
      const zine = startWith(createZine({ format: 'mini', pageCount: 8, paper: 'a4', name: s.title }), s);
      await readyArt(zine.pages.slice(0, 1));
      if (dead) return;
      renderPageToCanvas(zine, 1, 260, { target: 'thumb', getImage: artImage }, startCards[i + 1]!.querySelector('canvas'));
    }
  })();

  function sync(): void {
    const folio = choice.format === 'booklet' && choice.pageCount === 4;
    accordionCard.setAttribute('aria-pressed', String(choice.format === 'accordion'));
    posterCard.setAttribute('aria-pressed', String(choice.format === 'poster'));
    miniCard.setAttribute('aria-pressed', String(choice.format === 'mini'));
    bookletCard.setAttribute('aria-pressed', String(choice.format === 'booklet' && !folio));
    folioCard.setAttribute('aria-pressed', String(folio));
    countRow.hidden = choice.format !== 'booklet' || folio;
    countChips.forEach((c) => {
      c.setAttribute('aria-pressed', String(Number(c.dataset.n) === choice.pageCount));
      c.classList.toggle('locked', !app.isAllowed(c.dataset.feature!));
    });
    paperChips.forEach((c) => {
      c.setAttribute('aria-pressed', String(c.dataset.paper === choice.paper));
      c.classList.toggle('locked', !app.isAllowed(c.dataset.feature!));
    });
    templateChips.forEach((c) => c.setAttribute('aria-pressed', String((c.dataset.template === 'photos') === photosOnly)));
    startCards.forEach((c) => c.setAttribute('aria-pressed', String(c.dataset.start === (starter?.id ?? 'empty'))));
    nameInput.placeholder = starter?.title ?? 'Untitled zine';
    templateNote.textContent = photosOnly
      ? 'Every page is one photo, edge to edge, front and back covers included. Home printers leave a thin white edge; a print shop can trim it.'
      : 'Photo pages and text pages with margins. You can change any page later.';
    bgChips.forEach((c) => {
      c.setAttribute('aria-pressed', String(c.dataset.pattern === choice.background));
      c.classList.toggle('locked', Boolean(c.dataset.feature) && !app.isAllowed(c.dataset.feature!));
    });
    const sheet = sheetSize(choice.paper);
    const page = pageSize(choice.format, choice.paper);
    const sheets = sheetCount(choice.format, choice.pageCount);
    const inches = choice.paper === 'letter';
    const pageText = inches ? `${fmtMm(page.widthMm / 25.4)} × ${fmtMm(page.heightMm / 25.4)} in` : `${fmtMm(page.widthMm)} × ${fmtMm(page.heightMm)} mm`;
    const sheetText = inches ? '11 × 8.5 in' : `${sheet.widthMm} × ${sheet.heightMm} mm`;
    sizeNote.textContent = `${sheets} ${sheets === 1 ? 'sheet' : 'sheets'} of ${sheetText}, finished pages ${pageText}.`;
    const oneSide = choice.format === 'mini' || (choice.format === 'accordion' && sheets === 1);
    sideTitle.textContent = oneSide ? 'How it prints: one side of the paper' : 'How it prints: the first side';
    sideNote.textContent =
      choice.format === 'mini' || choice.format === 'poster' ? 'Half the pages are upside down on purpose. Folding turns them round.' : choice.format === 'accordion' ? 'The panels sit in a row. Glue the sheets and fold them back and forth.' : 'The order looks odd on purpose. Folding puts the pages right.';
    summary.textContent = `${choice.pageCount} pages, ${sheets} ${sheets === 1 ? 'sheet' : 'sheets'} of ${PAPERS[choice.paper].label} paper`;
    redraw();
    create.querySelector('span:last-child')!.textContent = choice.format === 'mini' ? 'Create mini-zine' : choice.format === 'accordion' ? 'Create accordion' : choice.format === 'poster' ? 'Create poster zine' : folio ? 'Create single folio' : `Create ${choice.pageCount}-page booklet`;
  }
  sync();

  return {
    onProChange: sync,
    destroy() {
      dead = true;
      clearTimeout(timer);
      dropArt();
    },
  };
}
