// One photo across two facing pages: every tool changes both halves together (#254).
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { expect, test, type Page } from '@playwright/test';

const PHOTO = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../../shared/test-images/landscape.png');

test.beforeEach(({ context }) => context.addInitScript(() => localStorage.setItem('zm-no-tour', '1')));

const half = (page: Page, p: number) => page.locator(`.pg[data-page="${p}"]`);

/** A new mini-zine with one photo across pages 2 and 3, page 2 selected. */
async function openSpan(page: Page): Promise<void> {
  await page.goto('/library');
  await expect(page.locator('#home-title')).toHaveText('Soft Geometry', { timeout: 30_000 });
  await page.getByRole('button', { name: 'New zine', exact: true }).click();
  await page.getByRole('button', { name: 'Create mini-zine' }).click();
  await page.getByRole('button', { name: 'Pages 2–3', exact: true }).click();
  await page.getByTestId('style-across').click();
  const chooser = page.waitForEvent('filechooser');
  await half(page, 2).click();
  await (await chooser).setFiles(PHOTO);
  await expect(page.getByRole('radio', { name: 'Fit', exact: true })).toBeEnabled();
  await expect.poll(() => foldGap(page)).toBeGreaterThan(20); // the photo's red and green halves meet at the fold
}

/** How much the colours on the two sides of the fold differ, 0 to 255. Near 0 when the halves meet. */
function foldGap(page: Page): Promise<number> {
  return page.evaluate(() => {
    const column = (p: number, last: boolean) => {
      const c = document.querySelector<HTMLCanvasElement>(`.pg[data-page="${p}"] canvas`)!;
      return { h: c.height, px: c.getContext('2d')!.getImageData(last ? c.width - 2 : 1, 0, 1, c.height).data };
    };
    const a = column(2, true);
    const b = column(3, false);
    let sum = 0;
    for (let i = 0; i < Math.min(a.px.length, b.px.length); i++) if (i % 4 !== 3) sum += Math.abs(a.px[i]! - b.px[i]!);
    return sum / (Math.min(a.h, b.h) * 3);
  });
}

const meets = (page: Page) => expect.poll(() => foldGap(page)).toBeLessThan(4);

async function setZoom(page: Page, value: number, release = true): Promise<void> {
  await page.locator('#ctl-zoom').evaluate(
    (el, [v, done]) => {
      const input = (el.matches('input') ? el : el.querySelector('input')) as HTMLInputElement;
      input.value = String(v);
      input.dispatchEvent(new Event('input', { bubbles: true }));
      if (done) input.dispatchEvent(new Event('change', { bubbles: true }));
    },
    [value, release] as const,
  );
}

/** Drags with one pointer and stops before letting go. */
async function drag(page: Page, p: number, dx: number, dy: number): Promise<void> {
  const box = (await half(page, p).boundingBox())!;
  const x = box.x + box.width / 2;
  const y = box.y + box.height / 2;
  await page.mouse.move(x, y);
  await page.mouse.down();
  await page.mouse.move(x + dx, y + dy, { steps: 6 });
}

test('zoom, drag and Fill or Fit move both halves, whichever half is touched', async ({ page }) => {
  await openSpan(page);
  await setZoom(page, 2);
  // Page 2 is selected; the drag is on page 3. The halves meet before the drag ends, too.
  await drag(page, 3, 45, 20);
  await expect(half(page, 3)).toHaveClass(/selected/);
  await meets(page);
  await page.mouse.up();
  await meets(page);
  // The tools now work on the half that was dragged.
  await setZoom(page, 1.6, false);
  await expect(page.locator('.slider-val, output').filter({ hasText: '1.60×' }).first()).toBeVisible();
  await meets(page);
  await setZoom(page, 1.6);
  const filled = await half(page, 2).locator('canvas').evaluate((c: HTMLCanvasElement) => c.toDataURL());
  await page.getByRole('radio', { name: 'Fit', exact: true }).click();
  await expect(page.getByRole('radio', { name: 'Fit', exact: true })).toBeChecked();
  await expect.poll(() => half(page, 2).locator('canvas').evaluate((c: HTMLCanvasElement) => c.toDataURL())).not.toBe(filled);
  await drag(page, 2, 45, 0);
  await page.mouse.up();
  await meets(page);
  await page.getByRole('radio', { name: 'Fill', exact: true }).click();
  await expect(page.getByRole('radio', { name: 'Fill', exact: true })).toBeChecked();
});

test('Full page and margins apply to both halves', async ({ page }) => {
  await openSpan(page);
  await setZoom(page, 2);
  await drag(page, 2, 45, 0);
  await page.mouse.up();
  await meets(page);
  await page.getByRole('radio', { name: 'Full page', exact: true }).click();
  await meets(page);
  await page.getByRole('button', { name: 'Help: Photo reaches' }).click();
  await expect(page.getByRole('tooltip')).toContainText('across both pages');
  await page.keyboard.press('Escape');
  await expect(page.getByRole('tooltip')).toHaveCount(0);
  await half(page, 3).click();
  await expect(page.getByRole('radio', { name: 'Full page', exact: true })).toBeChecked();
  await page.getByRole('radio', { name: 'With margins', exact: true }).click();
  await meets(page);
  await half(page, 2).click();
  await expect(page.getByRole('radio', { name: 'With margins', exact: true })).toBeChecked();
});

test('a pinch with one finger on each half zooms the photo', async ({ page }) => {
  await openSpan(page);
  const zoom = () => page.locator('#ctl-zoom').evaluate((el) => Number(((el.matches('input') ? el : el.querySelector('input')) as HTMLInputElement).value));
  expect(await zoom()).toBe(1);
  await page.evaluate(() => {
    const at = (p: number) => {
      const el = document.querySelector<HTMLElement>(`.pg[data-page="${p}"]`)!;
      const r = el.getBoundingClientRect();
      return { el, x: r.left + r.width / 2, y: r.top + r.height / 2 };
    };
    const [a, b] = [at(2), at(3)];
    const send = (f: typeof a, id: number, type: string, dx = 0) =>
      f.el.dispatchEvent(new PointerEvent(type, { pointerId: id, pointerType: 'touch', isPrimary: id === 11, bubbles: true, cancelable: true, clientX: f.x + dx, clientY: f.y }));
    send(a, 11, 'pointerdown');
    send(b, 12, 'pointerdown');
    for (let i = 1; i <= 5; i++) {
      send(a, 11, 'pointermove', -8 * i);
      send(b, 12, 'pointermove', 8 * i);
    }
    send(a, 11, 'pointerup', -40);
    send(b, 12, 'pointerup', 40);
  });
  await expect.poll(zoom).toBeGreaterThan(1.15);
  await expect(page.locator('.save-status')).toHaveText('Saved');
});
