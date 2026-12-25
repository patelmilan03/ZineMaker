// What's new (#262): told once to people who already used the app, always in the Menu.
import { expect, test, type Page } from '@playwright/test';

const news = (page: Page) => page.getByRole('dialog', { name: 'What’s new' });
const settled = (page: Page) => expect(page.locator('.screen-host:not(.enter)')).toBeVisible({ timeout: 60_000 });

/** As if this browser last opened the app before What's new existed. */
const forget = (page: Page): Promise<void> =>
  page.evaluate(
    () =>
      new Promise<void>((resolve, reject) => {
        const open = indexedDB.open('zinemaker');
        open.onerror = () => reject(open.error);
        open.onsuccess = () => {
          const tx = open.result.transaction('meta', 'readwrite');
          tx.objectStore('meta').delete('whatsNewSeen');
          tx.oncomplete = () => (open.result.close(), resolve());
        };
      }),
  );

test('shows once after an update, not on a first visit', async ({ page }) => {
  await page.addInitScript(() => localStorage.setItem('zm-no-tour', '1'));
  await page.goto('/library');
  await settled(page);
  await page.reload();
  await settled(page);
  await expect(news(page)).toHaveCount(0);

  await forget(page);
  await page.goto('/new'); // someone in the middle of something is left alone
  await settled(page);
  await expect(news(page)).toHaveCount(0);

  await page.goto('/');
  await expect(news(page)).toBeVisible({ timeout: 60_000 });
  await news(page).getByRole('button', { name: 'Got it' }).click();
  await expect(news(page)).toHaveCount(0);

  await page.goto('/library');
  await settled(page);
  await expect(news(page)).toHaveCount(0);
  await page.getByRole('button', { name: 'Menu', exact: true }).click();
  await page.getByRole('button', { name: 'What’s new' }).click();
  await expect(news(page)).toContainText('A new look');
  await page.keyboard.press('Escape');
  await expect(news(page)).toHaveCount(0);
});
