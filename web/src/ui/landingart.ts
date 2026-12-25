// Pictures on the front page, coloured by the current theme.
export interface Feature {
  page: number; // where it prints on the sheet
  title: string;
  text: string;
  svg: string;
}

/** In sheet order: the top row prints upside down. */
export const FEATURES: readonly Feature[] = [
  {
    page: 7,
    title: 'No sign-up',
    text: 'Open the app and start. It never asks for an account or an email.',
    svg: '<svg viewBox="0 0 120 110" aria-hidden="true"><path d="M14 8h70v94H14z" style="fill:var(--text)"/><circle cx="72" cy="56" r="6" style="fill:var(--surface)"/><path d="M84 8l24 14v94l-24-14z" style="fill:var(--accent)"/></svg>',
  },
  {
    page: 6,
    title: 'Free',
    text: 'Every format and every tool. There is nothing to buy.',
    svg: '<svg viewBox="0 0 120 110" aria-hidden="true"><path d="M8 20h70l34 35-34 35H8z" style="fill:var(--accent)"/><circle cx="84" cy="55" r="8" style="fill:var(--surface)"/><text x="17" y="74" font-weight="800" font-size="54" style="fill:var(--text)">₹0</text></svg>',
  },
  {
    page: 5,
    title: 'Folding help',
    text: 'Every fold, and the one cut, shown step by step in 3D.',
    svg: '<svg viewBox="0 0 120 110" aria-hidden="true"><path d="M10 14h100v82H10z" style="fill:var(--accent)"/><path d="M10 55h100" stroke-width="3" stroke-dasharray="7 6" style="stroke:var(--text)"/><path d="M56 55 112 22M56 55l56 33" stroke-width="9" stroke-linecap="round" style="stroke:var(--text)"/><circle cx="38" cy="36" r="13" stroke-width="8" style="fill:var(--surface);stroke:var(--text)"/><circle cx="38" cy="74" r="13" stroke-width="8" style="fill:var(--surface);stroke:var(--text)"/></svg>',
  },
  {
    page: 4,
    title: 'Print-ready files',
    text: 'Save a PDF, JPEG or PNG with every page already in its printing place.',
    svg: '<svg viewBox="0 0 120 110" aria-hidden="true"><path d="M28 6h64v34H28z" style="fill:var(--accent)"/><path d="M8 36h104v44H8z" style="fill:var(--text)"/><path d="M26 62h68v42H26z" stroke-width="4" style="fill:var(--surface);stroke:var(--text)"/><path d="M43 62v42M60 62v42M77 62v42M26 83h68" stroke-width="2.5" style="stroke:var(--text)"/><circle cx="99" cy="48" r="4" style="fill:var(--accent)"/></svg>',
  },
  {
    page: 8,
    title: 'Photos stay with you',
    text: 'Your pictures are never uploaded. They stay on your device.',
    svg: '<svg viewBox="0 0 120 110" aria-hidden="true"><rect x="28" y="2" width="62" height="106" rx="9" style="fill:var(--text)"/><path d="M35 12h48v82H35z" style="fill:var(--accent)"/><path d="M35 78l16-24 13 15 8-10 11 19v16H35z" style="fill:var(--text)"/><circle cx="69" cy="32" r="8" style="fill:var(--surface)"/></svg>',
  },
  {
    page: 1,
    title: 'Photos and words',
    text: 'Drop in pictures, type a few lines, and move things until they sit right.',
    svg: '<svg viewBox="0 0 120 110" aria-hidden="true"><path d="M6 12h52v84H6z" style="fill:var(--text)"/><path d="M6 82l18-28 14 18 8-10 12 20v14H6z" style="fill:var(--accent)"/><circle cx="42" cy="32" r="8" style="fill:var(--accent)"/><path d="M68 18h44M68 34h44M68 50h30M68 66h44M68 82h22" stroke-width="7" style="stroke:var(--text)"/></svg>',
  },
  {
    page: 2,
    title: 'Five formats',
    text: 'Mini-zine, booklet, single folio, accordion or poster zine.',
    svg: '<svg viewBox="0 0 120 110" aria-hidden="true"><path d="M4 48h34v48H4z" style="fill:var(--accent)"/><path d="M4 48l7-6h34v48l-7 6" fill="none" stroke-width="3" style="stroke:var(--text)"/><path d="M4 48h34v48H4z" fill="none" stroke-width="3" style="stroke:var(--text)"/><path d="M58 12h54v84H58z" style="fill:var(--text)"/><path d="M58 30v12M58 66v12" stroke-width="5" style="stroke:var(--surface)"/><path d="M58 30v12M58 66v12" stroke-width="4" style="stroke:var(--accent)"/></svg>',
  },
  {
    page: 3,
    title: 'Flip it first',
    text: 'Turn the pages in 3D before you use any paper.',
    svg: '<svg viewBox="0 0 120 110" aria-hidden="true"><path d="M60 30v72L6 92V20z" style="fill:var(--text)"/><path d="M60 30v72l54-10V20z" style="fill:var(--text)"/><path d="M60 30c4-24 22-30 40-28 -8 20-6 46-2 70 -18-4-32 6-38 30z" style="fill:var(--accent)"/></svg>',
  },
];

export interface Way {
  title: string;
  text: string;
  wide: boolean;
  svg: string;
}

export const WAYS: readonly Way[] = [
  {
    title: 'Accordion',
    text: 'One long strip, folded back and forth.',
    wide: false,
    svg: '<svg viewBox="0 0 300 150" preserveAspectRatio="xMinYMid meet" aria-hidden="true"><g stroke-width="3" stroke-linejoin="round" style="stroke:var(--on-action)"><path d="M10 36l46-20v98l-46 20z" style="fill:var(--surface)"/><path d="M56 16l46 20v98l-46-20z" style="fill:var(--on-action)"/><path d="M102 36l46-20v98l-46 20z" style="fill:var(--surface)"/><path d="M148 16l46 20v98l-46-20z" style="fill:var(--on-action)"/><path d="M194 36l46-20v98l-46 20z" style="fill:var(--surface)"/><path d="M240 16l46 20v98l-46-20z" style="fill:var(--on-action)"/></g></svg>',
  },
  {
    title: 'Poster zine',
    text: 'Pages on one side, a full poster on the other.',
    wide: false,
    svg: '<svg viewBox="0 0 300 150" preserveAspectRatio="xMinYMid meet" aria-hidden="true"><path d="M50 8h200v134H50z" stroke-width="3" style="fill:var(--surface);stroke:var(--on-action)"/><circle cx="150" cy="75" r="48" style="fill:var(--on-action)"/><path d="M100 8v134M150 8v134M200 8v134M50 75h200" stroke-width="2" stroke-dasharray="6 5" style="stroke:var(--action-fold)"/></svg>',
  },
  {
    title: 'Single folio',
    text: 'One sheet, one fold, four pages.',
    wide: false,
    svg: '<svg viewBox="0 0 300 150" preserveAspectRatio="xMinYMid meet" aria-hidden="true"><g stroke-width="3" stroke-linejoin="round" style="stroke:var(--on-action)"><path d="M150 22l84-14v118l-84 16z" style="fill:var(--surface)"/><path d="M150 22L66 8v118l84 16z" style="fill:var(--on-action)"/></g><path d="M170 50l44-7M170 70l44-7M170 90l28-5" stroke-width="5" style="stroke:var(--on-action)"/></svg>',
  },
  {
    title: 'Two photos on one page',
    text: 'A new page layout for pairs that belong together.',
    wide: true,
    svg: '<svg viewBox="0 0 460 150" preserveAspectRatio="xMinYMid meet" aria-hidden="true"><g stroke-width="3" style="stroke:var(--on-action)"><path d="M130 6h100v138H130z" style="fill:var(--surface)"/><path d="M230 6h100v138H230z" style="fill:var(--surface)"/></g><path d="M142 18h76v52h-76zM142 80h76v52h-76z" style="fill:var(--on-action)"/><path d="M142 70l20-24 16 14 14-18 26 28zM142 132l30-34 18 20 12-10 16 24z" style="fill:var(--action)"/><path d="M246 32h68M246 48h68M246 64h44" stroke-width="5" style="stroke:var(--on-action)"/></svg>',
  },
  {
    title: 'One photo across two pages',
    text: 'A wide picture that runs over both sides of a spread.',
    wide: true,
    svg: '<svg viewBox="0 0 460 150" preserveAspectRatio="xMinYMid meet" aria-hidden="true"><path d="M130 6h200v138H130z" style="fill:var(--on-action)"/><path d="M130 144l58-74 40 44 34-52 68 82z" style="fill:var(--action)"/><circle cx="286" cy="40" r="15" style="fill:var(--surface)"/><path d="M230 6v138" stroke-width="3" style="stroke:var(--surface)"/></svg>',
  },
];
