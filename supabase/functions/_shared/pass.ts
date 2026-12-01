// Pro passes on the backend: check a device pass (from the friend-key redeem
// function) and sign an account pass. Same format as web/src/core/pro.ts:
//   zmp1.<base64url(JSON claims)>.<base64url(Ed25519 signature over "zmp1.<payload>")>
// Kept self-contained so the Edge Function bundle needs nothing outside supabase/functions.

export const PASS_PREFIX = 'zmp1';

export interface PassClaims {
  sub: string;
  pro: boolean;
  kid: string;
  src: string;
  iat: number;
  exp: number | null;
  keyId?: string;
}

export function b64urlEncode(bytes: Uint8Array): string {
  let bin = '';
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

export function b64urlDecode(s: string): Uint8Array | null {
  if (!/^[A-Za-z0-9_-]*$/.test(s) || s.length % 4 === 1) return null;
  const pad = s.replace(/-/g, '+').replace(/_/g, '/') + '='.repeat((4 - (s.length % 4)) % 4);
  return Uint8Array.from(atob(pad), (c) => c.charCodeAt(0));
}

export function importPublicKey(rawB64url: string): Promise<CryptoKey> {
  const raw = b64urlDecode(rawB64url);
  if (!raw || raw.length !== 32) throw new Error('bad public key');
  return crypto.subtle.importKey('raw', raw, { name: 'Ed25519' }, false, ['verify']);
}

export function importPrivateKey(pkcs8B64url: string): Promise<CryptoKey> {
  const der = b64urlDecode(pkcs8B64url);
  if (!der) throw new Error('bad private key');
  return crypto.subtle.importKey('pkcs8', der, { name: 'Ed25519' }, false, ['sign']);
}

/** Public keys by kid, from a JSON object of base64url raw keys. */
export async function importKeyRing(json: string): Promise<Record<string, CryptoKey>> {
  const out: Record<string, CryptoKey> = {};
  for (const [kid, pub] of Object.entries(JSON.parse(json || '{}') as Record<string, string>)) {
    out[kid] = await importPublicKey(pub);
  }
  return out;
}

export async function signPass(claims: PassClaims, key: CryptoKey): Promise<string> {
  const head = `${PASS_PREFIX}.${b64urlEncode(new TextEncoder().encode(JSON.stringify(claims)))}`;
  const sig = new Uint8Array(await crypto.subtle.sign({ name: 'Ed25519' }, key, new TextEncoder().encode(head)));
  return `${head}.${b64urlEncode(sig)}`;
}

export type PassCheck = { ok: true; claims: PassClaims } | { ok: false; problem: 'malformed' | 'unknown-key' | 'bad-signature' | 'expired' | 'not-pro' };

function isClaims(v: unknown): v is PassClaims {
  const c = v as Record<string, unknown> | null;
  return !!c && typeof c === 'object' && typeof c.sub === 'string' && typeof c.pro === 'boolean' && typeof c.kid === 'string' &&
    typeof c.src === 'string' && typeof c.iat === 'number' && (c.exp === null || typeof c.exp === 'number') &&
    (c.keyId === undefined || typeof c.keyId === 'string');
}

/** Checks a pass against the trusted keys. The device id is not checked: accounts claim device passes. */
export async function checkPass(token: unknown, keys: Record<string, CryptoKey>, nowSeconds: number): Promise<PassCheck> {
  if (typeof token !== 'string' || token.length > 4096) return { ok: false, problem: 'malformed' };
  const parts = token.trim().split('.');
  if (parts.length !== 3 || parts[0] !== PASS_PREFIX) return { ok: false, problem: 'malformed' };
  const payload = b64urlDecode(parts[1]!);
  const sig = b64urlDecode(parts[2]!);
  if (!payload || !sig || sig.length !== 64) return { ok: false, problem: 'malformed' };
  let claims: unknown;
  try {
    claims = JSON.parse(new TextDecoder().decode(payload));
  } catch {
    return { ok: false, problem: 'malformed' };
  }
  if (!isClaims(claims)) return { ok: false, problem: 'malformed' };
  const key = Object.hasOwn(keys, claims.kid) ? keys[claims.kid] : undefined;
  if (!key) return { ok: false, problem: 'unknown-key' };
  const good = await crypto.subtle.verify({ name: 'Ed25519' }, key, sig, new TextEncoder().encode(`${parts[0]}.${parts[1]}`));
  if (!good) return { ok: false, problem: 'bad-signature' };
  if (claims.exp !== null && claims.exp <= nowSeconds) return { ok: false, problem: 'expired' };
  if (!claims.pro) return { ok: false, problem: 'not-pro' };
  return { ok: true, claims };
}
