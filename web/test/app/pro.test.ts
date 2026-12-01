// Signature checks with real Ed25519 keys (WebCrypto, as in the browser).
import { describe, expect, it } from 'vitest';
import { checkPass } from '../../src/app/pro.ts';
import { base64UrlEncode } from '../../src/core/pro.ts';

async function signer() {
  const kp = (await crypto.subtle.generateKey({ name: 'Ed25519' }, true, ['sign', 'verify'])) as CryptoKeyPair;
  const pub = base64UrlEncode(new Uint8Array(await crypto.subtle.exportKey('raw', kp.publicKey)));
  const sign = async (claims: object) => {
    const head = `zmp1.${base64UrlEncode(new TextEncoder().encode(JSON.stringify(claims)))}`;
    const s = new Uint8Array(await crypto.subtle.sign({ name: 'Ed25519' }, kp.privateKey, new TextEncoder().encode(head)));
    return `${head}.${base64UrlEncode(s)}`;
  };
  return { pub, sign };
}

const base = { sub: 'd_1', pro: true, kid: 'k1', src: 'key', iat: 1000, exp: null };

describe('checkPass', () => {
  it('no pass means free, with no problem', async () => {
    expect(await checkPass(null, 'd_1', 2000, {})).toEqual({ pro: false, claims: null, problem: null });
  });

  it('a genuine pass unlocks Pro', async () => {
    const s = await signer();
    const r = await checkPass(await s.sign(base), 'd_1', 2000, { k1: s.pub });
    expect(r.pro).toBe(true);
    expect(r.problem).toBeNull();
  });

  it('a pass signed by another key is refused', async () => {
    const real = await signer();
    const fake = await signer();
    const r = await checkPass(await fake.sign(base), 'd_1', 2000, { k1: real.pub });
    expect(r).toMatchObject({ pro: false, problem: 'bad-signature' });
  });

  it('editing the payload breaks the signature', async () => {
    const s = await signer();
    const t = await s.sign({ ...base, pro: false });
    const [, , sig] = t.split('.');
    const forged = `zmp1.${base64UrlEncode(new TextEncoder().encode(JSON.stringify(base)))}.${sig}`;
    expect((await checkPass(forged, 'd_1', 2000, { k1: s.pub })).problem).toBe('bad-signature');
  });

  it('an unknown key id and a copied pass are refused', async () => {
    const s = await signer();
    expect((await checkPass(await s.sign({ ...base, kid: 'k9' }), 'd_1', 2000, { k1: s.pub })).problem).toBe('unknown-key');
    expect((await checkPass(await s.sign(base), 'd_2', 2000, { k1: s.pub })).problem).toBe('other-device');
  });

  it('with no keys configured nothing unlocks', async () => {
    const s = await signer();
    expect((await checkPass(await s.sign(base), 'd_1', 2000)).pro).toBe(false);
  });
});
