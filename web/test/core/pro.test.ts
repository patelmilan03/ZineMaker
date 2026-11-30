import { describe, expect, it } from 'vitest';
import { base64UrlDecode, base64UrlEncode, judgePass, parsePass, PRO_PASS_PREFIX, type ProPassClaims } from '../../src/core/pro.ts';

const claims: ProPassClaims = { sub: 'd_1', pro: true, kid: 'k1', src: 'key', iat: 1000, exp: null, keyId: 'abc' };
const enc = (o: unknown) => base64UrlEncode(new TextEncoder().encode(JSON.stringify(o)));
const sig = base64UrlEncode(new Uint8Array(64));
const token = (o: unknown) => `${PRO_PASS_PREFIX}.${enc(o)}.${sig}`;

describe('base64url', () => {
  it('round-trips every length', () => {
    for (let n = 0; n < 40; n++) {
      const b = Uint8Array.from({ length: n }, (_, i) => (i * 37 + n) & 0xff);
      expect(base64UrlDecode(base64UrlEncode(b))).toEqual(b);
    }
  });
  it('rejects other alphabets and impossible lengths', () => {
    expect(base64UrlDecode('ab+/')).toBeNull();
    expect(base64UrlDecode('abcde')).toBeNull();
  });
});

describe('parsePass', () => {
  it('reads a well-formed pass', () => {
    const p = parsePass(token(claims))!;
    expect(p.claims).toEqual(claims);
    expect(p.signedText.startsWith('zmp1.')).toBe(true);
    expect(p.signature.length).toBe(64);
  });
  it('rejects junk', () => {
    expect(parsePass('')).toBeNull();
    expect(parsePass('zmp2.' + enc(claims) + '.' + sig)).toBeNull();
    expect(parsePass(token({ ...claims, pro: 'yes' }))).toBeNull();
    expect(parsePass(`zmp1.${enc(claims)}.${base64UrlEncode(new Uint8Array(10))}`)).toBeNull();
    expect(parsePass(`zmp1.bm90IGpzb24.${sig}`)).toBeNull();
  });
});

describe('judgePass', () => {
  const p = parsePass(token(claims))!;
  it('accepts a signed, current pass for this device', () => {
    expect(judgePass(p, true, 'd_1', 2000)).toBeNull();
  });
  it('names each problem', () => {
    expect(judgePass(p, null, 'd_1', 2000)).toBe('unknown-key');
    expect(judgePass(p, false, 'd_1', 2000)).toBe('bad-signature');
    expect(judgePass(p, true, 'd_2', 2000)).toBe('other-device');
    const exp = parsePass(token({ ...claims, exp: 1500 }))!;
    expect(judgePass(exp, true, 'd_1', 1499)).toBeNull();
    expect(judgePass(exp, true, 'd_1', 1500)).toBe('expired');
    const no = parsePass(token({ ...claims, pro: false }))!;
    expect(judgePass(no, true, 'd_1', 2000)).toBe('not-pro');
  });
});
