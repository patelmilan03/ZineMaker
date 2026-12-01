// Deno tests for the Edge Function handlers, with fake deps (no network, no database).
// Run: deno test supabase/functions/tests  (CI job `functions`; locally later, see supabase/README.md)
import { assert, assertEquals } from 'jsr:@std/assert@1.0.13';
import type { Deps } from '../_shared/deps.ts';
import { checkPass, signPass, type PassClaims } from '../_shared/pass.ts';
import { handleEntitlement } from '../entitlement/handler.ts';
import { CONFIRM_TEXT, handleDeleteAccount } from '../delete-account/handler.ts';

const NOW = 1_800_000_000;

async function keyPair() {
  return (await crypto.subtle.generateKey({ name: 'Ed25519' }, false, ['sign', 'verify'])) as CryptoKeyPair;
}

/** Fake world: a token→user map, in-memory rate buckets, key claims and grants. */
async function world() {
  const friend = await keyPair();
  const account = await keyPair();
  const claims = new Map<string, Set<string>>(); // keyId → users
  const grants = new Map<string, string>(); // user → src
  const buckets = new Map<string, number>();
  const deleted: string[] = [];
  const deps: Deps = {
    userFromToken: (t) => Promise.resolve({ 'tok-a': 'user-a', 'tok-b': 'user-b', 'tok-c': 'user-c' }[t] ?? null),
    takeToken(bucket, max) {
      const n = (buckets.get(bucket) ?? 0) + 1;
      buckets.set(bucket, n);
      return Promise.resolve(n <= max);
    },
    claimFriendKey(uid, kid) {
      const set = claims.get(kid) ?? new Set();
      if (!set.has(uid) && set.size >= 2) return Promise.resolve('key-full' as const);
      set.add(uid);
      claims.set(kid, set);
      grants.set(uid, 'key');
      return Promise.resolve('ok' as const);
    },
    proSource: (uid) => Promise.resolve(grants.get(uid) ?? null),
    deleteUser(uid) {
      deleted.push(uid);
      return Promise.resolve();
    },
    friendKeys: { k1: friend.publicKey },
    signer: { kid: 'a1', key: account.privateKey },
    nowSeconds: () => NOW,
  };
  const devicePass = (over: Partial<PassClaims> = {}, key = friend.privateKey) =>
    signPass({ sub: 'd_device', pro: true, kid: 'k1', src: 'key', iat: NOW - 10, exp: null, keyId: '0123456789', ...over }, key);
  return { deps, deleted, devicePass, accountKeys: { a1: account.publicKey } };
}

const post = (token: string | null, body?: unknown) =>
  new Request('http://x/fn', {
    method: 'POST',
    headers: token ? { authorization: `Bearer ${token}` } : {},
    body: body === undefined ? undefined : JSON.stringify(body),
  });

Deno.test('entitlement: needs a session', async () => {
  const w = await world();
  assertEquals((await handleEntitlement(post(null), w.deps)).status, 401);
  assertEquals((await handleEntitlement(post('nope'), w.deps)).status, 401);
});

Deno.test('entitlement: free account gets a signed pass with pro false', async () => {
  const w = await world();
  const res = await handleEntitlement(post('tok-a'), w.deps);
  assertEquals(res.status, 200);
  const { pass, pro } = await res.json();
  assertEquals(pro, false);
  const check = await checkPass(pass, w.accountKeys, NOW);
  assert(!check.ok && check.problem === 'not-pro');
});

Deno.test('entitlement: claiming a friend-key device pass gives Pro, 14-day pass', async () => {
  const w = await world();
  const res = await handleEntitlement(post('tok-a', { devicePass: await w.devicePass() }), w.deps);
  assertEquals(res.status, 200);
  const { pass, pro } = await res.json();
  assertEquals(pro, true);
  const check = await checkPass(pass, w.accountKeys, NOW);
  assert(check.ok);
  assertEquals([check.claims.sub, check.claims.src, check.claims.kid, check.claims.exp], ['user-a', 'key', 'a1', NOW + 14 * 86400]);
});

Deno.test('entitlement: a key serves at most 2 accounts', async () => {
  const w = await world();
  const dp = await w.devicePass();
  assertEquals((await handleEntitlement(post('tok-a', { devicePass: dp }), w.deps)).status, 200);
  assertEquals((await handleEntitlement(post('tok-b', { devicePass: dp }), w.deps)).status, 200);
  assertEquals((await handleEntitlement(post('tok-c', { devicePass: dp }), w.deps)).status, 409);
  assertEquals((await handleEntitlement(post('tok-a', { devicePass: dp }), w.deps)).status, 200, 'same account again is fine');
});

Deno.test('entitlement: rejects forged, expired, foreign and non-key passes', async () => {
  const w = await world();
  const stranger = await keyPair();
  const cases: [string, unknown][] = [
    ['garbage', 'zmp1.abc.def'],
    ['not a string', 42],
    ['signed by another key', await w.devicePass({}, stranger.privateKey)],
    ['unknown kid', await w.devicePass({ kid: 'k9' })],
    ['expired', await w.devicePass({ exp: NOW - 1 })],
    ['not pro', await w.devicePass({ pro: false })],
    ['not from a key', await w.devicePass({ src: 'grant' })],
    ['no keyId', await w.devicePass({ keyId: undefined })],
  ];
  for (const [label, devicePass] of cases) {
    const res = await handleEntitlement(post('tok-a', { devicePass }), w.deps);
    assertEquals(res.status, 400, label);
  }
  // A tampered payload with the original signature fails too.
  const [p, , s] = (await w.devicePass()).split('.');
  const tampered = `${p}.${btoa(JSON.stringify({ sub: 'x', pro: true, kid: 'k1', src: 'key', iat: 1, exp: null, keyId: '9999999999' })).replace(/=+$/, '')}.${s}`;
  assertEquals((await handleEntitlement(post('tok-a', { devicePass: tampered }), w.deps)).status, 400);
});

Deno.test('entitlement: rate limited at 30 an hour per user', async () => {
  const w = await world();
  for (let i = 0; i < 30; i++) assertEquals((await handleEntitlement(post('tok-a'), w.deps)).status, 200);
  assertEquals((await handleEntitlement(post('tok-a'), w.deps)).status, 429);
  assertEquals((await handleEntitlement(post('tok-b'), w.deps)).status, 200, 'other users unaffected');
});

Deno.test('entitlement: bad bodies and methods', async () => {
  const w = await world();
  const notJson = new Request('http://x', { method: 'POST', headers: { authorization: 'Bearer tok-a' }, body: '{' });
  assertEquals((await handleEntitlement(notJson, w.deps)).status, 400);
  const big = new Request('http://x', { method: 'POST', headers: { authorization: 'Bearer tok-a' }, body: JSON.stringify({ x: 'y'.repeat(9000) }) });
  assertEquals((await handleEntitlement(big, w.deps)).status, 400);
  assertEquals((await handleEntitlement(new Request('http://x', { method: 'GET' }), w.deps)).status, 405);
  assertEquals((await handleEntitlement(new Request('http://x', { method: 'OPTIONS' }), w.deps)).status, 204);
});

Deno.test('delete-account: needs a session and the confirm text', async () => {
  const w = await world();
  assertEquals((await handleDeleteAccount(post(null, { confirm: CONFIRM_TEXT }), w.deps)).status, 401);
  assertEquals((await handleDeleteAccount(post('tok-a', {}), w.deps)).status, 400);
  assertEquals(w.deleted, []);
  assertEquals((await handleDeleteAccount(post('tok-a', { confirm: CONFIRM_TEXT }), w.deps)).status, 200);
  assertEquals(w.deleted, ['user-a']);
});

Deno.test('delete-account: rate limited at 3 a day', async () => {
  const w = await world();
  for (let i = 0; i < 3; i++) await handleDeleteAccount(post('tok-b', {}), w.deps);
  assertEquals((await handleDeleteAccount(post('tok-b', { confirm: CONFIRM_TEXT }), w.deps)).status, 429);
});
