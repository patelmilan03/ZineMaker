// Main screens of the built web app as PNGs, plus index.html that puts them
// beside the Android ones (app/test/screenshots_test.dart).
//   npm run build && npm run screenshots
import { chromium } from '@playwright/test';
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { preview } from 'vite';

const web = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const out = resolve(web, 'screenshots');
mkdirSync(out, { recursive: true });

const SCREENS = ['home', 'menu', 'new', 'editor', 'export'];
const server = await preview({ root: web, preview: { port: 4317 } });
const url = server.resolvedUrls.local[0];
const browser = await chromium.launch({ executablePath: process.env.CHROMIUM_PATH || undefined });
const problems = [];

for (const theme of ['mat', 'lime', 'dark']) {
  for (const screen of SCREENS) {
    // The same size as the Android test's phone.
    const page = await browser.newPage({ viewport: { width: 393, height: 851 }, deviceScaleFactor: 2 });
    await page.addInitScript((t) => localStorage.setItem('zm-theme', t), theme);
    const click = async (name) => {
      await page.getByRole('button', { name, exact: true }).first().click();
      await page.waitForTimeout(1500);
    };
    const skipTour = () => page.getByRole('button', { name: 'Skip' }).click({ timeout: 1500 }).catch(() => {});
    try {
      await page.goto(`${url}library`);
      await page.waitForTimeout(2000);
      await skipTour();
      if (screen === 'menu') await click('Menu');
      if (screen === 'new') await click('New zine');
      if (screen === 'editor' || screen === 'export') {
        await click('Edit');
        await skipTour();
      }
      if (screen === 'export') await click('Export');
      await page.waitForTimeout(500);
      await page.screenshot({ path: resolve(out, `${theme}-${screen}.png`) });
    } catch (error) {
      problems.push(`${theme} ${screen}: ${error.message.split('\n')[0]}`);
    }
    await page.close();
  }
}
await browser.close();
await server.close();

const cell = (src) => `<img src="${src}" width="393" alt="${src}">`;
writeFileSync(
  resolve(out, 'index.html'),
  `<!doctype html><meta charset="utf-8"><title>Web and Android screens</title>
<style>body{font:16px sans-serif;margin:24px}img{border:1px solid;margin:0 16px 24px 0;vertical-align:top}</style>
${['mat', 'lime', 'dark']
  .flatMap((t) => SCREENS.map((s) => `<h2>${t}: ${s} (web, Android)</h2>${cell(`${t}-${s}.png`)}${cell(`android/${t}-${s}.png`)}`))
  .join('\n')}
`,
);
if (problems.length) {
  console.error(problems.join('\n'));
  process.exit(1);
}
