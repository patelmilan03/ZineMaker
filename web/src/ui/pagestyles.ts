// Names and little pictures of the ready-made page styles (#250), as drawn on the Android design.
import type { PageStyle } from '../core/model.ts';

export const STYLE_NAMES: Readonly<Record<PageStyle, string>> = {
  fullPage: 'Full page',
  framed: 'Framed',
  stacked: 'Two, stacked',
  sideBySide: 'Side by side',
  bigSmall: 'Big and small',
  four: 'Four',
  across: 'Across both',
  words: 'Words',
};

const PHOTOS: Readonly<Record<PageStyle, string>> = {
  fullPage: 'M2 2h40v54H2z',
  framed: 'M6 6h32v46H6z',
  stacked: 'M6 6h32v21H6zM6 31h32v21H6z',
  sideBySide: 'M6 6h14v46H6zM24 6h14v46H24z',
  bigSmall: 'M6 6h32v30H6zM20 40h18v12H20z',
  four: 'M6 6h14v21H6zM24 6h14v21H24zM6 31h14v21H6zM24 31h14v21H24z',
  across: 'M3 6h38v46H3zM47 6h38v46H47z',
  words: '',
};

/** Trusted markup: a page (two for "across") with its photos filled in. */
export function pageStylePicture(id: PageStyle): string {
  const two = id === 'across';
  const page = two ? 'M1 1h42v56H1zM45 1h42v56H45z' : 'M1 1h42v56H1z';
  const lines = id === 'words' ? '<path class="ps-line" d="M8 12h28M8 20h28M8 28h28M8 36h18"/>' : '';
  return `<svg viewBox="0 0 ${two ? 88 : 44} 58" aria-hidden="true"><path class="ps-page" d="${page}"/><path class="ps-photo" d="${PHOTOS[id]}"/>${lines}</svg>`;
}
