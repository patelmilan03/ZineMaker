// Account sign-in logic against a fake Supabase and server, with real Ed25519
// passes. Storage runs on its in-memory fallback.
import { beforeEach, describe, expect, it } from 'vitest';
import * as account from '../../src/app/account.ts';
import * as store from '../../src/app/storage.ts';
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

const NOW = 1_000_000;
const session: account.Session = { userId: 'u1', email: 'a@example.test', accessToken: 't' };

async function setup(opts: { pro?: boolean; status?: number } = {}) {
  const s = await signer();
  const state = { now: NOW, session: session as account.Session | null, offline: false, calls: [] as string[] };
  const pass = await s.sign({ sub: 'u1', pro: opts.pro ?? true, kid: 'a1', src: 'grant', iat: NOW, exp: NOW + 14 * 86400 });
  account.useAccountDeps({
    nowSeconds: () => state.now,
    keys: { a1: s.pub },
    gateway: async () => ({
      sendCode: async () => {},
      verifyCode: async (_email, code) => {
        if (code !== '123456') throw { code: 'otp_expired', message: 'Token has expired or is invalid' };
        return session;
      },
      signInWithGoogle: async () => {},
      session: async () => {
        if (state.offline) throw new Error('fetch failed');
        return state.session;
      },
      signOut: async () => {},
    }),
    fetch: async (url) => {
      state.calls.push(String(url));
      if (state.offline) throw new Error('fetch failed');
      return new Response(JSON.stringify({ pass }), { status: opts.status ?? 200 });
    },
  });
  return state;
}

beforeEach(async () => {
  await store.setMeta('account', null);
  await store.setMeta('proPass', null);
});

describe('account sign-in', () => {
  it('is signed out until a code is accepted', async () => {
    await setup();
    expect(await account.loadAccount()).toBeNull();
    const wrong = await account.verifyCode(session.email, '000000');
    expect(wrong).toEqual({ ok: false, message: 'That code is wrong or has expired.' });
    expect(await account.loadAccount()).toBeNull();
  });

  it('a Pro account unlocks, stays unlocked offline and lapses with the pass', async () => {
    const st = await setup();
    const r = await account.verifyCode(session.email, ' 123 456 ');
    expect(r).toMatchObject({ ok: true, note: null, account: { email: session.email, pro: true } });
    st.offline = true;
    expect(await account.refreshEntitlement()).toMatchObject({ note: 'offline', account: { pro: true } });
    st.now = NOW + 15 * 86400;
    expect(await account.loadAccount()).toEqual({ email: session.email, pro: false });
  });

  it('an account without Pro signs in as free', async () => {
    await setup({ pro: false });
    const r = await account.verifyCode(session.email, '123456');
    expect(r).toMatchObject({ ok: true, account: { pro: false } });
  });

  it('is due for renewal after a day', async () => {
    const st = await setup();
    expect(await account.refreshDue()).toBe(false);
    await account.verifyCode(session.email, '123456');
    expect(await account.refreshDue()).toBe(false);
    st.now = NOW + account.REFRESH_AFTER_SECONDS;
    expect(await account.refreshDue()).toBe(true);
  });

  it('a revoked session signs the device out', async () => {
    const st = await setup();
    await account.verifyCode(session.email, '123456');
    st.session = null;
    await account.refreshEntitlement();
    expect(await account.loadAccount()).toBeNull();
  });

  it('sign out and delete forget the account; a failed delete keeps it', async () => {
    await setup();
    await account.verifyCode(session.email, '123456');
    await account.signOut();
    expect(await account.loadAccount()).toBeNull();

    await account.verifyCode(session.email, '123456');
    const st = await setup({ status: 500 });
    expect((await account.deleteAccount()).ok).toBe(false);
    expect(await account.loadAccount()).not.toBeNull();
    expect(st.calls[0]).toContain('/functions/v1/delete-account');

    await setup();
    expect((await account.deleteAccount()).ok).toBe(true);
    expect(await account.loadAccount()).toBeNull();
  });

  it('only a return from Google is treated as one', async () => {
    await setup();
    const cleaned: string[] = [];
    expect(await account.finishRedirect('https://x.test/?page=2', (p) => cleaned.push(p))).toBeNull();
    const done = await account.finishRedirect('https://x.test/?auth=callback&code=abc', (p) => cleaned.push(p));
    expect(done).toMatchObject({ ok: true, account: { pro: true } });
    const cancelled = await account.finishRedirect('https://x.test/?auth=callback&error=access_denied', (p) => cleaned.push(p));
    expect(cancelled?.ok).toBe(false);
    expect(cleaned).toEqual(['/', '/']);
  });
});
