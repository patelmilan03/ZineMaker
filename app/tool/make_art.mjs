// Saves the drawn pictures of the starters, the samples and Staple's sample photos as WebP
// for the app. They are drawn by the web's own web/src/art/art.js, so both
// apps start from the same pictures.
//   node tool/make_art.mjs   (from app/, after `npm ci` in web/)
import { readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { resolve } from 'node:path';

const web = resolve('../web');
const { chromium } = createRequire(resolve(web, 'package.json'))('@playwright/test');
const NAMES = [
  ...[0, 1, 2, 3, 4].map((n) => `field.${n}`),
  ...[0, 1, 2, 3, 4, 5, 6, 7].map((n) => `soft.${n}`),
  ...['road.5', 'lane.2', 'moon.6', 'windows.8', 'lamp.3', 'road.14', 'shutter.4', 'windows.21'].map((n) => `night.${n}`),
  ...['auto.pink', 'chai.lemon', 'crow.sky', 'umbrella.tang', 'chappal.pink', 'kite.sky', 'cat.lemon'].map((n) => `street.${n}`),
];
const browser = await chromium.launch({ executablePath: process.env.CHROMIUM_PATH || undefined, channel: process.env.CHROMIUM_CHANNEL || undefined });
const page = await browser.newPage();
const source = readFileSync(resolve(web, 'src/art/art.js'), 'utf8').replace('export function drawArt', 'window.drawArt = function drawArt');
await page.setContent('<!doctype html>');
await page.addScriptTag({ content: `(() => {${source}})();` });
for (const name of NAMES) {
  const url = await page.evaluate((n) => window.drawArt(n).toDataURL('image/webp', 0.75), name);
  const bytes = Buffer.from(url.split(',')[1], 'base64');
  writeFileSync(`assets/art/${name}.webp`, bytes);
  console.log(name, bytes.length);
}
await browser.close();
