// Page styles, single covers, help notes and the cover title's colour (#249 to #253).
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { expect, test, type Page } from '@playwright/test';

const IMAGES = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../../shared/test-images');

test.beforeEach(({ context }) => context.addInitScript(() => localStorage.setItem('zm-no-tour', '1')));

async function openEditor(page: Page): Promise<void> {
  await page.goto('/library');
  await expect(page.locator('#home-title')).toHaveText('Soft Geometry', { timeout: 30_000 });
  await page.getByRole('button', { name: 'Edit', exact: true }).click();
  await expect(page.locator('.save-status')).toHaveText('Saved');
  await expect(page.locator('.screen-host')).toHaveCount(1); // the slide between screens has finished
}

const strip = (page: Page, name: string) => page.getByRole('navigation', { name: 'Pages' }).getByRole('button', { name, exact: true });
const width = (page: Page, selector: string) => page.locator(selector).first().evaluate((el) => el.clientWidth);

test('the covers stand alone, as big as the pages inside, and the panel keeps its width (#251, #253)', async ({ page }) => {
  await openEditor(page);
  await expect(page.locator('.pg')).toHaveCount(1);
  await expect(page.locator('.thumb')).toHaveCount(5);
  const tools = await width(page, '.panel');
  const cover = await width(page, '.pg');
  await page.getByTestId('open-text').click();
  expect(await width(page, '.panel')).toBe(tools);
  await strip(page, 'Pages 2–3').click();
  await expect(page.locator('.pg')).toHaveCount(2);
  expect(await width(page, '.pg')).toBe(cover);
  await strip(page, 'Back cover').click();
  await expect(page.locator('.pg')).toHaveCount(1);
  await expect(page.locator('.pg')).toHaveAttribute('data-page', '8');
  expect(await width(page, '.pg')).toBe(cover);
});

test('a scrollbar that takes up room does not squeeze the tools (#253)', async ({ page }) => {
  await openEditor(page);
  expect(await page.locator('.panel').evaluate((el) => getComputedStyle(el).scrollbarGutter)).toBe('stable');
});

test('help opens over the page without moving a tool, and closes (#252)', async ({ page }) => {
  await openEditor(page);
  const tops = () => page.locator('.panel button').evaluateAll((els) => els.map((el) => el.getBoundingClientRect().top));
  const btn = page.getByRole('button', { name: 'Help: Photo reaches' });
  await btn.scrollIntoViewIfNeeded();
  const before = await tops();
  await btn.click();
  await expect(page.getByRole('tooltip')).toBeInViewport({ ratio: 1 });
  await expect(page.getByRole('tooltip')).toContainText('borderless printing');
  expect(await tops()).toEqual(before);
  await page.locator('.panel h2').first().click({ force: true });
  await expect(page.getByRole('tooltip')).toHaveCount(0);
  await btn.click();
  await page.keyboard.press('Escape');
  await expect(page.getByRole('tooltip')).toHaveCount(0);
  await expect(page).toHaveURL(/\/zine\//);
});

test('page styles: four photos, down to one and back, and undo (#250)', async ({ page }) => {
  await openEditor(page);
  await strip(page, 'Pages 2–3').click();
  const style = (id: string) => page.getByTestId(`style-${id}`);
  const boxes = page.locator('[data-testid^="item-"]');
  await expect(style('fullPage')).toHaveAttribute('aria-pressed', 'true');
  await style('four').click();
  await expect(style('four')).toHaveAttribute('aria-pressed', 'true');
  await expect(boxes).toHaveCount(3);
  // Without the bottom edge, whose last row covers a part of a pixel and shifts by one shade when painted again.
  const drawn = () =>
    page.locator('.pg[data-page="2"] canvas').evaluate((c: HTMLCanvasElement) => {
      const part = Object.assign(document.createElement('canvas'), { width: c.width, height: c.height - 2 });
      part.getContext('2d')!.drawImage(c, 0, 0);
      return part.toDataURL();
    });
  // Add photo fills the empty places one by one.
  for (let i = 0; i < 3; i++) {
    const before = await drawn();
    const chooser = page.waitForEvent('filechooser');
    await page.getByTestId('add-item-photo').click();
    await (await chooser).setFiles(path.join(IMAGES, 'square.png'));
    await expect.poll(drawn).not.toBe(before);
    await expect(page.locator('.pg-busy:visible')).toHaveCount(0);
    await expect(boxes).toHaveCount(3);
  }
  await expect(page.getByRole('button', { name: 'Replace photo' })).toBeVisible();
  const full = await drawn();
  await style('framed').click();
  await expect(boxes).toHaveCount(0);
  await style('four').click();
  await expect(boxes).toHaveCount(3);
  await expect.poll(drawn).toBe(full);
  await style('words').click();
  await expect(page.locator('.panel-sub')).toHaveText('Text page');
  await page.getByRole('button', { name: 'Undo', exact: true }).click();
  await expect(style('four')).toHaveAttribute('aria-pressed', 'true');
});

test('a title written on the cover photo is black on light and white on dark (#249)', async ({ page }) => {
  await openEditor(page);
  await page.getByTestId('open-photo').click();
  await page.getByRole('radio', { name: 'Solid', exact: true }).click();
  /** The darkest and lightest pixel of the title's band. */
  const band = () =>
    page.locator('.pg canvas').evaluate((c: HTMLCanvasElement) => {
      const d = c.getContext('2d')!.getImageData(0, c.height * 0.79, c.width, c.height * 0.14).data;
      let lo = 255, hi = 0;
      for (let i = 0; i < d.length; i += 4) (lo = Math.min(lo, d[i]!, d[i + 1]!, d[i + 2]!)), (hi = Math.max(hi, Math.min(d[i]!, d[i + 1]!, d[i + 2]!)));
      return { lo, hi };
    });
  const paint = async (color: string) => {
    const png = await page.evaluate((fill) => {
      const c = Object.assign(document.createElement('canvas'), { width: 600, height: 850 });
      const g = c.getContext('2d')!;
      g.fillStyle = fill;
      g.fillRect(0, 0, 600, 850);
      return c.toDataURL('image/png').split(',')[1]!;
    }, color);
    const chooser = page.waitForEvent('filechooser');
    await page.getByRole('button', { name: 'Replace photo' }).click();
    await (await chooser).setFiles({ name: 'plain.png', mimeType: 'image/png', buffer: Buffer.from(png, 'base64') });
  };
  await paint('#f0e6c8');
  await expect.poll(async () => (await band()).lo).toBeLessThan(60);
  await paint('#203040');
  await expect.poll(async () => (await band()).hi).toBeGreaterThan(240);
  // Picked by hand, it stays when the photo changes.
  await page.getByRole('radio', { name: 'Black', exact: true }).click();
  await expect.poll(async () => (await band()).hi).toBeLessThan(100);
  await paint('#102010');
  await expect(page.locator('.save-status')).toHaveText('Saved');
  await expect.poll(async () => (await band()).hi).toBeLessThan(100);
  await page.getByRole('radio', { name: 'Auto', exact: true }).click();
  await expect.poll(async () => (await band()).hi).toBeGreaterThan(240);
});
