// Is this browser Pro? Reads the stored Pro pass, checks its Ed25519
// signature with WebCrypto and applies the rules in core/pro.ts.
// Replaces the demo's "Unlock Pro" switch: the only way in is a signed pass.

import { formatProKey } from '../core/prokey.ts';
import { PRO_PASS_KEYS } from '../core/config.ts';
import { base64UrlDecode, judgePass, parsePass, type PassProblem, type ProPassClaims } from '../core/pro.ts';
import { exportsLeft, recordExport, type ExportLog } from '../core/quota.ts';
import * as store from './storage.ts';

const PASS_META = 'proPass';
const DEVICE_META = 'deviceId';
const KEY_META = 'proKey';

export interface ProStatus {
  pro: boolean;
  claims: ProPassClaims | null;
  problem: PassProblem | null;
}

const importedKeys = new Map<string, Promise<CryptoKey | null>>();

function publicKey(kid: string, keys: Readonly<Record<string, string>>): Promise<CryptoKey | null> {
  const raw = keys[kid];
  if (raw === undefined) return Promise.resolve(null);
  const cacheKey = `${kid}:${raw}`;
  let p = importedKeys.get(cacheKey);
  if (!p) {
    const bytes = base64UrlDecode(raw);
    p =
      bytes && bytes.length === 32
        ? crypto.subtle.importKey('raw', bytes, { name: 'Ed25519' }, false, ['verify']).catch(() => null)
        : Promise.resolve(null);
    importedKeys.set(cacheKey, p);
  }
  return p;
}

/** Checks a pass for this device. `keys` is injectable for tests. */
export async function checkPass(
  token: string | null,
  deviceId: string,
  nowSeconds = Math.floor(Date.now() / 1000),
  keys: Readonly<Record<string, string>> = PRO_PASS_KEYS,
): Promise<ProStatus> {
  if (!token) return { pro: false, claims: null, problem: null };
  const pass = parsePass(token);
  if (!pass) return { pro: false, claims: null, problem: 'malformed' };
  const key = await publicKey(pass.claims.kid, keys);
  let ok: boolean | null = null;
  if (key) {
    try {
      ok = await crypto.subtle.verify({ name: 'Ed25519' }, key, pass.signature, new TextEncoder().encode(pass.signedText));
    } catch {
      ok = false;
    }
  }
  const problem = judgePass(pass, ok, deviceId, nowSeconds);
  return { pro: problem === null, claims: pass.claims, problem };
}

/** A random id for this browser, made once and kept with the zines. */
export async function deviceId(): Promise<string> {
  const have = await store.getMeta<string | null>(DEVICE_META, null);
  if (have) return have;
  const id = `d_${crypto.randomUUID()}`;
  await store.setMeta(DEVICE_META, id);
  return id;
}

/** Pro status from the stored pass, on start-up. */
export async function loadProStatus(): Promise<ProStatus> {
  const token = await store.getMeta<string | null>(PASS_META, null);
  return checkPass(token, await deviceId());
}

/** This device's friend-key pass, to link to an account; null without one. */
export async function devicePass(): Promise<string | null> {
  const token = await store.getMeta<string | null>(PASS_META, null);
  const status = await checkPass(token, await deviceId());
  return status.pro && status.claims?.src === 'key' ? token : null;
}

/** Keeps a pass only if it checks out for this device. */
export async function savePass(token: string): Promise<ProStatus> {
  const status = await checkPass(token, await deviceId());
  if (status.pro) await store.setMeta(PASS_META, token.trim());
  return status;
}

export type RedeemOutcome = { ok: true; devicesUsed: number; maxDevices: number } | { ok: false; message: string };

const MESSAGES: Record<string, string> = {
  'invalid-key': 'That key isn’t right. Check it and try again.',
  'key-full': 'That key is already in use on its two devices.',
  'key-revoked': 'That key has been switched off.',
  'rate-limited': 'Too many tries. Please wait an hour and try again.',
  'bad-request': 'That doesn’t look like a key.',
};

/** Sends a friend key to the server and keeps the pass it returns. */
export async function redeemKey(key: string): Promise<RedeemOutcome> {
  let res: Response;
  try {
    res = await fetch('/api/v1/redeem', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ key, deviceId: await deviceId() }),
    });
  } catch {
    return { ok: false, message: 'Couldn’t reach ZineMaker. Check your connection and try again.' };
  }
  const data = (await res.json().catch(() => ({}))) as { pass?: string; error?: string; devicesUsed?: number; maxDevices?: number };
  if (!res.ok || !data.pass) return { ok: false, message: MESSAGES[data.error ?? ''] ?? 'Something went wrong. Please try again.' };
  const status = await savePass(data.pass);
  if (!status.pro) return { ok: false, message: 'The key worked but this app couldn’t verify it. Please update the app.' };
  await store.setMeta(KEY_META, formatProKey(key));
  return { ok: true, devicesUsed: data.devicesUsed ?? 1, maxDevices: data.maxDevices ?? 2 };
}

/** The friend key redeemed on this device, to show (and copy) in the menu. */
export async function savedProKey(): Promise<string | null> {
  return store.getMeta<string | null>(KEY_META, null);
}

// ---- the free export allowance (core/quota.ts), per device until accounts exist
const EXPORT_LOG = 'exportLog';
export async function exportsLeftThisMonth(limit: number): Promise<number> {
  return exportsLeft(await store.getMeta<ExportLog | null>(EXPORT_LOG, null), limit, Date.now());
}
export async function countExport(): Promise<void> {
  await store.setMeta(EXPORT_LOG, recordExport(await store.getMeta<ExportLog | null>(EXPORT_LOG, null), Date.now()));
}
