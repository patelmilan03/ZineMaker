// Editor: swipe to turn spreads (touch) and the landscape phone layout.
// Run by the 'app-phone' and 'app-desktop' projects.
import { expect, test, type Page } from '@playwright/test';

test.beforeEach(({ context }) => context.addInitScript(() => localStorage.setItem('zm-no-tour', '1')));

async function openEditor(page: Page): Promise<void> {
  await page.goto('/library');
  await expect(page.locator('#home-title')).toHaveText('Soft Geometry', { timeout: 30_000 });
  await page.getByRole('button', { name: 'Edit', exact: true }).click();
  await expect(page.locator('.save-status')).toHaveText('Saved');
}

/** A one-finger touch swipe across the stage, from the right side to the left (dx < 0) or back. */
async function swipe(page: Page, dx: number): Promise<void> {
  await page.locator('.stage').evaluate((stage, dx) => {
    const r = stage.getBoundingClientRect();
    const y = r.top + 12; // above the pages, so no page view takes the gesture
    const x0 = r.left + r.width / 2 - dx / 2;
    const ev = (type: string, x: number) =>
      new PointerEvent(type, { pointerId: 7, pointerType: 'touch', isPrimary: true, clientX: x, clientY: y, bubbles: true });
    stage.dispatchEvent(ev('pointerdown', x0));
    stage.dispatchEvent(ev('pointerup', x0 + dx));
  }, dx);
}

const current = (page: Page) => page.locator('.thumb[aria-current=true]');

test('swiping the stage turns to the next and previous spread', async ({ page }) => {
  await openEditor(page);
  await expect(current(page)).toHaveAttribute('aria-label', 'Front cover');
  await swipe(page, -200);
  await expect(current(page)).toHaveAttribute('aria-label', /Pages 2/);
  await expect(page.locator('.spread.flipping')).toHaveCount(0, { timeout: 2000 }); // the fold finishes and is removed
  await swipe(page, 200);
  await expect(current(page)).toHaveAttribute('aria-label', 'Front cover');
  await swipe(page, 200); // nothing before the cover
  await expect(current(page)).toHaveAttribute('aria-label', 'Front cover');
});

test('a phone held sideways puts the stage left of the panel', async ({ page }) => {
  await page.setViewportSize({ width: 915, height: 412 });
  await openEditor(page);
  await expect(page.locator('.screen-host')).toHaveCount(1); // the slide between screens has finished
  // Measured in one go: the screen may still be sliding in, which moves both by the same amount.
  const [stage, panel] = await page.evaluate(() =>
    ['.stage', '.panel'].map((s) => {
      const { x, y, width, height } = document.querySelector(s)!.getBoundingClientRect();
      return { x, y, width, height };
    }),
  );
  expect(stage!.x + stage!.width).toBeLessThanOrEqual(panel!.x + 1);
  expect(panel!.y).toBeLessThan(stage!.y + stage!.height / 2);
});

test('the covers turn like a page, both ways', async ({ page }) => {
  await openEditor(page);
  const leaf = page.locator('.spread.flipping .lf-leaf');
  const settled = () => expect(page.locator('.spread.flipping')).toHaveCount(0, { timeout: 2000 });
  await swipe(page, -200); // the front cover opens
  await expect(leaf).toHaveCount(1);
  await settled();
  await swipe(page, 200); // and closes
  await expect(leaf).toHaveCount(1);
  await settled();
  await expect(current(page)).toHaveAttribute('aria-label', 'Front cover');
  for (let i = 0; i < 3; i++) await swipe(page, -200); // quick swipes: one leaf at a time
  await expect(leaf).toHaveCount(1);
  await settled();
  await swipe(page, -200); // the back cover closes the book
  await expect(leaf).toHaveCount(1);
  await settled();
  await expect(current(page)).toHaveAttribute('aria-label', 'Back cover');
  await expect(page.locator('.pg')).toHaveCSS('opacity', '1');
});
