// M5 "screens match zinemaker-handoff/screens/": the frozen demo and our app
// are driven through the same steps side by side, in the same browser and
// viewport, and each screen is compared with pixelmatch. The handoff PNGs are
// screenshots of that demo, so matching the live demo is the exact check.
// Runs in the 'app-desktop' and 'app-phone' projects.
import fs from 'node:fs';
import { fileURLToPath } from 'node:url';
import pixelmatch from 'pixelmatch';
import { expect, test, type Locator, type Page } from '@playwright/test';
import { decodePng } from './png-read.ts';
import { encodePngRgb } from '../../e2e-goldens/png.ts';
import { TYPE } from '../../src/core/config.ts';

const repo = fileURLToPath(new URL('../../..', import.meta.url)).split('\\').join('/').replace(/\/$/, '');
const DEMO_URL = `/@fs/${repo}/zinemaker-handoff/app/index.html`;
// Share of pixels allowed to differ (pixelmatch threshold 0.1). Measured
// differences are listed in docs/decisions.md D16f.
const LIMIT = 0.01;

type Step = { name: string; run: (page: Page) => Promise<void>; mask?: (page: Page) => Locator[] };

const settle = (page: Page, ms = 900) => page.waitForTimeout(ms);

const steps: Step[] = [
  {
    name: 'home',
    run: async (page) => {
      await expect(page.locator('#home-title')).toHaveText('Soft Geometry', { timeout: 60_000 });
      await settle(page, 1500);
    },
    // Deliberate changes (#86, #88): Edit replaces Export in the button row, the
    // cover has no edit button, and the privacy line says "your device".
    mask: (page) => [page.locator('.home-actions'), page.locator('.z-edit'), page.locator('.privacy')],
  },
  {
    name: 'new',
    run: async (page) => {
      await page.getByRole('button', { name: 'New', exact: true }).click();
      // Ours adds the template choice (#125); the demo has none.
      await page.addStyleTag({ content: '.template-block { display: none !important; }' });
      await settle(page);
    },
  },
  {
    name: 'editor',
    run: async (page) => {
      await page.getByRole('button', { name: 'Back', exact: true }).click();
      await expect(page.locator('#home-title')).toBeVisible();
      await settle(page, 500);
      await page.keyboard.press('ArrowLeft');
      await expect(page.locator('#home-title')).toHaveText('Night Walks');
      await settle(page, 700);
      await page.locator('.zine3d.is-center .z-edit, .home-actions button[aria-label="Edit"]').first().click();
      await expect(page.locator('.save-status')).toHaveText('Saved');
      // Ours adds a bold/italic/underline, alignment and font bar under each
      // text field (rich text); the demo has none, so it is hidden here and
      // checked in editor.spec.ts instead.
      await page.addStyleTag({ content: '.style-bar { display: none !important; }' });
      await settle(page, 1200);
    },
    // Ours adds undo/redo buttons to the header (D16b), which also narrows the title on phones.
    // The cover's Replace photo now sits above the title (#89) and has advanced controls (#90).
    mask: (page) => [page.locator('.screen.editor > .bar'), page.locator('.screen.editor .panel')],
  },
  {
    name: 'preview',
    run: async (page) => {
      await page.getByRole('button', { name: 'Preview in 3D' }).click();
      await settle(page, 1500);
    },
  },
  {
    name: 'export',
    run: async (page) => {
      await page.getByRole('button', { name: 'Export PDF' }).click();
      // Ours adds the optional supplies list (#87); the demo has none.
      await page.addStyleTag({ content: '.supplies { display: none !important; }' });
      await settle(page, 1200);
    },
  },
  {
    name: 'fold-tutorial',
    run: async (page) => {
      // Ours shows free users an "exports left" box (2026-12-02) that the demo
      // doesn't have; it makes the page taller, so scrolling to the link lands
      // 40 px apart. Take it out of the flow so the screen behind the sheet lines up.
      await page.locator('.quota-box').evaluateAll((els) => els.forEach((e) => ((e as HTMLElement).hidden = true)));
      // Same for the file type choice (PDF / JPEG / PNG) the demo doesn't have.
      await page.addStyleTag({ content: '[aria-label="File type"], [data-testid="format-note"] { display: none !important; }' });
      await page.getByRole('button', { name: 'How to fold' }).click();
      await expect(page.locator('.f3-chip')).toBeVisible({ timeout: 20_000 });
      await settle(page, 2500);
      await page.evaluate(() => {
        const s = document.querySelector<HTMLInputElement>('.f3-scrub')!;
        s.value = String(Number(s.max) * 0.83);
        s.dispatchEvent(new Event('input'));
      });
      await expect(page.locator('.f3-chip')).toHaveText('Step 6 of 7');
      await settle(page, 1200);
    },
  },
];

// Retired for the AmaaZine restyle (#204): the frozen demo is the old look, so a pixel match no longer applies.
// The print goldens (print.spec.ts) still guard the PDFs. Re-point this at the Penpot boards if wanted.
test.fixme('every screen matches the frozen demo', async ({ browser }, info) => {
  test.setTimeout(240_000);
  const ctxOpts = { viewport: info.project.use.viewport, deviceScaleFactor: 1, isMobile: info.project.use.isMobile, hasTouch: info.project.use.hasTouch };
  const demoCtx = await browser.newContext(ctxOpts);
  const oursCtx = await browser.newContext(ctxOpts);
  const demo = await demoCtx.newPage();
  const ours = await oursCtx.newPage();
  // Same animation: no time-based differences between the two runs.
  for (const p of [demo, ours]) await p.emulateMedia({ reducedMotion: 'reduce' });
  await demo.goto(DEMO_URL);
  // Deliberate change since the demo froze (2026-12-02): full-page text starts
  // smaller. Give the demo's live config the same rule (same module instance
  // the demo uses) so its export sheets and fold tutorial pages stay comparable.
  await demo.evaluate(
    async ([url, full]) => Object.assign((await import(url)).TYPE.full, full),
    [`/@fs/${repo}/zinemaker-handoff/app/js/config.js`, { ...TYPE.full }] as const,
  );
  await ours.addInitScript(() => localStorage.setItem('zm-no-tour', '1'));
  await ours.goto('/library');
  const results: string[] = [];
  const failures: string[] = [];
  for (const step of steps) {
    await step.run(demo);
    await step.run(ours);
    const a = decodePng(await demo.screenshot({ mask: step.mask?.(demo), animations: 'disabled' }));
    const b = decodePng(await ours.screenshot({ mask: step.mask?.(ours), animations: 'disabled' }));
    expect([b.width, b.height]).toEqual([a.width, a.height]);
    const diff = new Uint8Array(a.width * a.height * 4);
    const n = pixelmatch(a.data, b.data, diff, a.width, a.height, { threshold: 0.1 });
    const share = n / (a.width * a.height);
    results.push(`${step.name}: ${(share * 100).toFixed(3)}%`);
    if (share > LIMIT) {
      failures.push(step.name);
      fs.writeFileSync(info.outputPath(`${step.name}-diff.png`), encodePngRgb(diff, a.width, a.height));
      fs.writeFileSync(info.outputPath(`${step.name}-demo.png`), encodePngRgb(a.data, a.width, a.height));
      fs.writeFileSync(info.outputPath(`${step.name}-ours.png`), encodePngRgb(b.data, b.width, b.height));
    }
  }
  console.log(`[${info.project.name}] differing pixels: ${results.join(', ')}`);
  await info.attach('differences', { body: results.join('\n'), contentType: 'text/plain' });
  expect(failures, results.join(', ')).toEqual([]);
  await demoCtx.close();
  await oursCtx.close();
});
