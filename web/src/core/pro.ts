// The Pro pass: a small signed token that says "this device has Pro".
// Pure (no DOM, no crypto): parsing and the rules for accepting a pass live
// here so they port line for line to Dart. Checking the signature is done by
// the caller (web: WebCrypto in app/pro.ts), which passes the result in.
//
// Format:  zmp1.<payload>.<signature>
//   payload   = base64url(JSON of ProPassClaims), no padding
//   signature = base64url(Ed25519 signature over the ASCII text "zmp1.<payload>")
// The same pass shape is what the login design (pro-accounts-payments.md §8.3)
// signs later, so a friend key's pass and an account's pass look alike.

export const PRO_PASS_PREFIX = 'zmp1';

export interface ProPassClaims {
  /** Who the pass is for: this device's id now; an account id later. */
  sub: string;
  pro: boolean;
  /** Which signing key made it, so keys can be rotated. */
  kid: string;
  /** Where Pro came from: 'key' (friend key), later 'purchase' or 'grant'. */
  src: string;
  /** Issued at, seconds since 1970. */
  iat: number;
  /** Expires at, seconds since 1970; null means it never expires. */
  exp: number | null;
  /** The redeemed key's public id (never the key itself), so it can be claimed later. */
  keyId?: string;
}

export interface ParsedPass {
  claims: ProPassClaims;
  /** The bytes the signature covers: "zmp1.<payload>". */
  signedText: string;
  signature: Uint8Array<ArrayBuffer>;
}

export type PassProblem = 'malformed' | 'unknown-key' | 'bad-signature' | 'other-device' | 'expired' | 'not-pro';

const B64URL = /^[A-Za-z0-9_-]*$/;
const ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

export function base64UrlDecode(s: string): Uint8Array<ArrayBuffer> | null {
  if (!B64URL.test(s) || s.length % 4 === 1) return null;
  const out: number[] = [];
  let bits = 0;
  let value = 0;
  for (const ch of s) {
    value = (value << 6) | ALPHABET.indexOf(ch);
    bits += 6;
    if (bits >= 8) {
      bits -= 8;
      out.push((value >> bits) & 0xff);
      value &= (1 << bits) - 1;
    }
  }
  return new Uint8Array(out);
}

export function base64UrlEncode(bytes: Uint8Array): string {
  let out = '';
  let bits = 0;
  let value = 0;
  for (const b of bytes) {
    value = (value << 8) | b;
    bits += 8;
    while (bits >= 6) {
      bits -= 6;
      out += ALPHABET[(value >> bits) & 63];
      value &= (1 << bits) - 1;
    }
  }
  if (bits > 0) out += ALPHABET[(value << (6 - bits)) & 63];
  return out;
}

function utf8Decode(bytes: Uint8Array): string {
  // ASCII-only payloads in practice; decode UTF-8 by hand to stay DOM-free.
  let s = '';
  for (let i = 0; i < bytes.length; i++) {
    const b = bytes[i]!;
    if (b < 0x80) s += String.fromCharCode(b);
    else if (b >= 0xc0 && b < 0xe0 && i + 1 < bytes.length) s += String.fromCharCode(((b & 0x1f) << 6) | (bytes[++i]! & 0x3f));
    else if (b >= 0xe0 && b < 0xf0 && i + 2 < bytes.length) s += String.fromCharCode(((b & 0x0f) << 12) | ((bytes[++i]! & 0x3f) << 6) | (bytes[++i]! & 0x3f));
    else return '�';
  }
  return s;
}

function isClaims(v: unknown): v is ProPassClaims {
  if (typeof v !== 'object' || v === null) return false;
  const c = v as Record<string, unknown>;
  return (
    typeof c.sub === 'string' &&
    typeof c.pro === 'boolean' &&
    typeof c.kid === 'string' &&
    typeof c.src === 'string' &&
    typeof c.iat === 'number' &&
    (c.exp === null || typeof c.exp === 'number') &&
    (c.keyId === undefined || typeof c.keyId === 'string')
  );
}

/** Splits and decodes a pass. Says nothing about whether it is genuine. */
export function parsePass(token: string): ParsedPass | null {
  if (typeof token !== 'string' || token.length > 4096) return null;
  const parts = token.trim().split('.');
  if (parts.length !== 3 || parts[0] !== PRO_PASS_PREFIX) return null;
  const payload = base64UrlDecode(parts[1]!);
  const signature = base64UrlDecode(parts[2]!);
  if (!payload || !signature || signature.length !== 64) return null;
  let claims: unknown;
  try {
    claims = JSON.parse(utf8Decode(payload));
  } catch {
    return null;
  }
  if (!isClaims(claims)) return null;
  return { claims, signedText: `${parts[0]}.${parts[1]}`, signature };
}

/**
 * The rules for accepting a pass whose signature has already been checked.
 * `signatureOk` is the caller's Ed25519 result with the public key for `claims.kid`
 * (null when that kid isn't one the app knows).
 */
export function judgePass(
  pass: ParsedPass,
  signatureOk: boolean | null,
  deviceId: string,
  nowSeconds: number,
): PassProblem | null {
  if (signatureOk === null) return 'unknown-key';
  if (!signatureOk) return 'bad-signature';
  const c = pass.claims;
  if (c.sub !== deviceId) return 'other-device';
  if (c.exp !== null && c.exp <= nowSeconds) return 'expired';
  if (!c.pro) return 'not-pro';
  return null;
}
