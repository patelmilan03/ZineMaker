// Shared fixture generator (D2b, D11).
//   npm run fixtures         write shared/fixtures/**/*.json from the TypeScript core
//   npm run fixtures:check   write nothing; exit 1 if any file is stale, missing or extra
// Runs on Node's built-in TypeScript support (D11d): node scripts/fixtures.ts
import { checkFixtures, FIXTURES_DIR, writeFixtures } from '../fixtures/files.ts';

if (process.argv.includes('--check')) {
  const { stale, missing, extra } = checkFixtures();
  const problems = [
    ...stale.map((p) => `stale:   ${p}`),
    ...missing.map((p) => `missing: ${p}`),
    ...extra.map((p) => `extra:   ${p}`),
  ];
  if (problems.length > 0) {
    console.error(`Shared fixtures are out of date. Run \`npm run fixtures\` in web/ and commit the result.\n${problems.join('\n')}`);
    process.exit(1);
  }
  console.log(`Shared fixtures are up to date (${FIXTURES_DIR}).`);
} else {
  const written = writeFixtures();
  console.log(`Wrote ${written.length} fixture files to ${FIXTURES_DIR}:\n${written.map((p) => `  ${p}`).join('\n')}`);
}
