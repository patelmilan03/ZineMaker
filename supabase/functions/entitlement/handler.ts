// POST /functions/v1/entitlement
// Signed-in users get an account Pro pass. Optional body { devicePass } claims
// Pro from a friend key the device redeemed (decision 1a; at most 2 accounts per key).
// Responses: 200 { pass, pro } · 400 bad-request / bad-device-pass · 401 · 409 key-full · 429
import { ACCOUNT_PASS_SECONDS, bearer, json, LIMITS, readJson } from '../_shared/http.ts';
import { checkPass, signPass } from '../_shared/pass.ts';
import type { Deps } from '../_shared/deps.ts';

export async function handleEntitlement(req: Request, deps: Deps): Promise<Response> {
  if (req.method === 'OPTIONS') return json(204, null);
  if (req.method !== 'POST') return json(405, { error: 'method' });
  const token = bearer(req);
  const userId = token ? await deps.userFromToken(token) : null;
  if (!userId) return json(401, { error: 'sign-in' });
  if (!(await deps.takeToken(`entitlement:${userId}`, LIMITS.entitlement.max, LIMITS.entitlement.windowSeconds))) {
    return json(429, { error: 'rate-limited' });
  }
  const body = await readJson(req);
  if (!body) return json(400, { error: 'bad-request' });

  const now = deps.nowSeconds();
  if (body.devicePass !== undefined) {
    const check = await checkPass(body.devicePass, deps.friendKeys, now);
    if (!check.ok || check.claims.src !== 'key' || !check.claims.keyId) {
      return json(400, { error: 'bad-device-pass', problem: check.ok ? 'not-a-key-pass' : check.problem });
    }
    if ((await deps.claimFriendKey(userId, check.claims.keyId)) === 'key-full') return json(409, { error: 'key-full' });
  }

  const src = await deps.proSource(userId);
  const pass = await signPass(
    { sub: userId, pro: src !== null, kid: deps.signer.kid, src: src ?? 'none', iat: now, exp: now + ACCOUNT_PASS_SECONDS },
    deps.signer.key,
  );
  return json(200, { pass, pro: src !== null });
}
