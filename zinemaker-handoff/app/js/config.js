// ZineMaker — app-wide configuration.
// Everything a product decision might change lives here: the name, tier rules,
// text limits, print settings. Keep this file free of DOM code so it ports
// 1:1 to a Dart `const` config later.

export const APP = {
  name: 'ZineMaker', // working title, rename here only
  version: '0.1 demo',
};

// ---------------------------------------------------------------------------
// Tiers. One map: feature key -> 'free' | 'pro'.
// The UI asks `isAllowed(key, proUnlocked)` and never hard-codes a tier.
// ---------------------------------------------------------------------------
export const TIERS = {
  'format.mini': 'free',
  'format.booklet': 'free',
  'pages.8': 'free',
  'pages.12': 'pro',
  'pages.16': 'pro',
  'pages.20': 'pro',
  'paper.a4': 'free',
  'paper.letter': 'free',
  'paper.a3': 'pro',
  'paper.a5': 'pro',
  'photo.fillFit': 'free',
  'export.pdf': 'free',
  'layout.change': 'pro',
  'layout.swap': 'pro',
  'layout.custom': 'pro',
  // Page backgrounds
  'background.squares': 'free',
  'background.dots': 'pro',
  'background.photoMat': 'free', // grid or plain border around Fit photos
  'background.spacing': 'pro',
  'background.color': 'pro',
  'background.opacity': 'pro',
};

export function isAllowed(featureKey, proUnlocked) {
  const tier = TIERS[featureKey];
  if (tier === undefined) return false; // unknown features stay locked
  return tier === 'free' || Boolean(proUnlocked);
}

export function isProFeature(featureKey) {
  return TIERS[featureKey] === 'pro';
}

// Formats offered on the New Zine screen.
export const FORMATS = {
  mini: { key: 'mini', label: 'Mini-zine', pageCounts: [8] },
  booklet: { key: 'booklet', label: 'Stapled booklet', pageCounts: [8, 12, 16, 20] },
};

export const PAPERS = {
  a4: { key: 'a4', label: 'A4', detail: '297 × 210 mm' },
  letter: { key: 'letter', label: 'US Letter', detail: '11 × 8.5 in' },
  a3: { key: 'a3', label: 'A3', detail: '420 × 297 mm' },
  a5: { key: 'a5', label: 'A5', detail: '210 × 148 mm' },
};

export const DEFAULT_PAPER = 'a4';

// ---------------------------------------------------------------------------
// Text limits (placeholders, tune freely).
// ---------------------------------------------------------------------------
export const TEXT_LIMITS = {
  caption: 140, // short caption at the bottom of a text page
  full: 600, // full-page text, auto-shrinks
  title: 48, // cover title
  back: 80, // back cover line
  name: 60, // library name
};

// Print typography. Sizes scale with page width so a mini-zine and an
// A5 booklet both read well. All values in points (1pt = 1/72 in).
export const TYPE = {
  family: 'Courier Prime',
  fallback: '"Courier New", Courier, monospace',
  lineHeight: 1.35,
  // size = clamp(pageWidthMm / divisor, min, max)
  caption: { divisor: 8, min: 8, max: 14 },
  full: { maxDivisor: 6, maxMin: 10, maxMax: 22, minDivisor: 10, minMin: 7, minMax: 11 },
  title: { maxDivisor: 4, maxMax: 36, minPt: 9, maxLines: 3 },
  back: { divisor: 10, min: 7, max: 11 },
};

// ---------------------------------------------------------------------------
// Print + image settings.
// ---------------------------------------------------------------------------
export const PRINT = {
  dpi: 300, // export resolution
  testSheetDpi: 120, // the fold-check sheet needs no detail
  jpegQuality: 0.92,
  // Photo resolution badges in the editor (effective DPI at the slot size).
  goodDpi: 300, // at or above: no badge
  lowDpi: 150, // below: red "low res" badge; between: amber DPI badge
  cutLine: { dash: [4, 3], width: 0.6, gray: 0.45 },
};

export const IMAGES = {
  previewMaxEdge: 1600, // on-screen editing copy
  previewQuality: 0.85,
  acceptedTypes: 'image/*',
};

// Photo transform limits.
export const PHOTO = {
  zoomMin: 1,
  zoomMax: 5,
  fineRotateMin: -45,
  fineRotateMax: 45,
  fitBorderRatio: 0.06, // paper border in Fit mode, share of the slot's short side
};

// Colours used when drawing pages. Print uses pure white so no ink is wasted.
export const PAPER_COLOR = { screen: '#fbfaf6', print: '#ffffff' };
export const INK_COLOR = '#1d1c22';

export const AUTOSAVE_MS = 450;

// ---------------------------------------------------------------------------
// Page backgrounds (paper styles). A zine has a default; each page can
// override the pattern. Spacing, ink and strength are zine-wide.
// ---------------------------------------------------------------------------
export const BACKGROUND = {
  patterns: {
    none: { key: 'none', label: 'Plain', feature: null },
    squares: { key: 'squares', label: 'Squares', feature: 'background.squares' },
    dots: { key: 'dots', label: 'Dots', feature: 'background.dots' },
  },
  // The free tier always prints with these values.
  defaults: { pattern: 'none', spacingMm: 5, color: 'grey', opacity: 0.55, photoMat: 'grid' },
  spacingOptionsMm: [3, 4, 5, 6, 8, 10],
  colors: {
    grey: { label: 'Grey', hex: '#8f8d9c' },
    blue: { label: 'Blue', hex: '#4f86c9' },
    green: { label: 'Green', hex: '#4f9a72' },
    sepia: { label: 'Sepia', hex: '#a2774e' },
    pink: { label: 'Pink', hex: '#d0668f' },
  },
  opacityMin: 0.15,
  opacityMax: 1,
  lineMm: 0.12, // square grid line weight
  dotMm: 0.5, // dot diameter
};
