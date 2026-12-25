// node --test shared/tokens/check-colours.test.mjs
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { findRawColours } from './check-colours.mjs';

const caught = {
  web: ['color: red;', 'border: 2px solid rebeccapurple;', 'color:#f00', 'color: #123;', "c.fillStyle = '#ff0000'",
    'color: oklch(0.7 0.1 200)', 'el.style.color = "hotpink"', 'background: rgba(10, 20, 30, 0.5)'],
  dart: ['Color(0xFFFF0000)', 'Color(0XFFFF0000)', 'Colors.red', 'CupertinoColors.systemRed',
    'Color.fromARGB(255, 200, 0, 0)', 'Color.fromARGB(0xFF, 0xC0, 0, 0)', 'HSLColor.fromAHSL(1, 200, .5, 0.5)'],
};
const allowed = {
  web: ['color: white;', 'background: transparent', 'color: var(--pink-400)', 'color: var(--red)', '// see #103',
    'box-shadow: 0 2px rgba(0, 0, 0, .3)', 'border-color: color-mix(in srgb, var(--ink) 20%, transparent)', 'if (color === theme.red) return;'],
  dart: ['Colors.white70', 'Colors.transparent', 'Color(0x33000000)', 'Color.fromARGB(a, r, g, b)', 'ZmFixed.shade'],
};

for (const [lang, lines] of Object.entries(caught)) {
  test(`${lang}: raw colours are caught`, () => {
    for (const line of lines) assert.notDeepEqual(findRawColours(line, lang), [], line);
  });
}
for (const [lang, lines] of Object.entries(allowed)) {
  test(`${lang}: tokens, black, white and transparent pass`, () => {
    for (const line of lines) assert.deepEqual(findRawColours(line, lang), [], line);
  });
}
