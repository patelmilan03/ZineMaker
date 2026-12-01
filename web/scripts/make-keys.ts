// Make friend Pro keys.
//   node scripts/make-keys.ts <count> [label prefix]  > keys.txt   (the list to hand out)
// Writes keys-<timestamp>.sql next to where you run it; run that against D1:
//   npx wrangler d1 execute zinemaker-keys --remote --file keys-<timestamp>.sql
// Only hashes go in the SQL, so keep keys.txt: it is the only copy of the keys.
import fs from 'node:fs';
import { generateKey, hashKey, normalizeKey } from '../functions/_lib/keys.ts';

const count = Number(process.argv[2]);
const label = (process.argv[3] ?? '').replace(/'/g, "''");
if (!Number.isInteger(count) || count < 1 || count > 200) {
  console.error('usage: node scripts/make-keys.ts <count 1-200> [label]');
  process.exit(1);
}
const now = Math.floor(Date.now() / 1000);
const sql: string[] = [];
for (let i = 1; i <= count; i++) {
  const key = generateKey();
  const { hash, keyId } = await hashKey(normalizeKey(key)!);
  const l = label ? `${label} ${i}` : '';
  sql.push(`INSERT INTO keys (key_hash, key_id, label, max_devices, created_at) VALUES ('${hash}', '${keyId}', '${l}', 2, ${now});`);
  console.log(`${key}${l ? `  # ${l}` : ''}  (id ${keyId})`);
}
const file = `keys-${now}.sql`;
fs.writeFileSync(file, sql.join('\n') + '\n');
console.error(`\nWrote ${file}. Run it on D1, then hand out the keys above.`);
