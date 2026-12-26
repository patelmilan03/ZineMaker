// AmaaZine — app-wide configuration.
// Ported from zinemaker-handoff/app/js/config.js (M1). Everything a product
// decision might change lives here: the name, tier rules, text limits, print
// settings. Pure: no DOM, so it ports 1:1 to a Dart `const` config (M2).

export const APP = {
  name: 'AmaaZine',
  version: '0.5.0', // of the ported core, frozen for the shared fixtures; the version people see is __APP_VERSION__ (vite.config.ts)
} as const;

// ---------------------------------------------------------------------------
// Tiers. One map: feature key -> 'free' | 'pro'.
// The UI asks `isAllowed(key, proUnlocked)` and never hard-codes a tier.
// ---------------------------------------------------------------------------
export type Tier = 'free' | 'pro';

export const TIERS: Readonly<Record<string, Tier>> = {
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
  'layout.swap': 'free', // moved from Pro (free-vs-pro.md)
  'layout.custom': 'pro',
  // Free today, planned Pro (Milan, 2026-12-21). isAllowed() returns true for every key, so none of
  // these is locked; the list is the record of what will move to Pro one day (docs/free-vs-pro.md).
  'format.folio': 'pro',
  'format.accordion': 'pro',
  'format.poster': 'pro',
  'layout.twoPhotos': 'pro',
  'layout.photoSpread': 'pro',
  // Page backgrounds
  'background.squares': 'free',
  'background.dots': 'pro',
  'background.photoMat': 'free', // grid or plain border around Fit photos
  'background.spacing': 'pro',
  'background.color': 'pro',
  'background.opacity': 'pro',
  // Text blocks: alignment and bold/italic/underline are free; sans and serif
  // are free; the other four fonts are Pro (change freely here). A block
  // with no font chosen keeps Courier Prime, as before.
  'text.align': 'free',
  'text.styles': 'free',
  'font.mono': 'pro',
  'font.sans': 'free',
  'font.serif': 'free',
  'font.hand': 'pro',
  'font.display': 'pro',
  'font.condensed': 'pro',
  // Account quotas (D5-T3, D6e): free accounts are limited by the constants below.
  'zines.unlimited': 'pro',
  'exports.unlimited': 'pro',
};

/** Zine creations a free account gets for its lifetime (D5-T3). */
export const FREE_ZINE_LIMIT = 1;
/** Print-ready PDF exports a free account gets per calendar month (D6e). */
export const FREE_EXPORTS_PER_MONTH = 5;

/**
 * Public keys that may sign a Pro pass (see core/pro.ts), by key id, as
 * base64url of the raw 32-byte Ed25519 public key. Keep the current key and
 * the next one here so the signing key can be rotated without a lock-out.
 * Empty until the friend-key signer exists: with no keys, no pass is accepted.
 */
export const PRO_PASS_KEYS: Readonly<Record<string, string>> = {k1:'6NBntikswl8HgkzohZlvEXvo6UrXdZuUA2sEbLg-lK0'};

/**
 * Public keys that may sign an account Pro pass (the `entitlement` Edge
 * Function). Kept apart from the friend keys so neither kind of pass can be
 * used as the other.
 */
export const ACCOUNT_PASS_KEYS: Readonly<Record<string, string>> = { a1: 'NVAh1voNbvI6HQYIbRNfeNs8A3VnRU6O1f5p84KYjHs' };

/** Supabase project for Pro sign-in. Both values are public by design. */
export const SUPABASE = {
  url: 'https://aajchmdnyeemjgdmjdjf.supabase.co',
  publishableKey: 'sb_publishable_X677EXiOp1vO0EW8HdHbbg_yuuPQxZT',
} as const;

/**
 * Off until there is a domain for the sending address: Supabase's own mailer
 * can't put the code in the email (docs/pro-sign-in.md).
 */
export const EMAIL_SIGN_IN: boolean = false;

// ZineMaker is fully free (Milan, 2026-12-16): nothing is locked. The tier map
// above stays only so the Pro pass and account code keep compiling; every
// feature is allowed and none is shown as Pro.
export function isAllowed(_featureKey: string, _proUnlocked: boolean): boolean {
  return true;
}

export function isProFeature(_featureKey: string): boolean {
  return false;
}

// Formats offered on the New Zine screen.
/** 'posterSheet' is internal: the poster side of a poster zine is page 1 drawn at the size of the whole sheet. */
export type FormatKey = 'mini' | 'booklet' | 'accordion' | 'poster' | 'posterSheet';
export type PaperKey = 'a4' | 'letter' | 'a3' | 'a5';

// Accordion is web-only for now (Android follows), so it is not in this shared table; see ACCORDION.
export const FORMATS: Readonly<Record<'mini' | 'booklet', { key: FormatKey; label: string; pageCounts: readonly number[] }>> = {
  mini: { key: 'mini', label: 'Mini-zine', pageCounts: [8] },
  booklet: { key: 'booklet', label: 'Stapled booklet', pageCounts: [4, 8, 12, 16, 20] }, // 4 pages is the Single folio
};

/** Accordion: 8 panels in one long strip, two sheets joined end to end (free today, planned Pro). */
export const ACCORDION = { key: 'accordion', label: 'Accordion', pageCounts: [8] } as const;
/** Poster zine: a mini-zine sheet with one big poster on the other side (free today, planned Pro). */
export const POSTER = { key: 'poster', label: 'Poster zine', pageCounts: [8] } as const;

export const PAPERS: Readonly<Record<PaperKey, { key: PaperKey; label: string; detail: string }>> = {
  a4: { key: 'a4', label: 'A4', detail: '297 × 210 mm' },
  letter: { key: 'letter', label: 'US Letter', detail: '11 × 8.5 in' },
  a3: { key: 'a3', label: 'A3', detail: '420 × 297 mm' },
  a5: { key: 'a5', label: 'A5', detail: '210 × 148 mm' },
};

export const DEFAULT_PAPER: PaperKey = 'a4';

// ---------------------------------------------------------------------------
// Text limits (placeholders, tune freely).
// ---------------------------------------------------------------------------
export const TEXT_LIMITS = {
  caption: 140, // short caption at the bottom of a text page
  full: 600, // full-page text, auto-shrinks
  title: 48, // cover title
  back: 80, // back cover line
  name: 60, // library name
} as const;

// Print typography. Sizes scale with page width so a mini-zine and an
// A5 booklet both read well. All values in points (1pt = 1/72 in).
export const TYPE = {
  family: 'Courier Prime',
  fallback: '"Courier New", Courier, monospace',
  // Courier Prime is monospaced: every glyph, regular and bold, advances
  // 1228 units of a 2048-unit em (read from the font files, D11e).
  advanceEm: 1228 / 2048,
  lineHeight: 1.35,
  // size = clamp(pageWidthMm / divisor, min, max)
  caption: { divisor: 8, min: 8, max: 14 },
  full: { maxDivisor: 10, maxMin: 8, maxMax: 14, minDivisor: 10, minMin: 7, minMax: 11 },
  title: { maxDivisor: 4, maxMax: 36, minPt: 9, maxLines: 3 },
  // The title on a label over a full-page photo is larger.
  label: { maxDivisor: 2.7, maxMax: 54, minPt: 9, maxLines: 3 },
  back: { divisor: 10, min: 7, max: 11 },
} as const;

/** Full-page text size choice; scales the starting (largest) size. Missing on a page = medium. */
export type TextSize = 'small' | 'medium' | 'large';
export const TEXT_SIZES: readonly TextSize[] = ['small', 'medium', 'large'];
export const TEXT_SIZE_SCALE: Record<TextSize, number> = { small: 0.8, medium: 1, large: 1.3 };

// ---------------------------------------------------------------------------
// Text block styling: alignment and font, chosen per text block.
// ---------------------------------------------------------------------------
export type BlockAlign = 'left' | 'center' | 'right' | 'justify';
export const BLOCK_ALIGNS: readonly BlockAlign[] = ['left', 'center', 'right', 'justify'];

export type FontId = 'mono' | 'sans' | 'serif' | 'hand' | 'display' | 'condensed';

export interface FontDef {
  id: FontId;
  label: string;
  family: string; // CSS / Flutter family name
  regular: number; // weight drawn for plain text
  bold: number; // weight drawn for bold text
  feature: string; // tier key
}

/**
 * Bundled OFL-1.1 fonts, all from @fontsource 5.3.0 (latin + latin-ext).
 * Advance widths live in fontmetrics.ts (generated by
 * app/tool/make_text_fonts.py), so text fits the same on both platforms.
 * 'mono' is the original Courier Prime and the default.
 */
export const FONTS: Readonly<Record<FontId, FontDef>> = {
  mono: { id: 'mono', label: 'Typewriter', family: 'Courier Prime', regular: 400, bold: 700, feature: 'font.mono' },
  sans: { id: 'sans', label: 'Sans', family: 'Inter', regular: 400, bold: 700, feature: 'font.sans' },
  serif: { id: 'serif', label: 'Serif', family: 'Lora', regular: 400, bold: 700, feature: 'font.serif' },
  hand: { id: 'hand', label: 'Handwritten', family: 'Caveat', regular: 400, bold: 700, feature: 'font.hand' },
  display: { id: 'display', label: 'Display', family: 'Playfair Display', regular: 700, bold: 900, feature: 'font.display' },
  condensed: { id: 'condensed', label: 'Condensed', family: 'Oswald', regular: 400, bold: 700, feature: 'font.condensed' },
};
export const FONT_IDS: readonly FontId[] = ['mono', 'sans', 'serif', 'hand', 'display', 'condensed'];
export const DEFAULT_FONT: FontId = 'mono';
/** Italic is drawn as a slant of this many em per em of height, the same on every platform. */
export const ITALIC_SKEW = 0.2;
/** Underline thickness and offset below the baseline, in em. */
export const UNDERLINE = { thicknessEm: 0.06, offsetEm: 0.12 } as const;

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
} as const;

export const IMAGES = {
  previewMaxEdge: 1600, // on-screen editing copy
  previewQuality: 0.85,
  acceptedTypes: 'image/*',
} as const;

// Photo transform limits.
export const PHOTO = {
  zoomMin: 1,
  zoomMax: 5,
  fineRotateMin: -45,
  fineRotateMax: 45,
  fitBorderRatio: 0.06, // paper border in Fit mode, share of the slot's short side
} as const;

// Colours used when drawing pages. Print uses pure white so no ink is wasted.
export const PAPER_COLOR = { screen: '#fbfaf6', print: '#ffffff' } as const;
export const INK_COLOR = '#1d1c22';

export const AUTOSAVE_MS = 450;

// ---------------------------------------------------------------------------
// Page backgrounds (paper styles). A zine has a default; each page can
// override the pattern. Spacing, ink and strength are zine-wide.
// ---------------------------------------------------------------------------
export type PatternKey = 'none' | 'squares' | 'dots';
export type InkKey = 'grey' | 'blue' | 'green' | 'sepia' | 'pink';
export type PhotoMat = 'grid' | 'plain';

export interface BackgroundSettings {
  pattern: PatternKey;
  spacingMm: number;
  color: InkKey;
  opacity: number;
  photoMat: PhotoMat;
}

export const BACKGROUND = {
  patterns: {
    none: { key: 'none', label: 'Plain', feature: null },
    squares: { key: 'squares', label: 'Squares', feature: 'background.squares' },
    dots: { key: 'dots', label: 'Dots', feature: 'background.dots' },
  } as Readonly<Record<PatternKey, { key: PatternKey; label: string; feature: string | null }>>,
  // The free tier always prints with these values.
  defaults: { pattern: 'none', spacingMm: 5, color: 'grey', opacity: 0.55, photoMat: 'grid' } as Readonly<BackgroundSettings>,
  spacingOptionsMm: [3, 4, 5, 6, 8, 10],
  colors: {
    grey: { label: 'Grey', hex: '#8f8d9c' },
    blue: { label: 'Blue', hex: '#4f86c9' },
    green: { label: 'Green', hex: '#4f9a72' },
    sepia: { label: 'Sepia', hex: '#a2774e' },
    pink: { label: 'Pink', hex: '#d0668f' },
  } as Readonly<Record<InkKey, { label: string; hex: string }>>,
  opacityMin: 0.15,
  opacityMax: 1,
  lineMm: 0.12, // square grid line weight
  dotMm: 0.5, // dot diameter
} as const;
