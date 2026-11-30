// Is this browser Pro? Reads the stored Pro pass, checks its Ed25519
// signature with WebCrypto and applies the rules in core/pro.ts.
// Replaces the demo's "Unlock Pro" switch: the only way in is a signed pass.

import { PRO_PASS_KEYS } from '../core/config.ts';
import { base64UrlDecode, judgePass, parsePass, type PassProblem, type ProPassClaims } from '../core/pro.ts';
import * as store from './storage.ts';

const PASS_META = 'proPass';
const DEVICE_META = 'deviceId';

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

/** Keeps a pass only if it checks out for this device. */
export async function savePass(token: string): Promise<ProStatus> {
  const status = await checkPass(token, await deviceId());
  if (status.pro) await store.setMeta(PASS_META, token.trim());
  return status;
}
