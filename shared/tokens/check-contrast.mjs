// Fails when a web theme pairs colours people can't read (WCAG AA): 4.5:1 for
// text, 3:1 for icons, outlines and large type. Checks every theme, day and night.
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const TEXT = 4.5;
const SHAPE = 3;
/** [colour, what it sits on, the least contrast] */
const PAIRS = [
  ['on-mat', 'mat', TEXT],
  ['on-mat', 'mat-deep', TEXT],
  ['mat-pale', 'mat', TEXT],
  ['mat-pale', 'mat-deep', TEXT],
  ['on-ed', 'ed-mat', TEXT],
  ['on-ed', 'ed-deep', TEXT],
  ['ed-pale', 'ed-mat', TEXT],
  ['ed-pale', 'ed-deep', TEXT],
  ['text', 'surface', TEXT],
  ['text', 'surface-raised', TEXT],
  ['text', 'sunken', TEXT],
  ['text', 'accent-soft', TEXT],
  ['text-2', 'surface', TEXT],
  ['text-2', 'surface-raised', TEXT],
  ['text-2', 'sunken', TEXT],
  ['text-2', 'accent-soft', TEXT],
  ['disabled', 'disabled-bg', TEXT],
  ['on-action', 'action', TEXT],
  ['on-action', 'action-hover', TEXT],
  ['on-action-2', 'action-2', TEXT],
  ['on-solid', 'solid', TEXT],
  ['accent-ink', 'surface', TEXT],
  ['link', 'surface', TEXT],
  ['link', 'accent-soft', TEXT],
  ['warn-text', 'surface', TEXT],
  ['danger', 'surface', SHAPE],
  ['on-danger', 'danger', TEXT],
  ['border', 'surface', SHAPE],
  ['option-border', 'surface', SHAPE],
  ['select', 'zine-paper', SHAPE],
  ['focus-sheet', 'surface', SHAPE],
];

const channel = (v) => (v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4);
const luminance = (hex) => {
  const [r, g, b] = [1, 3, 5].map((i) => channel(parseInt(hex.slice(i, i + 2), 16) / 255));
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
};
export function contrast(a, b) {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (hi + 0.05) / (lo + 0.05);
}

/** Every pair below its minimum in one set of colours. */
export function failures(set) {
  return PAIRS.flatMap(([fg, bg, min]) => {
    if (!set[fg] || !set[bg]) return [`no colour for ${set[fg] ? bg : fg}`];
    const c = contrast(set[fg], set[bg]);
    return c < min ? [`${fg} on ${bg} is ${c.toFixed(2)}:1, needs ${min}:1`] : [];
  });
}

function main() {
  const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
  const { fixed, desk } = JSON.parse(readFileSync(resolve(root, 'shared/tokens/tokens.json'), 'utf8')).color;
  const values = (group) => Object.fromEntries(Object.entries(group).filter(([, t]) => t.$value).map(([k, t]) => [k, t.$value]));
  const themes = Object.entries(desk).filter(([k]) => !k.startsWith('$'));
  const base = { ...values(fixed), ...values(desk.mat) };
  let bad = 0;
  for (const [id, group] of themes) {
    const day = { ...base, ...values(group) };
    for (const [mode, set] of [['day', day], ['night', { ...day, ...values(group.night) }]]) {
      for (const f of failures(set)) {
        console.error(`${id} (${mode}): ${f}`);
        bad++;
      }
    }
  }
  if (bad) process.exit(1);
  console.log(`${themes.length} themes are readable, day and night.`);
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main();
