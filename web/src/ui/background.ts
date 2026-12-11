// Background (paper style) controls: pattern pickers and the zine-wide sheet.
// Ported from the demo's ui/background.js.
import { h, icon, openSheet, segmented, slider, type SegOption } from './dom.ts';
import { BACKGROUND, type BackgroundSettings, type InkKey, type PatternKey, type PhotoMat } from '../core/config.ts';
import { zineBackground, type Zine } from '../core/model.ts';
import type { App } from '../app/app.ts';

const PATTERN_ICON: Record<string, string> = { none: 'blank', squares: 'grid', dots: 'dots' };

type PatternDef = { key: PatternKey; label: string; feature: string | null };
const patterns = (): PatternDef[] => Object.values(BACKGROUND.patterns) as PatternDef[];

/** Options for a pattern picker; locked ones still show, with a lock. */
export function patternOptions(app: App, { withDefault = false, icons = true } = {}): SegOption[] {
  const opts: SegOption[] = patterns().map((p) => ({
    value: p.key,
    label: p.label,
    icon: icons ? PATTERN_ICON[p.key] : null,
    locked: p.feature ? !app.isAllowed(p.feature) : false,
  }));
  return withDefault ? [{ value: 'inherit', label: 'Same as zine' }, ...opts] : opts;
}

/** True if the pattern can be chosen; otherwise opens the upgrade sheet. */
export function canUsePattern(app: App, pattern: string): boolean {
  const feature = patterns().find((p) => p.key === pattern)?.feature;
  if (!feature || app.isAllowed(feature)) return true;
  app.openUpgrade();
  return false;
}

export interface BackgroundSheetOptions {
  app: App;
  zine: Zine;
  /** Called with the full new background after every change; `live` while a slider moves. */
  onChange: (bg: BackgroundSettings, live?: boolean) => void;
  onResetPages?: () => void;
  hasOverrides?: () => boolean;
  drawPreview?: (canvas: HTMLCanvasElement, bg: BackgroundSettings) => void;
}

/** Zine-wide background sheet. */
export function openBackgroundSheet({ app, zine, onChange, onResetPages, hasOverrides, drawPreview }: BackgroundSheetOptions): void {
  let bg = zineBackground(zine);
  const set = (patch: Partial<BackgroundSettings>, live = false) => {
    bg = { ...bg, ...patch };
    onChange(bg, live);
    paint();
  };

  const previewCanvas = h('canvas', { class: 'bg-preview', 'aria-hidden': 'true' });
  const paint = () => drawPreview?.(previewCanvas, bg);

  // pattern for every page
  const pattern = segmented({
    label: 'Background for all pages',
    options: patternOptions(app),
    value: bg.pattern,
    onChange: (v) => {
      if (!canUsePattern(app, v)) return;
      pattern.setValue(v);
      set({ pattern: v as PatternKey });
    },
  });

  // around Fit photos (free)
  const mat = segmented({
    label: 'Around photos in Fit mode',
    options: [
      { value: 'grid', label: 'Grid shows' },
      { value: 'plain', label: 'Plain border' },
    ],
    value: bg.photoMat,
    onChange: (v) => {
      mat.setValue(v);
      set({ photoMat: v as PhotoMat });
    },
  });

  // Pro fine-tune
  const fineLocked = !(app.isAllowed('background.spacing') && app.isAllowed('background.color') && app.isAllowed('background.opacity'));
  const spacingChips = BACKGROUND.spacingOptionsMm.map((mm) => {
    const b = h('button', { class: 'chip', type: 'button', 'aria-pressed': String(mm === bg.spacingMm), text: `${mm} mm` });
    b.addEventListener('click', () => {
      spacingChips.forEach((c) => c.setAttribute('aria-pressed', String(c === b)));
      set({ spacingMm: mm });
    });
    return b;
  });
  const swatches = (Object.entries(BACKGROUND.colors) as Array<[InkKey, { label: string; hex: string }]>).map(([key, c]) => {
    const b = h(
      'button',
      { class: 'swatch', type: 'button', role: 'radio', 'aria-checked': String(key === bg.color), 'aria-label': c.label, title: c.label },
      h('span', { class: 'swatch-dot', style: { background: c.hex } }),
    );
    b.addEventListener('click', () => {
      swatches.forEach((s) => s.setAttribute('aria-checked', String(s === b)));
      set({ color: key });
    });
    return b;
  });
  const strength = slider({
    id: 'bg-strength',
    label: 'Strength',
    min: BACKGROUND.opacityMin * 100,
    max: BACKGROUND.opacityMax * 100,
    step: 5,
    value: Math.round(bg.opacity * 100),
    format: (v) => `${Math.round(v)}%`,
    onInput: (v) => set({ opacity: v / 100 }, true),
    onChange: (v) => set({ opacity: v / 100 }),
  });
  const fineFields = h(
    'fieldset',
    { class: 'controls', disabled: fineLocked },
    h('legend', { class: 'sr-only', text: 'Spacing, ink colour and strength' }),
    h('p', { class: 'field-label', text: 'Spacing' }),
    h('div', { class: 'chips wrap' }, spacingChips),
    h('p', { class: 'field-label', text: 'Ink colour' }),
    h('div', { class: 'swatches', role: 'radiogroup', 'aria-label': 'Ink colour' }, swatches),
    strength,
  );
  const fine = h(
    'div',
    { class: `fine${fineLocked ? ' is-locked' : ''}` },
    h('div', { class: 'fine-head' }, h('p', { class: 'li-title', text: 'Fine-tune' }), h('span', { class: 'pro-badge' }, icon(fineLocked ? 'lock' : 'sparkle', 14), 'Pro')),
    fineLocked ? h('p', { class: 'note', text: 'Free zines print a 5 mm grid in light grey. Pro lets you change the spacing, ink colour and strength.' }) : null,
    fineFields,
    fineLocked
      ? h('button', {
          class: 'lock-cover',
          type: 'button',
          'aria-label': 'Spacing, ink colour and strength are Pro features. See what’s in Pro',
          onClick: () => app.openUpgrade(),
        })
      : null,
  );

  const reset = h('button', { class: 'link-btn', type: 'button', text: 'Set every page back to this default' });
  reset.addEventListener('click', () => {
    onResetPages?.();
    reset.hidden = true;
  });
  reset.hidden = !hasOverrides?.();

  openSheet({
    title: 'Zine background',
    className: 'bg-sheet',
    body: [
      h(
        'div',
        { class: 'bg-top' },
        previewCanvas,
        h(
          'div',
          { class: 'group' },
          h('p', { class: 'field-label', text: 'All pages' }),
          pattern,
          h('p', { class: 'note', text: 'Any page can still pick its own background in the editor.' }),
          reset,
        ),
      ),
      h('div', { class: 'group' }, h('p', { class: 'field-label', text: 'Around photos in Fit mode' }), mat),
      fine,
    ],
  });
  paint();
}

/** A small CSS swatch that looks like the pattern, for chips. */
export function patternSwatch(pattern: string): HTMLSpanElement {
  return h('span', { class: `pat-swatch ${pattern}`, 'aria-hidden': 'true' });
}
