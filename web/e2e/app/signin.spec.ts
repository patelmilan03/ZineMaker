// Pro sign-in with a stand-in for Supabase: the email-code flow, sign out, and
// that nobody who doesn't sign in ever contacts Supabase.
import { expect, test, type Page } from '@playwright/test';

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
    if (url.pathname === '/auth/v1/otp') return reply(200, {});
    if (url.pathname === '/auth/v1/verify') {
      return (req.postDataJSON() as { token: string }).token === '123456'
        ? reply(200, session)
        : reply(403, { code: 403, error_code: 'otp_expired', msg: 'Token has expired or is invalid' });
    }
    if (url.pathname === '/functions/v1/entitlement') return reply(500, { error: 'stand-in' });
    return reply(204, {});
  });
  return seen;
}

test('sign in with an emailed code, then sign out', async ({ page }) => {
  const seen = await standIn(page);
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(e.message));
  await page.goto('/');
  await page.getByRole('button', { name: 'Menu' }).click();
  expect(seen).toEqual([]); // free use never contacts Supabase
  await page.getByTestId('account-row').click();
  await page.getByLabel('Email', { exact: true }).fill('a@example.test');
  await page.getByRole('button', { name: 'Email me a code' }).click();
  await page.getByLabel('Code from the email').fill('000000');
  await page.getByRole('button', { name: 'Sign in', exact: true }).click();
  await expect(page.getByText('That code is wrong or has expired.')).toBeVisible();
  await page.getByLabel('Code from the email').fill('123456');
  await page.getByRole('button', { name: 'Sign in', exact: true }).click();
  await expect(page.getByText('We couldn’t check Pro just now', { exact: false })).toBeVisible();

  await page.reload();
  await page.getByRole('button', { name: 'Menu' }).click();
  await expect(page.getByTestId('account-row')).toContainText('a@example.test');
  await page.getByTestId('account-row').click();
  await page.getByRole('button', { name: 'Sign out' }).click();
  await page.getByRole('button', { name: 'Menu' }).click();
  await expect(page.getByTestId('account-row')).toContainText('Sign in to your Pro account');
  expect(errors).toEqual([]);
});
