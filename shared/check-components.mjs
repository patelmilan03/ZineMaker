// Fails when a class or widget named in components.json no longer exists.
import { readFileSync, readdirSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const read = (dir, ext) =>
  readdirSync(resolve(root, dir), { recursive: true })
    .filter((f) => String(f).endsWith(ext))
    .map((f) => readFileSync(join(root, dir, String(f)), 'utf8'))
    .join('\n');
const css = read('web/src/styles', '.css');
const dart = read('app/lib', '.dart');
const { components } = JSON.parse(readFileSync(resolve(root, 'shared/components.json'), 'utf8'));

const missing = [];
for (const { name, web, flutter } of components) {
  for (const cls of web) {
    if (!new RegExp(`\\${cls}(?![\\w-])`).test(css)) missing.push(`${name}: web class ${cls}`);
  }
  for (const widget of flutter) {
    if (!new RegExp(`class ${widget}\\b`).test(dart)) missing.push(`${name}: Flutter widget ${widget}`);
  }
}
if (missing.length) {
  console.error(`Missing from shared/components.json:\n${missing.join('\n')}`);
  process.exit(1);
}
console.log(`${components.length} components found.`);
