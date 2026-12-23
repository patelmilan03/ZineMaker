// Fails when components.json and the Penpot snapshot disagree, or when a web
// class or Flutter widget named in it no longer exists.
import { readFileSync, readdirSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const read = (dir, ext) =>
  readdirSync(resolve(root, dir), { recursive: true })
    .filter((f) => String(f).endsWith(ext))
    .map((f) => readFileSync(join(root, dir, String(f)), 'utf8'))
    .join('\n');
const json = (path) => JSON.parse(readFileSync(resolve(root, path), 'utf8'));
const css = read('web/src/styles', '.css');
const dart = read('app/lib', '.dart');
const { components, codeOnly } = json('shared/components.json');
const drawn = json('shared/tokens/penpot.json').components;

const problems = [];
const covers = (entry, name) => name === entry || name.startsWith(`${entry} / `);
for (const name of drawn) {
  const owners = components.filter((c) => c.penpot.some((p) => covers(p, name)));
  if (owners.length !== 1) problems.push(`Penpot "${name}": listed ${owners.length} times`);
}
for (const { name, penpot } of components) {
  for (const p of penpot) {
    if (!drawn.some((d) => covers(p, d))) problems.push(`${name}: "${p}" is not in Penpot`);
  }
}
for (const { name, web, flutter } of [...components, ...codeOnly]) {
  for (const cls of web) {
    if (!new RegExp(`\\${cls}(?![\\w-])`).test(css)) problems.push(`${name}: web class ${cls} not found`);
  }
  for (const widget of flutter) {
    if (!new RegExp(`class ${widget}\\b`).test(dart)) problems.push(`${name}: Flutter widget ${widget} not found`);
  }
}
if (problems.length) {
  console.error(problems.join('\n'));
  process.exit(1);
}
console.log(`${components.length} components match Penpot; ${codeOnly.length} are in code only.`);
