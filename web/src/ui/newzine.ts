// New Zine: choose format, page count and paper. Ported from the demo's ui/newzine.js.
import { h, icon, fab } from './dom.ts';
import { miniCardDiagram, bookletCardDiagram, soonDiagram } from './diagrams.ts';
import { FORMATS, ACCORDION, POSTER, PAPERS, DEFAULT_PAPER, TEXT_LIMITS, BACKGROUND, isProFeature, type FormatKey, type PaperKey, type PatternKey } from '../core/config.ts';
import { patternSwatch, canUsePattern } from './background.ts';
import { pageSize, sheetSize, sheetCount } from '../core/imposition.ts';
import { createZine, photoTemplate } from '../core/model.ts';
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
  const header = h('header', { class: 'bar' }, back, h('h1', { class: 'bar-title', text: 'New zine' }));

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
      h('div', { class: 'format-copy' }, h('span', { class: 'format-title' }, h('span', { text: title }), h('span', { class: 'tag free', text: 'Free' })), h('span', { class: 'format-text', text })),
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

  const soon = h(
    'div',
    { class: 'soon-grid' },
    [
      ['poster', 'Poster zine'],
    ].map(([k, label]) =>
      h(
        'div',
        { class: 'soon-card', 'aria-disabled': 'true' },
        h('div', { class: 'diagram', html: soonDiagram(k!) }),
        h('span', { class: 'soon-title', text: label }),
        h('span', { class: 'tag soon', text: 'Coming soon' }),
      ),
    ),
  );

  // ---------------------------------------------------------- template
  const templateChips = ([['standard', 'Photos and text'], ['photos', 'Full-screen photos']] as const).map(([key, label]) => {
    const b = h('button', { class: 'chip', type: 'button', 'aria-pressed': 'false', 'data-template': key }, h('span', { text: label }));
    b.addEventListener('click', () => {
      photosOnly = key === 'photos';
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

  const create = h('button', { class: 'btn primary wide', type: 'button' }, icon('plus', 18), h('span', { text: 'Create zine' }));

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
      const plain = createZine({ ...choice, name: nameInput.value });
      const zine = photosOnly ? photoTemplate(plain) : plain;
      await app.addZine(zine);
      await app.go('editor', { id: zine.id }, { replace: true });
    } catch (e) {
      console.error(e);
      create.disabled = false;
    }
  });

  const body = h(
    'div',
    { class: 'scroll-area' },
    h(
      'div',
      { class: 'col' },
      h(
        'section',
        { class: 'block', 'aria-labelledby': 'fmt-h' },
        h('h2', { id: 'fmt-h', text: 'Format' }),
        h('div', { class: 'format-grid' }, miniCard, bookletCard, folioCard, accordionCard, posterCard),
        countRow,
      ),
      h(
        'section',
        { class: 'block template-block', 'aria-labelledby': 'tpl-h' },
        h('h2', { id: 'tpl-h', text: 'Template' }),
        h('div', { class: 'chips wrap', role: 'group', 'aria-labelledby': 'tpl-h' }, templateChips),
        templateNote,
      ),
      h(
        'section',
        { class: 'block', 'aria-labelledby': 'paper-h' },
        h('h2', { id: 'paper-h', text: 'Paper' }),
        h('div', { class: 'chips wrap', role: 'group', 'aria-labelledby': 'paper-h' }, paperChips),
        sizeNote,
      ),
      h(
        'section',
        { class: 'block', 'aria-labelledby': 'bg-h' },
        h('h2', { id: 'bg-h', text: 'Background' }),
        h('div', { class: 'chips wrap', role: 'group', 'aria-labelledby': 'bg-h' }, bgChips),
        h('p', { class: 'note', text: 'Prints faintly behind your pages. You can change it per page later.' }),
      ),
      h('section', { class: 'block', 'aria-labelledby': 'name-h' }, h('h2', { id: 'name-h' }, h('label', { for: 'new-name', text: 'Title' })), nameInput, nameNote),
    ),
  );
  if (tourCreateTarget()) nameInput.value = 'Field Notes';
  const footer = h('footer', { class: 'cta-bar' }, create);
  const screen = h('main', { class: 'screen new light-ui' }, header, body, footer);
  host.appendChild(screen);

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
    create.querySelector('span:last-child')!.textContent = choice.format === 'mini' ? 'Create mini-zine' : choice.format === 'accordion' ? 'Create accordion' : choice.format === 'poster' ? 'Create poster zine' : folio ? 'Create single folio' : `Create ${choice.pageCount}-page booklet`;
  }
  sync();

  return {
    onProChange: sync,
    destroy() {},
  };
}
