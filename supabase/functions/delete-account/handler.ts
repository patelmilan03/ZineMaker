// POST /functions/v1/delete-account  body { confirm: "delete my account" }
// Deletes the signed-in user. Templates, Pro grants and key claims go with it
// (ON DELETE CASCADE). §6.7; the web deletion page Play requires calls this.
// Responses: 200 { deleted: true } · 400 · 401 · 429
import { bearer, json, LIMITS, readJson } from '../_shared/http.ts';
import type { Deps } from '../_shared/deps.ts';

export const CONFIRM_TEXT = 'delete my account';

export async function handleDeleteAccount(req: Request, deps: Deps): Promise<Response> {
  if (req.method === 'OPTIONS') return json(204, null);
  if (req.method !== 'POST') return json(405, { error: 'method' });
  const token = bearer(req);
  const userId = token ? await deps.userFromToken(token) : null;
  if (!userId) return json(401, { error: 'sign-in' });
  if (!(await deps.takeToken(`delete:${userId}`, LIMITS.deleteAccount.max, LIMITS.deleteAccount.windowSeconds))) {
    return json(429, { error: 'rate-limited' });
  }
  const body = await readJson(req);
  if (!body || body.confirm !== CONFIRM_TEXT) return json(400, { error: 'confirm', expected: CONFIRM_TEXT });
  await deps.deleteUser(userId);
  return json(200, { deleted: true });
}
