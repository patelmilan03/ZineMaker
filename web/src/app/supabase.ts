// The Supabase side of account.ts. Loaded on demand, so free users never
// download it or contact Supabase.

import { createClient, type Session as SupabaseSession } from '@supabase/supabase-js';
import { SUPABASE } from '../core/config.ts';
import { CALLBACK_QUERY, type AuthGateway, type Session } from './account.ts';

let gateway: AuthGateway | null = null;

const toSession = (s: SupabaseSession): Session => ({ userId: s.user.id, email: s.user.email ?? '', accessToken: s.access_token });

export function supabaseGateway(): AuthGateway {
  if (gateway) return gateway;
  const client = createClient(SUPABASE.url, SUPABASE.publishableKey, {
    auth: { flowType: 'pkce', persistSession: true, autoRefreshToken: true, detectSessionInUrl: true },
  });
  gateway = {
    async sendCode(email) {
      const { error } = await client.auth.signInWithOtp({ email, options: { shouldCreateUser: true } });
      if (error) throw error;
    },
    async verifyCode(email, code) {
      const { data, error } = await client.auth.verifyOtp({ email, token: code, type: 'email' });
      if (error || !data.session) throw error ?? new Error('no session');
      return toSession(data.session);
    },
    async signInWithGoogle() {
      const { error } = await client.auth.signInWithOAuth({
        provider: 'google',
        options: { redirectTo: `${location.origin}/?${CALLBACK_QUERY}`, queryParams: { prompt: 'select_account' } },
      });
      if (error) throw error;
    },
    async session() {
      const { data, error } = await client.auth.getSession();
      if (data.session) return toSession(data.session);
      if (error && error.name === 'AuthRetryableFetchError') throw error;
      return null;
    },
    async signOut() {
      await client.auth.signOut({ scope: 'local' });
    },
  };
  return gateway;
}
