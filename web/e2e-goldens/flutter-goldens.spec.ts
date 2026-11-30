// Writes the Flutter reference images (open question F2, Milan chose a
// committed set): every sheet side of every golden zine (D14e), built by the
// web pipeline and rasterised with pdfjs at 150 DPI, the same way the M3
// comparison does. Output: shared/goldens/<case>/sheet-<n>.png.
// Run with `npm run goldens` after a deliberate change to web print output.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from '@playwright/test';
import { goldenCases } from '../e2e/golden/cases.ts';
import { encodePngRgb } from './png.ts';

const outRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../shared/goldens');

for (const c of goldenCases()) {
  test(`reference images for ${c.name}`, async ({ page }) => {
    await page.goto('/e2e/ours.html');
    await page.waitForFunction(() => Boolean((window as never)['zmOurs']));
    type H = { ready: Promise<boolean>; build: (n: string) => Promise<string>; sheets: (b: string) => Promise<Array<{ width: number; height: number; rgba: string }>> };
    await page.evaluate(() => (window as unknown as { zmOurs: H }).zmOurs.ready);
    const rasters = await page.evaluate(async (name) => {
      const h = (window as unknown as { zmOurs: H }).zmOurs;
      return h.sheets(await h.build(name));
    }, c.name);
    const dir = path.join(outRoot, c.name);
    fs.rmSync(dir, { recursive: true, force: true });
    fs.mkdirSync(dir, { recursive: true });
    rasters.forEach((r, i) => {
      const png = encodePngRgb(Buffer.from(r.rgba, 'base64'), r.width, r.height);
      fs.writeFileSync(path.join(dir, `sheet-${i + 1}.png`), png);
    });
  });
}
