// The redeem logic against a real SQL engine (node:sqlite, same SQL dialect as D1).
import fs from 'node:fs';
import { DatabaseSync } from 'node:sqlite';
import { beforeEach, describe, expect, it } from 'vitest';
import { checkPass } from '../../src/app/pro.ts';
import { base64UrlEncode } from '../../src/core/pro.ts';
import { ATTEMPTS_PER_HOUR, generateKey, hashKey, normalizeKey, redeem, type Db, type Env, type Stmt } from '../../functions/_lib/keys.ts';

function d1(sqlite: DatabaseSync): Db {
  const mk = (sql: string, args: unknown[] = []): Stmt => ({
    bind: (...v) => mk(sql, v),
    first: async <T>() => (sqlite.prepare(sql).get(...(args as never[])) as T | undefined) ?? null,
    run: async () => sqlite.prepare(sql).run(...(args as never[])),
  });
  return { prepare: (sql) => mk(sql), batch: async (st) => Promise.all(st.map((s) => s.run())) };
}

const dev = (n: number) => `d_${String(n).padStart(8, '0')}-0000-0000-0000-000000000000`;
let sqlite: DatabaseSync;
let env: Env;
let pub: string;

async function addKey(label = 'x', max = 2): Promise<string> {
  const key = generateKey();
  const { hash, keyId } = await hashKey(normalizeKey(key)!);
  sqlite.prepare('INSERT INTO keys (key_hash, key_id, label, max_devices, created_at) VALUES (?,?,?,?,0)').run(hash, keyId, label, max);
  return key;
}

beforeEach(async () => {
  sqlite = new DatabaseSync(':memory:');
  sqlite.exec(fs.readFileSync(new URL('../../migrations/0001_keys.sql', import.meta.url), 'utf8'));
  const kp = (await crypto.subtle.generateKey({ name: 'Ed25519' }, true, ['sign', 'verify'])) as CryptoKeyPair;
  pub = base64UrlEncode(new Uint8Array(await crypto.subtle.exportKey('raw', kp.publicKey)));
  env = { DB: d1(sqlite), PRO_KID: 'k1', PRO_SIGNING_KEY: base64UrlEncode(new Uint8Array(await crypto.subtle.exportKey('pkcs8', kp.privateKey))) };
});

describe('key format', () => {
  it('generates normalisable, distinct keys', () => {
    const a = generateKey();
    expect(a).toMatch(/^ZM-[2-9A-HJ-NP-Z]{4}(-[2-9A-HJ-NP-Z]{4}){3}$/);
    expect(normalizeKey(a)).toHaveLength(16);
    expect(generateKey()).not.toBe(a);
  });
  it('is forgiving about case, spaces and dashes; strict about the rest', () => {
    const k = 'ZM-ABCD-EFGH-JKLM-NPQR';
    expect(normalizeKey(k.toLowerCase())).toBe('ABCDEFGHJKLMNPQR');
    expect(normalizeKey('abcd efgh jklm npqr')).toBe('ABCDEFGHJKLMNPQR');
    expect(normalizeKey('ZM-ABCD-EFGH-JKLM')).toBeNull();
    expect(normalizeKey('ZM-ABCD-EFGH-JKLM-NPQ0')).toBeNull();
  });
});

describe('redeem', () => {
  it('a good key returns a pass the app accepts for that device only', async () => {
    const key = await addKey();
    const r = await redeem(env, { key, deviceId: dev(1) }, 'ip1');
    expect(r.ok).toBe(true);
    if (!r.ok) return;
    expect(r.devicesUsed).toBe(1);
    expect((await checkPass(r.pass, dev(1), 10, { k1: pub })).pro).toBe(true);
    expect((await checkPass(r.pass, dev(2), 10, { k1: pub })).problem).toBe('other-device');
  });

  it('unlocks two devices, refuses a third, and re-redeeming on a seated device is fine', async () => {
    const key = await addKey();
    expect((await redeem(env, { key, deviceId: dev(1) }, 'ip')).ok).toBe(true);
    expect((await redeem(env, { key, deviceId: dev(2) }, 'ip')).ok).toBe(true);
    expect(await redeem(env, { key, deviceId: dev(3) }, 'ip')).toMatchObject({ ok: false, status: 409, error: 'key-full' });
    const again = await redeem(env, { key, deviceId: dev(1) }, 'ip');
    expect(again).toMatchObject({ ok: true, devicesUsed: 2 });
  });

  it('refuses unknown, malformed and revoked keys, and bad device ids', async () => {
    const key = await addKey();
    expect(await redeem(env, { key: 'ZM-AAAA-AAAA-AAAA-AAAA', deviceId: dev(1) }, 'ip')).toMatchObject({ status: 404, error: 'invalid-key' });
    expect(await redeem(env, { key: 'nonsense', deviceId: dev(1) }, 'ip')).toMatchObject({ status: 404 });
    expect(await redeem(env, { key, deviceId: 'nope' }, 'ip')).toMatchObject({ status: 400, error: 'bad-request' });
    expect(await redeem(env, null, 'ip')).toMatchObject({ status: 400 });
    sqlite.exec('UPDATE keys SET revoked_at = 1');
    expect(await redeem(env, { key, deviceId: dev(1) }, 'ip')).toMatchObject({ status: 403, error: 'key-revoked' });
  });

  it('stores only the hash, never the key', async () => {
    const key = await addKey();
    await redeem(env, { key, deviceId: dev(1) }, 'ip');
    const dump = JSON.stringify([sqlite.prepare('SELECT * FROM keys').all(), sqlite.prepare('SELECT * FROM redemptions').all()]);
    expect(dump).not.toContain(normalizeKey(key)!);
  });

  it('rate-limits guessing per caller, not across callers', async () => {
    for (let i = 0; i < ATTEMPTS_PER_HOUR; i++) {
      expect(await redeem(env, { key: 'ZM-AAAA-AAAA-AAAA-AAAA', deviceId: dev(1) }, 'bad', 1000)).toMatchObject({ status: 404 });
    }
    expect(await redeem(env, { key: 'ZM-AAAA-AAAA-AAAA-AAAA', deviceId: dev(1) }, 'bad', 1000)).toMatchObject({ status: 429 });
    const key = await addKey();
    expect((await redeem(env, { key, deviceId: dev(1) }, 'other', 1000)).ok).toBe(true);
    // the next hour starts fresh
    expect(await redeem(env, { key: 'ZM-AAAA-AAAA-AAAA-AAAA', deviceId: dev(1) }, 'bad', 1000 + 3600)).toMatchObject({ status: 404 });
  });
});
