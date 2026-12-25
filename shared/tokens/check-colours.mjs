// Fails when screen code writes a colour by hand instead of using a token.
// Transparent, black and white (any alpha) are allowed: they are shadows,
// sheens and masks, the same in every theme.
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const ROOTS = ['web/src', 'web/tutorial.html', 'app/lib'];
// Generated token files, and artwork whose colours are the picture itself.
const SKIP = new Set([
  'web/src/styles/tokens.css',
  'web/src/app/themes.gen.ts',
  'app/lib/ui/core/tokens_gen.dart',
  'web/src/art/art.js', // drawn sample photos
  'web/src/app/samples.ts', // sample zines: names a printing ink
  'web/src/desk/desk.js', // the front page's 3D desk: wood, metal, paper
  'web/src/tutorial/scene.ts', // 3D fold tutorial props
]);
// Folders that draw the user's printed pages (or benchmarks), not the interface.
const SKIP_DIRS = ['web/src/core', 'web/src/render', 'web/src/pdf', 'web/src/template', 'web/src/images', 'app/lib/platform', 'app/lib/bench', 'app/lib/domain'];

const hueless = (r, g, b) => (r === 0 && g === 0 && b === 0) || (r === 255 && g === 255 && b === 255);
const hex = (h) => {
  const s = h.length <= 4 ? [...h].map((c) => c + c).join('') : h;
  return [0, 2, 4].map((i) => parseInt(s.slice(i, i + 2), 16));
};

// CSS colour names, minus black, white and transparent.
const NAMED = `aliceblue antiquewhite aqua aquamarine azure beige bisque blanchedalmond blue blueviolet
brown burlywood cadetblue chartreuse chocolate coral cornflowerblue cornsilk crimson cyan darkblue
darkcyan darkgoldenrod darkgray darkgreen darkgrey darkkhaki darkmagenta darkolivegreen darkorange
darkorchid darkred darksalmon darkseagreen darkslateblue darkslategray darkslategrey darkturquoise
darkviolet deeppink deepskyblue dimgray dimgrey dodgerblue firebrick floralwhite forestgreen fuchsia
gainsboro ghostwhite gold goldenrod gray green greenyellow grey honeydew hotpink indianred indigo ivory
khaki lavender lavenderblush lawngreen lemonchiffon lightblue lightcoral lightcyan lightgoldenrodyellow
lightgray lightgreen lightgrey lightpink lightsalmon lightseagreen lightskyblue lightslategray
lightslategrey lightsteelblue lightyellow lime limegreen linen magenta maroon mediumaquamarine
mediumblue mediumorchid mediumpurple mediumseagreen mediumslateblue mediumspringgreen mediumturquoise
mediumvioletred midnightblue mintcream mistyrose moccasin navajowhite navy oldlace olive olivedrab
orange orangered orchid palegoldenrod palegreen paleturquoise palevioletred papayawhip peachpuff peru
pink plum powderblue purple rebeccapurple red rosybrown royalblue saddlebrown salmon sandybrown
seagreen seashell sienna silver skyblue slateblue slategray slategrey snow springgreen steelblue tan
teal thistle tomato turquoise violet wheat whitesmoke yellow yellowgreen`.split(/\s+/);
// A colour name counts only as (part of) the value of something that takes a colour.
const NAMED_VALUE = new RegExp(
  `(?:color|background|border(?:-[a-z]+)?|outline|shadow|fill|stroke|fillStyle|strokeStyle|shadowColor|backgroundColor|borderColor)` +
    `["']?\\s*[:=](?!=)[^;{}]*?(?<![\\w.$-])(${NAMED.join('|')})(?![\\w(-])`,
  'gi',
);
// A number written in Dart, decimal or hex.
const NUM = String.raw`(?:0[xX][0-9a-fA-F]+|\d*\.?\d+)`;

export function findRawColours(line, lang) {
  const found = [];
  const code = line.replace(/\/\/ .*$|\/\*.*?\*\//g, '');
  if (lang === 'dart') {
    for (const m of code.matchAll(/Color\(0[xX]([0-9a-fA-F]{8})\)/g)) if (!hueless(...hex(m[1].slice(2)))) found.push(m[0]);
    // Written-out channels only: a colour worked out from variables is fine.
    const literal = new RegExp(`\\b(?:Color\\.from(?:RGBO|ARGB)|HS[LV]Color\\.fromA?HS[LV])\\(\\s*${NUM}\\s*,\\s*${NUM}\\s*,\\s*${NUM}[^)]*\\)`, 'g');
    for (const m of code.matchAll(literal)) found.push(m[0]);
    for (const m of code.matchAll(/\bCupertinoColors\.(?!transparent\b|white\b|black\b)\w+/g)) found.push(m[0]);
    for (const m of code.matchAll(/\bColors\.(?!transparent\b|white\d*\b|black\d*\b)\w+/g)) found.push(m[0]);
  } else {
    for (const m of code.matchAll(/(?<![\w&])#([0-9a-fA-F]{8}|[0-9a-fA-F]{6}|[0-9a-fA-F]{3,4})\b(?![-\w])/g)) {
      // "#103" in a comment or string is an issue number, not a colour.
      // It is a colour when it follows a colon or opens a string.
      if (/^\d{3,4}$/.test(m[1]) && !/[:'"`]\s*$/.test(code.slice(0, m.index))) continue;
      if (!hueless(...hex(m[1]))) found.push(m[0]);
    }
    for (const m of code.matchAll(/rgba?\(\s*(\d+)[\s,]+(\d+)[\s,]+(\d+)[^)]*\)/g)) {
      if (!hueless(+m[1], +m[2], +m[3])) found.push(m[0]);
    }
    for (const m of code.matchAll(/\b(?:hsla?|hwb|lab|lch|oklab|oklch)\(\s*[\d.][^)]*\)/g)) found.push(m[0]);
    for (const m of code.matchAll(NAMED_VALUE)) found.push(m[1]);
  }
  return found;
}

function* files(path) {
  if (statSync(path).isFile()) return yield path;
  for (const name of readdirSync(path)) yield* files(join(path, name));
}

function main() {
  let bad = 0;
  for (const start of ROOTS) {
    for (const file of files(resolve(root, start))) {
      const name = relative(root, file).split('\\').join('/');
      if (SKIP.has(name) || SKIP_DIRS.some((d) => name.startsWith(d + '/'))) continue;
      const lang = name.endsWith('.dart') ? 'dart' : /\.(css|ts|js|html)$/.test(name) ? 'web' : null;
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
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main();
