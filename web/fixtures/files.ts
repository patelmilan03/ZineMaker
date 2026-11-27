// Writes the shared fixtures, or checks the committed ones are up to date.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { buildFixtures } from './build.ts';

/** shared/fixtures/ at the repo root. */
export const FIXTURES_DIR = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../shared/fixtures');

/** Every generated file under the fixtures folder (README.md and other non-JSON files are hand-written). */
function existingJson(dir: string, base = ''): string[] {
  if (!fs.existsSync(dir)) return [];
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) => {
    const rel = base ? `${base}/${e.name}` : e.name;
    if (e.isDirectory()) return existingJson(path.join(dir, e.name), rel);
    return e.name.endsWith('.json') ? [rel] : [];
  });
}

export interface CheckResult {
  stale: string[];
  missing: string[];
  extra: string[];
}

/** Compares a fresh build with the files on disk, byte for byte. */
export function checkFixtures(dir = FIXTURES_DIR): CheckResult {
  const built = buildFixtures();
  const result: CheckResult = { stale: [], missing: [], extra: [] };
  for (const f of built) {
    const target = path.join(dir, f.path);
    if (!fs.existsSync(target)) result.missing.push(f.path);
    else if (!fs.readFileSync(target).equals(Buffer.from(f.content, 'utf8'))) result.stale.push(f.path);
  }
  const wanted = new Set(built.map((f) => f.path));
  result.extra = existingJson(dir).filter((p) => !wanted.has(p)).sort();
  return result;
}

/** Writes every fixture (LF, UTF-8) and deletes generated files that are no longer built. */
export function writeFixtures(dir = FIXTURES_DIR): string[] {
  const built = buildFixtures();
  for (const f of built) {
    const target = path.join(dir, f.path);
    fs.mkdirSync(path.dirname(target), { recursive: true });
    fs.writeFileSync(target, f.content, 'utf8');
  }
  const wanted = new Set(built.map((f) => f.path));
  for (const p of existingJson(dir)) if (!wanted.has(p)) fs.rmSync(path.join(dir, p));
  return built.map((f) => f.path);
}
