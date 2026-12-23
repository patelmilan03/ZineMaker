// Turns shared/tokens/tokens.json into the web CSS variables, the web theme
// list and the Flutter colours. No dependencies.
//   node shared/tokens/build.mjs          write the generated files
//   node shared/tokens/build.mjs --check  fail if any of them is out of date
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const tokens = JSON.parse(readFileSync(resolve(root, 'shared/tokens/tokens.json'), 'utf8'));
// `desk` is the cutting mat look both apps use. `theme` is the look before it,
// kept because Penpot's older pages still hold it.
const { fixed, theme, desk } = tokens.color;
// Spacing, radius, border, shadow and type have one value in every theme, so
// they come straight from the Penpot snapshot.
const { sets } = JSON.parse(readFileSync(resolve(root, 'shared/tokens/penpot.json'), 'utf8'));
const group = (set, prefix) =>
  Object.entries(sets[set])
    .filter(([k]) => k.startsWith(prefix))
    .map(([k, v]) => [k.slice(prefix.length), v])
    .sort(([, a], [, b]) => Number(a) - Number(b));
const spacing = group('spacing', 'space.');
const radius = group('radius', 'radius.');
const border = group('border', 'border.');
const shadows = ['sm', 'md', 'lg', 'focus'].map((name) => {
  const at = (key) => sets.shadow[`shadow.${name}.0.${key}`];
  return { name, x: at('offsetX'), y: at('offsetY'), blur: at('blur') };
});
const types = [...new Set(Object.keys(sets.typography).map((k) => k.split('.')[1]))].map((name) => {
  const at = (key) => sets.typography[`type.${name}.${key}`];
  return { name, family: at('fontFamilies.0'), size: at('fontSizes'), weight: at('fontWeights'), tracking: at('letterSpacing'), line: at('lineHeights') };
});
const px = (n) => (n === '0' ? '0' : `${n}px`);
const entries = (group) => Object.entries(group).filter(([k]) => !k.startsWith('$'));
const values = (group) => Object.fromEntries(entries(group).map(([k, t]) => [k, t.$value]));
const base = values(theme.lime);
const themes = entries(theme).map(([id, group]) => ({ id, ...group.$extensions, set: values(group) }));
const HEADER = 'Generated from shared/tokens/tokens.json and penpot.json by shared/tokens/build.mjs. Do not edit.';

for (const t of themes) {
  for (const slot of Object.keys(t.set)) {
    if (!(slot in base)) throw new Error(`theme ${t.id}: unknown slot ${slot}`);
  }
}

// Grid lines are the mat's text colour, faint: a new theme never has to pick them.
const alpha = (hex, a) => hex + Math.round(a * 255).toString(16).padStart(2, '0');
const withLines = (set, all) => {
  const out = { ...set };
  if (set['on-mat']) Object.assign(out, { 'mat-line': alpha(all['on-mat'], 0.09), 'mat-major': alpha(all['on-mat'], 0.18) });
  if (set['on-ed']) Object.assign(out, { 'ed-line': alpha(all['on-ed'], 0.055), 'ed-major': alpha(all['on-ed'], 0.11) });
  return out;
};
const deskBase = Object.fromEntries(entries(desk.mat).filter(([k]) => k !== 'night').map(([k, t]) => [k, t.$value]));
const desks = entries(desk).map(([id, { night, ...group }]) => ({ id, ...group.$extensions, set: values(group), night: values(night) }));
for (const t of desks) {
  for (const slot of [...Object.keys(t.set), ...Object.keys(t.night)]) {
    if (!(slot in deskBase)) throw new Error(`desk theme ${t.id}: unknown slot ${slot}`);
  }
}

const vars = (set, indent = '  ') => Object.entries(set).map(([k, v]) => `${indent}--${k}: ${v};`).join('\n');
const sizes = [
  ...spacing.map(([k, v]) => `  --space-${k}: ${px(v)};`),
  ...radius.map(([k, v]) => `  --radius-${k}: ${px(v)};`),
  ...border.map(([k, v]) => `  --border-${k}: ${px(v)};`),
  // The focus shadow takes the theme's second colour, the others its shadow colour.
  ...shadows.map((s) => `  --shadow-${s.name}: ${px(s.x)} ${px(s.y)} ${px(s.blur)} var(--${s.name === 'focus' ? 'action-2' : 'shadow-color'});`),
  ...types.flatMap((t) => [
    `  --type-${t.name}-size: ${px(t.size)};`,
    `  --type-${t.name}-weight: ${t.weight};`,
    `  --type-${t.name}-line: ${t.line};`,
    `  --type-${t.name}-tracking: ${t.tracking === '0' ? '0' : `${t.tracking}em`};`,
  ]),
].join('\n');
// The front page shows a light mat's night colours by day ('deep'), but its
// sheets of paper stay as they are.
const onMat = /^(mat|on-mat|ed-|on-ed|shadow-color|action|on-action$)/;
const deep = (set) => Object.fromEntries(Object.entries(set).filter(([k]) => onMat.test(k)));
const css = [
  `/* ${HEADER} */`,
  `:root {\n  color-scheme: light;\n${vars(withLines(deskBase, deskBase))}\n${vars(values(fixed))}\n${sizes}\n}`,
  ...desks.flatMap((t) => {
    const at = t.id === 'mat' ? ':root' : `:root[data-theme=${t.id}]`;
    const day = t.id === 'mat' ? [] : [`${at} {\n${t.dark ? '  color-scheme: dark;\n' : ''}${vars(withLines(t.set, { ...deskBase, ...t.set }))}\n}`];
    return [...day, `${at}[data-mode=night] {\n  color-scheme: dark;\n${vars(withLines(t.night, t.night))}\n}`, `${at}[data-mode=deep] {\n${vars(withLines(deep(t.night), t.night))}\n}`];
  }),
].join('\n') + '\n';

const q = (s) => `'${s}'`;
const ts = `// ${HEADER}
import type { Theme } from './theme';

export const THEMES: readonly Theme[] = [
${desks
  .map((t) => {
    const c = { ...deskBase, ...t.set };
    const swatch = [c.mat, c.surface, c.action, c['action-2']].map(q).join(', ');
    return `  { id: ${q(t.id)}, name: ${q(t.name)}, dark: ${t.dark}, swatch: [${swatch}], day: ${q(c.mat)}, night: ${q(t.night.mat)} },`;
  })
  .join('\n')}
];
`;

const camel = (s) => s.replace(/-(\w)/g, (_, c) => c.toUpperCase());
const argb = (hex) => {
  const h = hex.slice(1);
  const a = h.length === 8 ? h.slice(6) : 'ff';
  return `Color(0x${(a + h.slice(0, 6)).toUpperCase()})`;
};
// --action-hover exists only for the web's mouse pointer. The slots a night
// can change are one group, so a palette holds a day set and a night set.
const matSlots = [...new Set(desks.flatMap((t) => Object.keys(t.night)))].filter((k) => k !== 'action-hover');
const sheetSlots = Object.keys(deskBase).filter((k) => k !== 'action-hover' && !matSlots.includes(k));
const dartName = { 'action-2': 'action2', 'on-action-2': 'onAction2', 'text-2': 'text2', 'shadow-color': 'shadow' };
const dn = (k) => dartName[k] ?? camel(k);
const dartStep = { '2xs': 'xxs', '2xl': 'xxl', '3xl': 'xxxl', '4xl': 'xxxxl' };
const doubles = (name, list) =>
  `abstract final class ${name} {\n${list.map(([k, v]) => `  static const double ${dartStep[k] ?? k} = ${v};`).join('\n')}\n}`;
const family = { Rubik: 'Rubik', 'Plus Jakarta Sans': 'PlusJakartaSans' };
const dartSizes = [
  doubles('ZmSpace', spacing),
  doubles('ZmRadius', radius),
  doubles('ZmBorder', border),
  `/// Offsets of the hard shadows. The colour is the theme's.\nabstract final class ZmShadowOffset {\n${shadows.map((s) => `  static const ${s.name} = Offset(${s.x}, ${s.y});`).join('\n')}\n}`,
  `/// Text styles without a colour.\nabstract final class ZmType {\n${types
    .map((t) => {
      const spacingPx = Math.round(Number(t.tracking) * Number(t.size) * 1000) / 1000;
      return `  static const ${camel(t.name)} = TextStyle(\n    fontFamily: ${q(family[t.family])},\n    fontSize: ${t.size},\n    fontWeight: FontWeight.w${t.weight},\n    letterSpacing: ${spacingPx},\n    height: ${t.line},\n  );`;
    })
    .join('\n')}\n}`,
].join('\n\n');
const dart = `// ${HEADER}
import 'package:flutter/painting.dart';

/// Colours that are the same in every theme (paper, spines, shadows).
abstract final class ZmFixed {
${entries(fixed).map(([k, t]) => `  /// ${t.$description}\n  static const ${dn(k)} = ${argb(t.$value)};`).join('\n')}
}

${dartSizes}

/// The surface things lie on. Grid lines are its text colour, faint.
class ZmMat {
  const ZmMat({
${matSlots.map((k) => `    required this.${dn(k)},`).join('\n')}
  });

${matSlots.map((k) => `  final Color ${dn(k)};`).join('\n')}
}

class ZmPalette {
  const ZmPalette({
    required this.id,
    required this.name,
    this.dark = false,
    required this.day,
    required this.night,
${sheetSlots.map((k) => `    required this.${dn(k)},`).join('\n')}
  });

  final String id;
  final String name;
  final bool dark;
  final ZmMat day;
  final ZmMat night;
${sheetSlots.map((k) => `  final Color ${dn(k)};`).join('\n')}

  /// Mat, paper, primary, secondary: the colours on a picker tile.
  List<Color> get swatch => [${['mat', 'surface', 'action', 'action-2'].map((k) => (matSlots.includes(k) ? 'day.' : '') + dn(k)).join(', ')}];
}

const zmPalettes = <ZmPalette>[
${desks
  .map((t) => {
    const c = { ...deskBase, ...t.set };
    const mat = (set) => `ZmMat(\n${matSlots.map((k) => `      ${dn(k)}: ${argb(set[k])},`).join('\n')}\n    )`;
    return `  ZmPalette(\n    id: ${q(t.id)},\n    name: ${q(t.name)},\n${t.dark ? '    dark: true,\n' : ''}    day: ${mat(c)},\n    night: ${mat({ ...c, ...t.night })},\n${sheetSlots.map((k) => `    ${dn(k)}: ${argb(c[k])},`).join('\n')}\n  ),`;
  })
  .join('\n')}
];
`;

const outputs = {
  'web/src/styles/tokens.css': css,
  'web/src/app/themes.gen.ts': ts,
  'app/lib/ui/core/tokens_gen.dart': dart,
};
let stale = 0;
for (const [path, text] of Object.entries(outputs)) {
  const file = resolve(root, path);
  if (process.argv.includes('--check')) {
    let current = '';
    try {
      current = readFileSync(file, 'utf8').replace(/\r\n/g, '\n');
    } catch {
      // missing counts as stale
    }
    if (current !== text) {
      console.error(`${path} is out of date: run node shared/tokens/build.mjs`);
      stale++;
    }
  } else {
    writeFileSync(file, text);
  }
}
process.exit(stale ? 1 : 0);
