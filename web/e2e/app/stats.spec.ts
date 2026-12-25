// The "Allow usage statistics" switch (#272). Without a PostHog key there are no statistics and no switch.
import { expect, test } from '@playwright/test';

test('without a key there is no notice, no switch, no id and no request to PostHog', async ({ page }) => {
  const sent: string[] = [];
  page.on('request', (r) => r.url().includes('posthog.com') && sent.push(r.url()));
  await page.goto('/');
  await expect(page.locator('.screen-host:not(.enter)')).toBeVisible();
  await expect(page.locator('.stats-notice')).toHaveCount(0);
  await page.getByRole('button', { name: 'Privacy' }).click();
  await expect(page.locator('.sheet')).toContainText('never uploaded');
  await expect(page.getByRole('switch')).toHaveCount(0);
  expect(await page.evaluate(() => localStorage.getItem('zm-stats-id'))).toBeNull();
  expect(sent).toEqual([]);
});
