// Flip through: pages follow the pointer and stay put when held (D24).
import { expect, test, type Page } from '@playwright/test';

test.beforeEach(({ context }) => context.addInitScript(() => localStorage.setItem('zm-no-tour', '1')));

async function openBook(page: Page): Promise<{ x: number; y: number; w: number }> {
  await page.goto('/library');
  await expect(page.locator('#home-title')).toHaveText('Soft Geometry', { timeout: 30_000 });
  await page.getByRole('button', { name: 'Flip through' }).click();
  await expect(page.locator('.flip-canvas')).toHaveAttribute('data-turned', '0.00');
  await expect(page.locator('.screen-host')).toHaveCount(1); // the slide between screens has finished
  const r = (await page.locator('.book-stage').boundingBox())!;
  return { x: r.x + r.width / 2, y: r.y + r.height / 2, w: r.width };
}
const turned = async (page: Page) => Number(await page.locator('.flip-canvas').getAttribute('data-turned'));
const label = (page: Page) => page.locator('.preview .bar-sub');

test('a dragged page follows, stays put when held, and turns or falls back when let go', async ({ page }) => {
  const at = await openBook(page);
  const reach = Math.min(at.w * 0.2, 150);
  await page.mouse.move(at.x + reach, at.y);
  await page.mouse.down();
  await page.mouse.move(at.x - reach, at.y, { steps: 8 });
  await expect.poll(() => turned(page)).toBeGreaterThan(0.3);
  const held = await turned(page);
  expect(held).toBeLessThan(1);
  await page.waitForTimeout(400);
  expect(await turned(page)).toBe(held); // it waits for the hand
  await page.mouse.up();
  await expect.poll(() => turned(page)).toBe(1);
  await expect(label(page)).toHaveText('Pages 2–3 of 8');

  await page.mouse.move(at.x, at.y);
  await page.mouse.down();
  await page.mouse.move(at.x - 30, at.y, { steps: 4 });
  await page.waitForTimeout(200);
  await page.mouse.up(); // too short: the page falls back
  await expect.poll(() => turned(page)).toBe(1);
  await expect(label(page)).toHaveText('Pages 2–3 of 8');
});

test('taps and keys still turn one page, and quick ones all count', async ({ page }) => {
  const at = await openBook(page);
  for (let i = 0; i < 3; i++) await page.mouse.click(at.x + 60, at.y);
  await expect(label(page)).toHaveText('Pages 6–7 of 8');
  await expect.poll(() => turned(page)).toBe(3);
  await page.keyboard.press('ArrowLeft');
  await expect.poll(() => turned(page)).toBe(2);
  await page.keyboard.press('End');
  await expect(label(page)).toHaveText('Back cover');
});

test('with animations off a swipe changes the page at once', async ({ page }) => {
  await page.emulateMedia({ reducedMotion: 'reduce' });
  const at = await openBook(page);
  await page.mouse.move(at.x, at.y);
  await page.mouse.down();
  await page.mouse.move(at.x - 80, at.y, { steps: 4 });
  expect(await turned(page)).toBe(0);
  await page.mouse.up();
  await expect.poll(() => turned(page)).toBe(1);
});

test('without WebGL the book still turns', async ({ page }) => {
  await page.addInitScript(() => {
    const get = HTMLCanvasElement.prototype.getContext;
    HTMLCanvasElement.prototype.getContext = function (this: HTMLCanvasElement, type: string, ...rest: unknown[]) {
      return type === 'webgl2' ? null : (get as (...a: unknown[]) => unknown).call(this, type, ...rest);
    } as typeof get;
  });
  await page.goto('/library');
  await expect(page.locator('#home-title')).toHaveText('Soft Geometry', { timeout: 30_000 });
  await page.getByRole('button', { name: 'Flip through' }).click();
  await page.getByRole('button', { name: 'Next page' }).click();
  await expect(label(page)).toHaveText('Pages 2–3 of 8');
  await expect(page.locator('.book .leaf')).toHaveCount(4);
});
