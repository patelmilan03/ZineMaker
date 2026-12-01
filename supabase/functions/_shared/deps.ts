// What the handlers need from the outside world, as an interface so tests can
// pass fakes. realDeps() wires it to Supabase with the service role key.
import { createClient } from 'npm:@supabase/supabase-js@2.119.0';
import { importKeyRing, importPrivateKey } from './pass.ts';

export interface Deps {
  /** The user id for an access token, or null if it isn't a valid session. */
  userFromToken(token: string): Promise<string | null>;
  /** One rate-limit token; false when over the limit. */
  takeToken(bucket: string, max: number, windowSeconds: number): Promise<boolean>;
  /** 'ok' or 'key-full'. */
  claimFriendKey(userId: string, keyId: string): Promise<'ok' | 'key-full'>;
  /** 'key', 'grant' or null (not Pro). */
  proSource(userId: string): Promise<string | null>;
  deleteUser(userId: string): Promise<void>;
  /** Public keys of the friend-key redeem function, by kid. */
  friendKeys: Record<string, CryptoKey>;
  /** Our account-pass signing key (a new key, decision 2a). */
  signer: { kid: string; key: CryptoKey };
  nowSeconds(): number;
}

function env(name: string): string {
  const v = Deno.env.get(name);
  if (!v) throw new Error(`missing env ${name}`);
  return v;
}

let cached: Promise<Deps> | null = null;

export function realDeps(): Promise<Deps> {
  cached ??= (async () => {
    const db = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });
    const rpc = async <T>(fn: string, args: Record<string, unknown>): Promise<T> => {
      const { data, error } = await db.rpc(fn, args);
      if (error) throw new Error(`${fn}: ${error.message}`);
      return data as T;
    };
    return {
      async userFromToken(token) {
        const { data, error } = await db.auth.getUser(token);
        return error || !data.user ? null : data.user.id;
      },
      takeToken: (bucket, max, windowSeconds) => rpc<boolean>('take_rate_token', { bucket, max_count: max, window_seconds: windowSeconds }),
      claimFriendKey: (uid, kid) => rpc<'ok' | 'key-full'>('claim_friend_key', { uid, kid }),
      proSource: (uid) => rpc<string | null>('pro_source', { uid }),
      async deleteUser(uid) {
        const { error } = await db.auth.admin.deleteUser(uid);
        if (error) throw new Error(`deleteUser: ${error.message}`);
      },
      friendKeys: await importKeyRing(env('FRIEND_PASS_KEYS')),
      signer: { kid: env('PASS_KID'), key: await importPrivateKey(env('PASS_SIGNING_KEY')) },
      nowSeconds: () => Math.floor(Date.now() / 1000),
    };
  })();
  return cached;
}
