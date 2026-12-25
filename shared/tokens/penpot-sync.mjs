// Reads tokens and component names from the live Penpot file (never writes to it).
//   PENPOT_TOKEN=... node shared/tokens/penpot-sync.mjs          update penpot.json
//   PENPOT_TOKEN=... node shared/tokens/penpot-sync.mjs --check  fail if it has drifted
// The token is a Penpot access token (Your account, Access tokens).
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const FILE_ID = '250bbed6-231d-8173-8009-2004d81b6732';
const FEATURES = 'fdata/path-data,design-tokens/v1,variants/v1,layout/grid,components/v2,plugins/runtime,styles/v2,fdata/shape-data-type';
/** Left out until Milan says it is finished. */
const SKIP = /cutting.?mat/i;
const snapshot = resolve(dirname(fileURLToPath(import.meta.url)), 'penpot.json');

const token = process.env.PENPOT_TOKEN;
if (!token) throw new Error('Set PENPOT_TOKEN to a Penpot access token.');
const response = await fetch(`https://design.penpot.app/api/rpc/command/get-file?id=${FILE_ID}`, {
  headers: { authorization: `Token ${token}`, accept: 'application/json', 'x-features': FEATURES },
});
if (!response.ok) throw new Error(`Penpot answered ${response.status}`);
const { data } = await response.json();

const flat = (value, path, out) => {
  if (value && typeof value === 'object') {
    for (const [k, v] of Object.entries(value)) flat(v, `${path}.${k}`, out);
  } else out[path] = String(value);
};
const walk = (node, path, out) => {
  if (!node || typeof node !== 'object') return;
  if (node.$value !== undefined) return flat(node.$value, path, out);
  for (const [k, v] of Object.entries(node)) walk(v, path ? `${path}.${k}` : k, out);
};
const byName = (o) => Object.fromEntries(Object.entries(o).sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0)));

const sets = {};
for (const [name, set] of Object.entries(data.tokensLib)) {
  if (name.startsWith('$') || SKIP.test(name)) continue;
  const out = {};
  walk(set, '', out);
  sets[name] = byName(out);
}
const components = [
  ...new Set(
    Object.values(data.components)
      .filter((c) => !c.deleted)
      .map((c) => (c.path ? `${c.path} / ` : '') + c.name)
      .filter((n) => !SKIP.test(n))
      .map((n) => n.replace(/^Themed \/ (.+?) \/ .*$/, 'Themed / $1')),
  ),
].sort();

const old = JSON.parse(readFileSync(snapshot, 'utf8'));
const next = { $description: old.$description, sets: byName(sets), components };
if (process.argv.includes('--check')) {
  const lines = (s) => [
    ...Object.entries(s.sets).flatMap(([set, v]) => Object.entries(v).map(([k, x]) => `${set}.${k} = ${x}`)),
    ...s.components.map((c) => `component ${c}`),
  ];
  const was = new Set(lines(old));
  const now = new Set(lines(next));
  const changed = [...[...was].filter((l) => !now.has(l)).map((l) => `- ${l}`), ...[...now].filter((l) => !was.has(l)).map((l) => `+ ${l}`)];
  if (changed.length) {
    console.error(`Penpot has changed since penpot.json was written:\n${changed.join('\n')}`);
    process.exit(1);
  }
  console.log('penpot.json matches Penpot.');
} else {
  writeFileSync(snapshot, `${JSON.stringify(next, null, 2)}\n`);
}
