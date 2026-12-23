// Sheet pictures, the back cover's layout controls and the centre guides.
import fs from 'node:fs';
import path from 'node:path';
import { expect, test } from '@playwright/test';

test.beforeEach(({ context }) => context.addInitScript(() => localStorage.setItem('zm-no-tour', '1')));

test('back cover has no swap, boxes snap to the centre, JPEG is one printable sheet', async ({ page }, info) => {
  const shots = process.env.SCREENS_DIR;
  const shot = async (name: string) => {
    if (shots) await page.screenshot({ path: path.join(shots, `${info.project.name}-${name}.png`) });
  };
  await page.goto('/library');
  await expect(page.locator('#home-title')).toHaveText('Soft Geometry', { timeout: 30_000 });
  await page.getByRole('button', { name: 'New zine', exact: true }).click();
  await page.getByRole('button', { name: 'Create mini-zine' }).click();
  await expect(page.locator('.save-status')).toHaveText('Saved');

  // The back cover can hold a photo, but there is nothing to swap it with.
  const swap = page.getByRole('button', { name: /Swap/ });
  await page.getByRole('button', { name: 'Pages 2–3', exact: true }).click();
  await page.getByTestId('open-zine').click();
  await expect(swap).toHaveCount(2);
  await page.getByRole('button', { name: 'Cover sheet, back and front cover', exact: true }).click();
  await page.locator('.pg[data-page="8"]').click();
  await page.locator('.panel').getByRole('radio', { name: 'Photo', exact: true }).click();
  await expect(page.locator('.panel-sub')).toHaveText('Page 8 · photo page');
  await page.getByTestId('open-zine').click();
  await expect(swap).toHaveCount(0);

  // Drag a text box off centre, then near it: it snaps and shows the guide.
  await page.getByRole('button', { name: 'Pages 2–3', exact: true }).click();
  await page.getByTestId('add-item-text').click();
  const frame = page.locator('.pg[data-page="2"] .item-frame');
  await frame.scrollIntoViewIfNeeded();
  const pg = (await page.locator('.pg[data-page="2"]').boundingBox())!;
  const centre = async () => {
    const b = (await frame.boundingBox())!;
    return { x: b.x + b.width / 2 - pg.x - pg.width / 2, y: b.y + b.height / 2 - pg.y - pg.height / 2 };
  };
  const from = (await frame.boundingBox())!;
  const sx = from.x + from.width / 2;
  const sy = from.y + from.height / 2;
  await page.mouse.move(sx, sy);
  await page.mouse.down();
  await page.mouse.move(sx + 3, sy + pg.height * 0.2, { steps: 5 }); // near the vertical centre only
  await expect(page.locator('.snap-guide.v')).toHaveCount(1);
  await expect(page.locator('.snap-guide.h')).toHaveCount(0);
  expect(Math.abs((await centre()).x)).toBeLessThan(1);
  await shot('snap-vertical');
  await page.mouse.move(sx + 3, sy + 3, { steps: 5 });
  await expect(page.locator('.snap-guide')).toHaveCount(2);
  await shot('snap-both');
  await page.mouse.up();
  await expect(page.locator('.snap-guide')).toHaveCount(0);

  // A mini-zine's JPEG is the single imposed sheet, not a zip of pages.
  await page.getByRole('button', { name: 'Export', exact: true }).click();
  await page.getByRole('radio', { name: 'JPEG picture' }).click();
  await shot('export-jpeg');
  const download = page.waitForEvent('download');
  await page.getByRole('button', { name: 'Export JPEG' }).click();
  const file = await download;
  expect(file.suggestedFilename()).toMatch(/-(a4|letter)\.jpg$/);
  const saved = info.outputPath(file.suggestedFilename());
  await file.saveAs(saved);
  if (shots) fs.copyFileSync(saved, path.join(shots, `${info.project.name}-sheet.jpg`));
  const bytes = fs.readFileSync(saved);
  expect(bytes.subarray(0, 2).toString('hex')).toBe('ffd8');
});

test('tap to edit: the panel shows what was tapped on the page (#122)', async ({ page }) => {
  await page.goto('/library');
  await expect(page.locator('#home-title')).toHaveText('Soft Geometry', { timeout: 30_000 });
  await page.getByRole('button', { name: 'Edit', exact: true }).click();
  await expect(page.locator('.save-status')).toHaveText('Saved');
  const head = page.locator('.panel h2');
  await expect(head).toHaveText('Front cover');
  const tap = async (p: number, fx: number, fy: number) => {
    const box = (await page.locator(`.pg[data-page="${p}"]`).boundingBox())!;
    await page.mouse.click(box.x + box.width * fx, box.y + box.height * fy);
  };
  await tap(1, 0.5, 0.88); // the title
  await expect(head).toHaveText('Cover title');
  await page.getByRole('button', { name: 'Done' }).click();
  await tap(1, 0.5, 0.3); // the photo
  await expect(head).toHaveText('Photo');
  await page.locator('[data-tool="straighten"]').click();
  await expect(page.locator('#ctl-rot')).toBeVisible();
  await expect(page.locator('#ctl-zoom')).toHaveCount(0);
  await page.keyboard.press('Escape');
  await expect(head).toHaveText('Front cover');
  // A new box brings its own tools; deleting it returns to the page.
  await page.getByTestId('add-item-text').click();
  await expect(head).toHaveText('Text box');
  await page.locator('[data-tool="colour"]').click();
  await expect(page.getByRole('radiogroup', { name: 'Text colour' })).toBeVisible();
  await page.getByRole('button', { name: 'Delete this item' }).click();
  await expect(head).toHaveText('Front cover');
});
