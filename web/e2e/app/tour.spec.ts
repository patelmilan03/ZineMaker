// The first-run tour and the free zine limit (D19).
import { expect, test, type Page } from '@playwright/test';

const count = (page: Page, n: number) => expect(page.locator('.tour-count')).toHaveText(`${n}/17`);
const next = (page: Page) => page.getByTestId('tour-next').click();
/** The screen we left has finished fading out. */
const settled = (page: Page) => expect(page.locator('.screen-host')).toHaveCount(1);

test('a first visit runs all 17 steps without using an export or the zine slot', async ({ page }, info) => {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(String(e)));
  await page.goto('/library');
  await expect(page.getByTestId('tour-card')).toBeVisible({ timeout: 60_000 });
  await count(page, 1);
  await expect(page.locator('.zine3d')).toHaveCount(2);
  await expect(page.locator('#home-title')).toHaveText('Soft Geometry');
  await next(page);
  await count(page, 2);
  // Both arrows work here, and the step stays put.
  await page.getByRole('button', { name: 'Next page' }).click();
  await page.getByRole('button', { name: 'Next page' }).click();
  await page.getByRole('button', { name: 'Previous page' }).click();
  await count(page, 2);
  await expect(page.getByTestId('tour-card')).not.toContainText('3D');
  await next(page);
  await count(page, 3);
  await page.getByRole('button', { name: 'New zine', exact: true }).click(); // the spotlit button itself
  await count(page, 4);
  await next(page);
  await count(page, 5);
  await page.locator('[data-tour="create"]').click();
  await count(page, 6);
  await next(page);
  await count(page, 7);
  // The settings panel scrolls during the tour and can always be scrolled back.
  const panel = page.locator('.panel');
  const scrolls = await panel.evaluate((el) => el.scrollHeight > el.clientHeight + 1);
  if (info.project.name === 'app-phone') expect(scrolls).toBe(true);
  if (scrolls) {
    const box = (await panel.boundingBox())!;
    await page.mouse.move(box.x + box.width / 2, box.y + box.height - 20);
    await page.mouse.wheel(0, 200);
    await expect.poll(() => panel.evaluate((el) => el.scrollTop)).toBeGreaterThan(0);
    await page.mouse.wheel(0, -400);
    await expect.poll(() => panel.evaluate((el) => el.scrollTop)).toBe(0);
  }
  await next(page);
  await count(page, 8);
  await next(page);
  await count(page, 9);
  // Page type, margins, added boxes: each has its control on screen.
  for (const [n, target] of [[10, 'page-kind'], [11, 'full-bleed'], [12, 'add-box']] as const) {
    await next(page);
    await count(page, n);
    await expect(page.locator(`[data-tour="${target}"]`)).toBeVisible();
  }
  await next(page);
  await count(page, 13);
  await page.locator('[data-tour="editor-preview"]').click();
  await count(page, 14);
  await page.locator('[data-tour="fold"]').click();
  await expect(page.locator('.fold3d')).toBeVisible({ timeout: 30_000 });
  await expect(page.getByTestId('tour-card')).toBeHidden();
  await page.keyboard.press('Escape');
  await count(page, 15);
  await next(page);
  await count(page, 16);
  await next(page);
  await count(page, 17);
  const download = page.waitForEvent('download');
  await page.locator('[data-tour="export-pdf"]').click();
  await download;
  await expect(page.getByText('That’s a zine')).toBeVisible({ timeout: 60_000 });
  await page.getByRole('button', { name: 'Start making' }).click();
  await expect(page.locator('.zine3d')).toHaveCount(3);

  // It does not come back, and the tour used neither the export nor the slot.
  await page.reload();
  await expect(page.locator('#home-title')).toBeVisible();
  await expect(page.getByTestId('tour-card')).toHaveCount(0);
  await page.getByRole('button', { name: 'Edit', exact: true }).click();
  await page.locator('.screen.editor').getByRole('button', { name: 'Export', exact: true }).click();
  await expect(page.locator('.quota-box')).toHaveCount(0);
  await page.goto('/library');
  await expect(page.locator('#home-title')).toBeVisible();
  await page.getByRole('button', { name: 'New zine', exact: true }).click();
  await expect(page).toHaveURL(/\/new$/);
  expect(errors).toEqual([]);
});

test('skip, replay from the menu, and make as many zines as you like', async ({ page }) => {
  await page.goto('/library');
  await page.getByRole('button', { name: 'Skip' }).click({ timeout: 60_000 });
  await settled(page);
  await expect(page.locator('.zine3d')).toHaveCount(3);
  await page.getByRole('button', { name: 'Menu' }).click();
  await page.getByRole('button', { name: /Replay the tour/ }).click();
  await count(page, 1);
  await page.getByRole('button', { name: 'Skip' }).click();
  await settled(page);

  // No limit: duplicate, delete, then make a new one.
  await page.getByRole('button', { name: 'More', exact: true }).click();
  await page.getByRole('button', { name: /Duplicate/ }).click();
  await expect(page.locator('.zine3d')).toHaveCount(4);
  await page.getByRole('button', { name: 'More', exact: true }).click();
  await page.getByRole('button', { name: /^Delete/ }).click();
  await expect(page.getByText('Deleting doesn’t free your slot')).toHaveCount(0);
  await page.locator('.sheet').getByRole('button', { name: 'Delete', exact: true }).click();
  await expect(page.locator('.zine3d')).toHaveCount(3);
  await settled(page);
  await page.getByRole('button', { name: 'New zine', exact: true }).click();
  await expect(page).toHaveURL(/\/new$/);
});
