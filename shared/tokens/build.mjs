// Turns shared/tokens/tokens.json into the web CSS variables, the web theme
// list and the Flutter colours. No dependencies.
//   node shared/tokens/build.mjs          write the generated files
//   node shared/tokens/build.mjs --check  fail if any of them is out of date
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const tokens = JSON.parse(readFileSync(resolve(root, 'shared/tokens/tokens.json'), 'utf8'));
const { fixed, theme } = tokens.color;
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
const css = [
  `/* ${HEADER} */`,
  `:root {\n  color-scheme: light;\n${vars(base)}\n${vars(values(fixed))}\n${sizes}\n}`,
  ...themes
    .filter((t) => t.id !== 'lime')
    .map((t) => `:root[data-theme=${t.id}] {\n${t.dark ? '  color-scheme: dark;\n' : ''}${vars(t.set)}\n}`),
].join('\n') + '\n';

const q = (s) => `'${s}'`;
const ts = `// ${HEADER}
import type { Theme } from './theme';

export const THEMES: readonly Theme[] = [
${themes
  .map((t) => {
    const c = { ...base, ...t.set };
    const swatch = [c.paper, c.action, c['action-2'], c.accent].map(q).join(', ');
    return `  { id: ${q(t.id)}, name: ${q(t.name)}, swatch: [${swatch}], color: ${q(c.paper)} },`;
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
// --action-hover exists only for the web's mouse pointer.
const appSlots = Object.keys(base).filter((k) => k !== 'action-hover');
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

class ZmPalette {
  const ZmPalette({
    required this.id,
    required this.name,
    this.dark = false,
${appSlots.map((k) => `    required this.${dn(k)},`).join('\n')}
  });

  final String id;
  final String name;
  final bool dark;
${appSlots.map((k) => `  final Color ${dn(k)};`).join('\n')}

  /// Paper, primary, secondary, accent: the four dots on a picker tile.
  List<Color> get swatch => [paper, action, action2, accent];
}

const zmPalettes = <ZmPalette>[
${themes
  .map((t) => {
    const c = { ...base, ...t.set };
    return `  ZmPalette(\n    id: ${q(t.id)},\n    name: ${q(t.name)},\n${t.dark ? '    dark: true,\n' : ''}${appSlots.map((k) => `    ${dn(k)}: ${argb(c[k])},`).join('\n')}\n  ),`;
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
