// Fails when tokens.json disagrees with the Penpot snapshot (penpot.json), or
// Penpot has a colour that nothing here takes or knowingly ignores.
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { colours } from './penpot.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const json = (name) => JSON.parse(readFileSync(resolve(here, name), 'utf8'));
const { theme } = json('tokens.json').color;
const { sets } = json('penpot.json');
const map = json('penpot-map.json');

const problems = [];
const slotValue = (id, slot) => (theme[id][slot] ?? theme.lime[slot])?.$value;
const used = new Set(map.unused);
for (const [id, setName] of [['lime', 'semantic'], ...Object.entries(map.themeSets)]) {
  const penpot = colours(sets, setName);
  const slots = { ...map.slots, ...map.themeSlots[id] };
  for (const [slot, token] of Object.entries(slots)) {
    if (!(token in penpot)) continue;
    used.add(token);
    if (slotValue(id, slot) !== penpot[token]) {
      problems.push(`${id} ${slot}: tokens.json has ${slotValue(id, slot)}, Penpot ${setName} ${token} is ${penpot[token]}`);
    }
  }
}
for (const setName of ['semantic', ...Object.values(map.themeSets)]) {
  for (const token of Object.keys(colours(sets, setName))) {
    if (!used.has(token)) problems.push(`Penpot ${setName} ${token} is not in penpot-map.json`);
  }
}
if (problems.length) {
  console.error(problems.join('\n'));
  process.exit(1);
}
console.log('tokens.json agrees with the Penpot snapshot.');
