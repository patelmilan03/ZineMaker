// Pro sign-in with a stand-in for Supabase: Google (the redirect there and
// back), sign out, and that nobody who doesn't sign in ever contacts Supabase.
import { expect, test, type Page } from '@playwright/test';

test.beforeEach(({ context }) => context.addInitScript(() => localStorage.setItem('zm-no-tour', '1')));

const SUPABASE = /aajchmdnyeemjgdmjdjf\.supabase\.co/;
const user = { id: '00000000-0000-4000-8000-000000000001', aud: 'authenticated', role: 'authenticated', email: 'a@example.test', app_metadata: {}, user_metadata: {}, created_at: '2026-01-01T00:00:00Z' };
const jwt = ['{"alg":"HS256","typ":"JWT"}', `{"sub":"${user.id}","exp":4102444800}`, 'sig'].map((s) => Buffer.from(s).toString('base64url')).join('.');
const session = { access_token: jwt, token_type: 'bearer', expires_in: 3600, expires_at: 4102444800, refresh_token: 'r', user };
const cors = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': 'GET,POST,OPTIONS' };

async function standIn(page: Page): Promise<string[]> {
  const seen: string[] = [];
  await page.route(SUPABASE, async (route) => {
    const req = route.request();
    const url = new URL(req.url());
    if (req.method() === 'OPTIONS') return route.fulfill({ status: 204, headers: cors });
    seen.push(url.pathname);
    const reply = (status: number, body: unknown) => route.fulfill({ status, headers: cors, contentType: 'application/json', body: JSON.stringify(body) });
    if (url.pathname === '/auth/v1/authorize') {
      // Google says yes and sends the browser back with a code.
      return route.fulfill({ status: 302, headers: { location: `${url.searchParams.get('redirect_to')}&code=stand-in` } });
    }
    if (url.pathname === '/auth/v1/token') return reply(200, session);
    if (url.pathname === '/functions/v1/entitlement') return reply(500, { error: 'stand-in' });
    return reply(204, {});
  });
  return seen;
}

// Sign-in is hidden from the menu while ZineMaker is fully free (2026-12-16);
// the code stays, so this is skipped until the row comes back.
test.skip('sign in with Google, then sign out', async ({ page }) => {
  const seen = await standIn(page);
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(e.message));
  await page.goto('/library');
  await page.getByRole('button', { name: 'Menu' }).click();
  expect(seen).toEqual([]); // free use never contacts Supabase
  await page.getByTestId('account-row').click();
  await expect(page.getByRole('button', { name: 'Email me a code' })).toHaveCount(0);
  await page.getByRole('button', { name: 'Continue with Google' }).click();
  await expect(page.getByText('We couldn’t check Pro just now', { exact: false })).toBeVisible();
  expect(seen).toContain('/auth/v1/token');
  expect(new URL(page.url()).search).toBe(''); // the code is gone from the address

  await page.reload();
  await page.getByRole('button', { name: 'Menu' }).click();
  await expect(page.getByTestId('account-row')).toContainText('a@example.test');
  await page.getByTestId('account-row').click();
  await page.getByRole('button', { name: 'Sign out' }).click();
  await page.getByRole('button', { name: 'Menu' }).click();
  await expect(page.getByTestId('account-row')).toContainText('Sign in to your Pro account');
  expect(errors).toEqual([]);
});
