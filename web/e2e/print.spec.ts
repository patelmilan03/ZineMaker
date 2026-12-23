// M3 acceptance (D3c, D14): for every golden zine, the web pipeline's PDF
// must match the frozen demo's: same sheets and sizes, page images placed
// within ±0.05 mm, and rasters equal within the pixel tolerance.
import fs from 'node:fs';
import { expect, test, type Page } from '@playwright/test';
import { goldenCases } from './golden/cases.ts';

type Harness = 'zmDemo' | 'zmOurs';

async function open(page: Page, path: string, harness: Harness): Promise<void> {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(String(e)));
  await page.goto(path);
  await page.waitForFunction((h) => Boolean((window as never)[h]), harness);
  await page.evaluate((h) => (window as unknown as Record<string, { ready: Promise<boolean> }>)[h]!.ready, harness);
  expect(errors, `${path} errors`).toEqual([]);
}

async function build(page: Page, harness: Harness, name: string): Promise<string> {
  return page.evaluate(
    ([h, n]) => (window as unknown as Record<string, { build: (n: string) => Promise<string> }>)[h]!.build(n),
    [harness, name] as const,
  );
}

for (const c of goldenCases().filter((g) => !g.newer)) {
  test(`${c.name} matches the demo`, async ({ context }, testInfo) => {
    const demoPage = await context.newPage();
    await open(demoPage, '/e2e/demo.html', 'zmDemo');
    const demoPdf = await build(demoPage, 'zmDemo', c.name);
    await demoPage.close();

    const oursPage = await context.newPage();
    await open(oursPage, '/e2e/ours.html', 'zmOurs');
    const oursPdf = await build(oursPage, 'zmOurs', c.name);
    const result = await oursPage.evaluate(
      ([a, b, maskCheckLine]) =>
        (window as unknown as { zmOurs: { compare: (a: string, b: string, o: { maskCheckLine: boolean }) => Promise<unknown> } }).zmOurs.compare(
          a,
          b,
          { maskCheckLine },
        ),
      [demoPdf, oursPdf, c.test] as const,
    ) as {
      sheets: number;
      failures: string[];
      results: Array<{ index: number; diffRatio: number; placements: number; diffPng: string | null }>;
    };

    const summary = result.results.map((r) => `sheet ${r.index}: ${r.placements} pages, ${(r.diffRatio * 100).toFixed(4)}% px differ`).join('\n');
    await testInfo.attach('summary', { body: summary, contentType: 'text/plain' });
    if (result.failures.length > 0) {
      // Keep the evidence: both PDFs and a diff image per failing sheet.
      fs.writeFileSync(testInfo.outputPath('demo.pdf'), Buffer.from(demoPdf, 'base64'));
      fs.writeFileSync(testInfo.outputPath('ours.pdf'), Buffer.from(oursPdf, 'base64'));
      for (const r of result.results) {
        if (!r.diffPng) continue;
        const file = testInfo.outputPath(`diff-sheet-${r.index}.png`);
        fs.writeFileSync(file, Buffer.from(r.diffPng.split(',')[1]!, 'base64'));
        await testInfo.attach(`diff sheet ${r.index}`, { path: file, contentType: 'image/png' });
      }
    }
    expect(result.failures, summary).toEqual([]);
    expect(result.sheets).toBeGreaterThan(0);
  });
}
