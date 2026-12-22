// Fails when screen code writes a colour by hand instead of using a token.
// Transparent, black and white (any alpha) are allowed: they are shadows,
// sheens and masks, the same in every theme.
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const ROOTS = ['web/src', 'web/index.html', 'app/lib/ui'];
// Generated token files, and artwork whose colours are the picture itself.
const SKIP = new Set([
  'web/src/styles/tokens.css',
  'web/src/app/themes.gen.ts',
  'app/lib/ui/core/tokens_gen.dart',
  'web/src/app/samples.ts', // drawn sample photos
  'web/src/tutorial/scene.ts', // 3D fold tutorial props
  'web/index.html', // browser chrome colour before the app loads
]);
// Folders that draw the user's printed pages, not the interface.
const SKIP_DIRS = ['web/src/core', 'web/src/render', 'web/src/pdf', 'web/src/template', 'web/src/images'];

const hueless = (r, g, b) => (r === 0 && g === 0 && b === 0) || (r === 255 && g === 255 && b === 255);
const hex = (h) => {
  const s = h.length <= 4 ? [...h].map((c) => c + c).join('') : h;
  return [0, 2, 4].map((i) => parseInt(s.slice(i, i + 2), 16));
};

export function findRawColours(line, lang) {
  const found = [];
  const code = line.replace(/\/\/ .*$|\/\*.*?\*\//g, '');
  if (lang === 'dart') {
    for (const m of code.matchAll(/Color\(0x([0-9a-fA-F]{8})\)/g)) if (!hueless(...hex(m[1].slice(2)))) found.push(m[0]);
    for (const m of code.matchAll(/Color\.from(?:RGBO|ARGB)\(\s*\d+\s*,\s*\d+\s*,\s*\d+[^)]*\)/g)) found.push(m[0]);
    for (const m of code.matchAll(/\bColors\.(?!transparent\b|white\d*\b|black\d*\b)\w+/g)) found.push(m[0]);
  } else {
    for (const m of code.matchAll(/(?<![\w&])#([0-9a-fA-F]{8}|[0-9a-fA-F]{6}|[0-9a-fA-F]{3,4})\b(?![-\w])/g)) {
      // "#103" in a comment or string is an issue number, not a colour.
      if (/^\d{3,4}$/.test(m[1])) continue;
      if (!hueless(...hex(m[1]))) found.push(m[0]);
    }
    for (const m of code.matchAll(/rgba?\(\s*(\d+)[\s,]+(\d+)[\s,]+(\d+)[^)]*\)/g)) {
      if (!hueless(+m[1], +m[2], +m[3])) found.push(m[0]);
    }
    for (const m of code.matchAll(/hsla?\(\s*\d[^)]*\)/g)) found.push(m[0]);
  }
  return found;
}

function* files(path) {
  if (statSync(path).isFile()) return yield path;
  for (const name of readdirSync(path)) yield* files(join(path, name));
}

let bad = 0;
for (const start of ROOTS) {
  for (const file of files(resolve(root, start))) {
    const name = relative(root, file).split('\\').join('/');
    if (SKIP.has(name) || SKIP_DIRS.some((d) => name.startsWith(d + '/'))) continue;
    const lang = name.endsWith('.dart') ? 'dart' : /\.(css|ts|html)$/.test(name) ? 'web' : null;
    if (!lang || name.endsWith('.g.dart')) continue;
    readFileSync(file, 'utf8').split('\n').forEach((line, i) => {
      for (const c of findRawColours(line, lang)) {
        console.error(`${name}:${i + 1}: raw colour ${c}`);
        bad++;
      }
    });
  }
}
if (bad) {
  console.error(`\n${bad} raw colour(s). Add a token to shared/tokens/tokens.json and use it.`);
  process.exit(1);
}
console.log('No raw colours in screen code.');
