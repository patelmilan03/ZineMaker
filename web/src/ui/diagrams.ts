// Fold diagrams as static SVG strings (no user data inside). Ported from the demo's diagrams.js.
const INK = 'var(--print-ink)';
const SOFT = 'var(--print-ink-soft)';
const CUT = 'var(--cut-line)';
const PAPER = '#ffffff';

const wrap = (vb: string, body: string, label: string): string =>
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${vb}" role="img" aria-label="${label}" fill="none" stroke-linecap="round" stroke-linejoin="round">${body}</svg>`;

const arrow = (x1: number, y: number, x2: number): string =>
  `<path d="M${x1} ${y}H${x2}m-5-4 5 4-5 4" stroke="${SOFT}" stroke-width="2"/>`;

// ---------------------------------------------------------------- cards
export function miniCardDiagram(): string {
  const nums = ([
    ['5', 20, 27, 180], ['4', 39.5, 27, 180], ['3', 59, 27, 180], ['2', 78.5, 27, 180],
    ['6', 20, 53, 0], ['7', 39.5, 53, 0], ['8', 59, 53, 0], ['1', 78.5, 53, 0],
  ] as Array<[string, number, number, number]>)
    .map(([t, x, y, r]) => `<text x="${x}" y="${y}" font-size="8" font-family="Nunito, sans-serif" font-weight="700" fill="${SOFT}" text-anchor="middle" dominant-baseline="middle" transform="rotate(${r} ${x} ${y})">${t}</text>`)
    .join('');
  return wrap(
    '0 0 132 80',
    `<rect x="10.5" y="14.5" width="78" height="51" rx="2" fill="${PAPER}" stroke="${INK}" stroke-width="1.6"/>
     <path d="M30 14.5v51M49.5 14.5v51M69 14.5v51M10.5 40h78" stroke="${SOFT}" stroke-width="1" stroke-dasharray="2.5 2.5"/>
     <path d="M30 40h39" stroke="${CUT}" stroke-width="2.2"/>
     ${nums}
     ${arrow(94, 40, 106)}
     <rect x="111" y="28" width="14" height="22" rx="1.5" fill="${PAPER}" stroke="${INK}" stroke-width="1.6"/>
     <path d="M111 28v22" stroke="${INK}" stroke-width="2.4"/>`,
    'One sheet with eight panels and a cut across the middle, folded into a small booklet',
  );
}

export function bookletCardDiagram(): string {
  return wrap(
    '0 0 132 80',
    `<rect x="16.5" y="20.5" width="72" height="48" rx="2" fill="${PAPER}" stroke="${SOFT}" stroke-width="1.4"/>
     <rect x="10.5" y="14.5" width="72" height="48" rx="2" fill="${PAPER}" stroke="${INK}" stroke-width="1.6"/>
     <path d="M46.5 14.5v48" stroke="${SOFT}" stroke-width="1" stroke-dasharray="2.5 2.5"/>
     ${arrow(94, 40, 106)}
     <rect x="110.5" y="24.5" width="17" height="27" rx="1.5" fill="${PAPER}" stroke="${INK}" stroke-width="1.6"/>
     <path d="M110.5 24.5v27" stroke="${INK}" stroke-width="2.4"/>
     <path d="M110.5 30v3.5M110.5 42.5V46" stroke="${CUT}" stroke-width="3"/>`,
    'Sheets folded in half and stapled on the fold',
  );
}

export function soonDiagram(kind: string): string {
  if (kind === 'accordion') {
    return wrap(
      '0 0 132 80',
      `<path d="M14 22 34 14v52l-20 8zM34 14l20 8v52l-20-8M54 22l20-8v52l-20 8M74 14l20 8v52l-20-8M94 22l20-8v52l-20 8" fill="${PAPER}" stroke="${SOFT}" stroke-width="1.5"/>`,
      'Accordion fold',
    );
  }
  if (kind === 'poster') {
    return wrap(
      '0 0 132 80',
      `<rect x="22.5" y="10.5" width="87" height="59" rx="2" fill="${PAPER}" stroke="${SOFT}" stroke-width="1.5"/>
       <path d="M66 10.5v59M22.5 40h87M44 10.5v59M88 10.5v59" stroke="${SOFT}" stroke-width="1" stroke-dasharray="2.5 2.5"/>`,
      'Poster that folds down',
    );
  }
  return wrap(
    '0 0 132 80',
    `<rect x="40.5" y="12.5" width="26" height="56" rx="1.5" fill="${PAPER}" stroke="${SOFT}" stroke-width="1.5"/>
     <rect x="66.5" y="12.5" width="26" height="56" rx="1.5" fill="${PAPER}" stroke="${SOFT}" stroke-width="1.5"/>
     <path d="M66.5 12.5v56" stroke="${SOFT}" stroke-width="2.5"/>`,
    'Single folio',
  );
}

// ---------------------------------------------------------------- how to fold
const sheet = (x: number, y: number, w: number, h: number): string => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="2" fill="${PAPER}" stroke="${INK}" stroke-width="1.6"/>`;
const dash = (d: string): string => `<path d="${d}" stroke="${SOFT}" stroke-width="1.1" stroke-dasharray="3 3"/>`;
const curve = (d: string): string => `<path d="${d}" stroke="${CUT}" stroke-width="1.8"/>`;

const MINI_STEPS: FoldStepPicture[] = [
  {
    title: 'Fold the long way',
    text: 'Print on one side only. Fold the sheet in half top edge to bottom edge, crease well, then unfold.',
    svg: wrap('0 0 160 100', `${sheet(20.5, 18.5, 119, 64)}${dash('M20.5 50.5h119')}${curve('M142 22c12 8 12 48 0 56m0 0-1-6m1 6 6-2')}`, 'Fold the sheet in half the long way'),
  },
  {
    title: 'Make eight panels',
    text: 'Fold it in half the short way, then in half again. Open it out: you now have 8 panels.',
    svg: wrap('0 0 160 100', `${sheet(20.5, 18.5, 119, 64)}${dash('M50.25 18.5v64M80 18.5v64M109.75 18.5v64M20.5 50.5h119')}`, 'Sheet creased into eight panels'),
  },
  {
    title: 'Cut the middle',
    text: 'Fold in half the short way again. From the folded edge, cut along the centre crease to the next fold — only through the two middle panels (the dashed line on your print).',
    svg: wrap(
      '0 0 160 100',
      `${sheet(50.5, 18.5, 60, 64)}<path d="M50.5 18.5v64" stroke="${INK}" stroke-width="3"/>${dash('M80.25 18.5v64')}<path d="M50.5 50.5h29.75" stroke="${CUT}" stroke-width="2.4" stroke-dasharray="4 3"/><circle cx="90" cy="47" r="3.2" stroke="${CUT}" stroke-width="1.6"/><circle cx="90" cy="55" r="3.2" stroke="${CUT}" stroke-width="1.6"/>`,
      'Cut along the middle crease from the fold',
    ),
  },
  {
    title: 'Fold into a booklet',
    text: 'Open the sheet, fold it the long way, and push the two ends together so the slit opens into a cross. Flatten it with page 1, the cover, on the front.',
    svg: wrap(
      '0 0 160 100',
      `<path d="M80 14v72M44 50h72" stroke="${INK}" stroke-width="1.6"/><path d="M80 14l-14 18v36l14 18M80 14l14 18v36l-14 18M44 50l18-10h36l18 10-18 10H62z" fill="${PAPER}" stroke="${INK}" stroke-width="1.6"/>${curve('M26 50h10m-4-4 4 4-4 4M134 50h-10m4-4-4 4 4 4')}`,
      'Push the ends together into a cross shape, then flatten',
    ),
  },
];

const BOOKLET_STEPS: FoldStepPicture[] = [
  {
    title: 'Print both sides',
    text: 'Print double-sided with "flip on short edge", landscape, at 100% (turn off "Fit to page").',
    svg: wrap('0 0 160 100', `${sheet(24.5, 22.5, 90, 58)}<path d="M69.5 22.5v58" stroke="${SOFT}" stroke-dasharray="3 3"/>${curve('M120 30c14 6 14 38 0 44m0 0 1-6m-1 6 6 1')}<text x="47" y="56" font-size="14" font-family="Nunito, sans-serif" font-weight="800" fill="${SOFT}" text-anchor="middle">8</text><text x="92" y="56" font-size="14" font-family="Nunito, sans-serif" font-weight="800" fill="${INK}" text-anchor="middle">1</text>`, 'Print double-sided, flip on short edge'),
  },
  {
    title: 'Stack in print order',
    text: 'Keep the sheets in the order they print, with page 1 facing up on top.',
    svg: wrap('0 0 160 100', `${sheet(40.5, 34.5, 90, 54)}${sheet(34.5, 26.5, 90, 54)}${sheet(28.5, 18.5, 90, 54)}<text x="96" y="50" font-size="14" font-family="Nunito, sans-serif" font-weight="800" fill="${INK}" text-anchor="middle">1</text>`, 'Stack the sheets with page 1 on top'),
  },
  {
    title: 'Fold the stack',
    text: 'Fold the whole stack in half so page 1 ends up on the outside. Crease firmly along the spine.',
    svg: wrap('0 0 160 100', `<path d="M80 18v66" stroke="${INK}" stroke-width="2.4"/><path d="M80 18 120 24v60l-40-0z" fill="${PAPER}" stroke="${INK}" stroke-width="1.6"/><path d="M80 18 46 30v52l34 2z" fill="${PAPER}" stroke="${SOFT}" stroke-width="1.4"/>${curve('M40 26c-10 10-6 30 6 40')}`, 'Fold the stack in half'),
  },
  {
    title: 'Staple the fold',
    text: 'Open it flat and put two staples through the fold, about a quarter of the way in from each end. Close it, and trim the edges if you like.',
    svg: wrap('0 0 160 100', `${sheet(34.5, 18.5, 91, 64)}<path d="M80 18.5v64" stroke="${SOFT}" stroke-dasharray="3 3"/><path d="M80 30v10M80 61v10" stroke="${CUT}" stroke-width="3.4"/>`, 'Two staples along the fold'),
  },
];

export interface FoldStepPicture { title: string; text: string; svg: string }

const ACCORDION_STEPS: FoldStepPicture[] = [
  {
    title: 'Print both sheets',
    text: 'Print both sheets on one side only, landscape, at 100% (turn off "Fit to page"). Four tall panels on each.',
    svg: wrap('0 0 160 100', `${sheet(14.5, 22.5, 60, 56)}${sheet(85.5, 22.5, 60, 56)}${dash('M29.5 22.5v56M44.5 22.5v56M59.5 22.5v56M100.5 22.5v56M115.5 22.5v56M130.5 22.5v56')}`, 'Two sheets with four panels each'),
  },
  {
    title: 'Join into one strip',
    text: 'Glue or tape the right edge of sheet 1 to the left edge of sheet 2, so panels 1 to 8 run in a row.',
    svg: wrap('0 0 160 100', `${sheet(10.5, 34.5, 70, 34)}${sheet(80.5, 34.5, 70, 34)}${dash('M28 34.5v34M45.5 34.5v34M63 34.5v34M98 34.5v34M115.5 34.5v34M133 34.5v34')}`, 'One long strip of eight panels'),
  },
  {
    title: 'Fold zigzag',
    text: 'Fold along each dashed line, alternating forward and back, so it folds up like a fan with panel 1 on top.',
    svg: wrap('0 0 160 100', `<path d="M30 70 50 30 70 70 90 30 110 70 130 30" fill="none" stroke="${INK}" stroke-width="2"/>`, 'Zigzag folded strip'),
  },
];

export function foldSteps(format: string): FoldStepPicture[] {
  if (format === 'accordion') return ACCORDION_STEPS;
  return format === 'mini' || format === 'poster' ? MINI_STEPS : BOOKLET_STEPS;
}
