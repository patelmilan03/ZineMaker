// Friend Pro keys: redeem a one-time key, get back a signed Pro pass.
// Runs as a Cloudflare Pages Function on the same origin as the website
// (/api/v1/redeem), so there is no CORS and the CSP needs no change.
//
// Keys are never stored: only their SHA-256 hash. A key unlocks up to
// `max_devices` devices (2 by default). The pass format is core/pro.ts.

import { base64UrlEncode, PRO_PASS_PREFIX, type ProPassClaims } from '../../src/core/pro.ts';

// ----- the slice of D1 we use (so tests can run on node:sqlite) -----
export interface Stmt {
  bind(...v: unknown[]): Stmt;
  first<T = Record<string, unknown>>(): Promise<T | null>;
  run(): Promise<unknown>;
}
export interface Db {
  prepare(sql: string): Stmt;
  batch(stmts: Stmt[]): Promise<unknown[]>;
}

export interface Env {
  DB: Db;
  /** Ed25519 private key, PKCS8, base64url. A secret. */
  PRO_SIGNING_KEY: string;
  /** Id of that key; the apps hold the matching public key under this id. */
  PRO_KID: string;
}

export const KEY_ALPHABET = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ'; // no 0 O 1 I
export const KEY_GROUPS = 4;
export const KEY_GROUP_LEN = 4;
export const ATTEMPTS_PER_HOUR = 10;

/** `ZM-ABCD-EFGH-JKLM-NPQR` from 80 random bits. */
export function generateKey(random: (n: number) => Uint8Array = (n) => crypto.getRandomValues(new Uint8Array(n))): string {
  const groups: string[] = [];
  for (let g = 0; g < KEY_GROUPS; g++) {
    const bytes = random(KEY_GROUP_LEN);
    groups.push(Array.from(bytes, (b) => KEY_ALPHABET[b & 31]).join(''));
  }
  return `ZM-${groups.join('-')}`;
}

/** Uppercases, drops spaces, dashes and the ZM prefix. Null when it can't be a key. */
export function normalizeKey(input: string): string | null {
  if (typeof input !== 'string' || input.length > 64) return null;
  let s = input.toUpperCase().replace(/[\s-]/g, '');
  if (s.length === KEY_GROUPS * KEY_GROUP_LEN + 2 && s.startsWith('ZM')) s = s.slice(2);
  if (s.length !== KEY_GROUPS * KEY_GROUP_LEN) return null;
  for (const ch of s) if (!KEY_ALPHABET.includes(ch)) return null;
  return s;
}

export async function sha256Hex(text: string): Promise<string> {
  const d = new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text)));
  return Array.from(d, (b) => b.toString(16).padStart(2, '0')).join('');
}

export async function hashKey(normalized: string): Promise<{ hash: string; keyId: string }> {
  const hash = await sha256Hex(`zm-key:${normalized}`);
  return { hash, keyId: hash.slice(0, 10) };
}

export const DEVICE_ID = /^d_[0-9a-f-]{36}$/;

export type RedeemResult =
  | { ok: true; pass: string; keyId: string; devicesUsed: number; maxDevices: number }
  | { ok: false; status: number; error: 'bad-request' | 'rate-limited' | 'invalid-key' | 'key-full' | 'key-revoked' | 'server' };

async function sign(env: Env, claims: ProPassClaims): Promise<string> {
  const head = `${PRO_PASS_PREFIX}.${base64UrlEncode(new TextEncoder().encode(JSON.stringify(claims)))}`;
  const pad = env.PRO_SIGNING_KEY.replace(/-/g, '+').replace(/_/g, '/');
  const der = Uint8Array.from(atob(pad + '='.repeat((4 - (pad.length % 4)) % 4)), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey('pkcs8', der, { name: 'Ed25519' }, false, ['sign']);
  const sig = new Uint8Array(await crypto.subtle.sign({ name: 'Ed25519' }, key, new TextEncoder().encode(head)));
  return `${head}.${base64UrlEncode(sig)}`;
}

/** Counts this attempt against the caller; false when over the hourly limit. */
async function allowAttempt(db: Db, who: string, nowSec: number): Promise<boolean> {
  const bucket = `${await sha256Hex(`rl:${who}`)}:${Math.floor(nowSec / 3600)}`;
  await db.prepare('INSERT INTO attempts (bucket, n) VALUES (?, 1) ON CONFLICT(bucket) DO UPDATE SET n = n + 1').bind(bucket).run();
  const row = await db.prepare('SELECT n FROM attempts WHERE bucket = ?').bind(bucket).first<{ n: number }>();
  if (Math.random() < 0.02) {
    await db.prepare('DELETE FROM attempts WHERE bucket NOT LIKE ?').bind(`%:${Math.floor(nowSec / 3600)}`).run();
  }
  return (row?.n ?? 1) <= ATTEMPTS_PER_HOUR;
}

export async function redeem(env: Env, body: unknown, who: string, nowSec = Math.floor(Date.now() / 1000)): Promise<RedeemResult> {
  const b = (typeof body === 'object' && body !== null ? body : {}) as Record<string, unknown>;
  const deviceId = b.deviceId;
  if (typeof deviceId !== 'string' || !DEVICE_ID.test(deviceId) || typeof b.key !== 'string') {
    return { ok: false, status: 400, error: 'bad-request' };
  }
  if (!(await allowAttempt(env.DB, who, nowSec))) return { ok: false, status: 429, error: 'rate-limited' };
  const normalized = normalizeKey(b.key);
  if (!normalized) return { ok: false, status: 404, error: 'invalid-key' };
  const { hash, keyId } = await hashKey(normalized);
  const row = await env.DB.prepare('SELECT max_devices, revoked_at FROM keys WHERE key_hash = ?').bind(hash).first<{ max_devices: number; revoked_at: number | null }>();
  if (!row) return { ok: false, status: 404, error: 'invalid-key' };
  if (row.revoked_at !== null) return { ok: false, status: 403, error: 'key-revoked' };

  // Claim a seat atomically: the insert only happens while seats remain.
  await env.DB
    .prepare(
      `INSERT INTO redemptions (key_hash, device_id, redeemed_at)
       SELECT ?, ?, ?
       WHERE EXISTS (SELECT 1 FROM redemptions WHERE key_hash = ? AND device_id = ?)
          OR (SELECT COUNT(*) FROM redemptions WHERE key_hash = ?) < ?
       ON CONFLICT(key_hash, device_id) DO NOTHING`,
    )
    .bind(hash, deviceId, nowSec, hash, deviceId, hash, row.max_devices)
    .run();
  const mine = await env.DB.prepare('SELECT 1 AS x FROM redemptions WHERE key_hash = ? AND device_id = ?').bind(hash, deviceId).first();
  if (!mine) return { ok: false, status: 409, error: 'key-full' };
  const used = await env.DB.prepare('SELECT COUNT(*) AS n FROM redemptions WHERE key_hash = ?').bind(hash).first<{ n: number }>();

  const pass = await sign(env, { sub: deviceId, pro: true, kid: env.PRO_KID, src: 'key', iat: nowSec, exp: null, keyId });
  return { ok: true, pass, keyId, devicesUsed: used?.n ?? 1, maxDevices: row.max_devices };
}
