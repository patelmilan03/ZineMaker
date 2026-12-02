// Pro accounts (docs/pro-accounts-payments.md §5, §6.2): sign-in with Google
// or an emailed code (off for now), and the account's Pro pass. Free users never sign
// in, so the Supabase library is only loaded once someone asks to.
// Mirrors app/lib/data/services/account_service.dart.

import { ACCOUNT_PASS_KEYS, SUPABASE } from '../core/config.ts';
import { checkPass, devicePass } from './pro.ts';
import * as store from './storage.ts';

const ACCOUNT_META = 'account';
/** How often the pass is renewed while online (O6). */
export const REFRESH_AFTER_SECONDS = 24 * 3600;
export const DELETE_CONFIRM = 'delete my account';

export interface StoredAccount {
  userId: string;
  email: string;
  /** The last account pass that said Pro, if any. */
  pass: string | null;
  /** When the server was last asked, seconds since 1970; 0 means never. */
  checkedAt: number;
}

export interface AccountStatus {
  email: string;
  pro: boolean;
}

export interface Session {
  userId: string;
  email: string;
  accessToken: string;
}

/** The parts of Supabase Auth the app uses. Tests pass a fake. */
export interface AuthGateway {
  sendCode(email: string): Promise<void>;
  verifyCode(email: string, code: string): Promise<Session>;
  signInWithGoogle(): Promise<void>;
  /** Null means signed out for good; throws when it can't tell (offline). */
  session(): Promise<Session | null>;
  signOut(): Promise<void>;
}

export interface AccountDeps {
  gateway: () => Promise<AuthGateway>;
  fetch: typeof fetch;
  nowSeconds: () => number;
  keys: Readonly<Record<string, string>>;
}

/** 'key-full': signed in fine, but this device's friend key is on two other accounts. */
export type RefreshNote = 'key-full' | 'offline' | null;

export interface Refreshed {
  account: AccountStatus | null;
  note: RefreshNote;
}

const defaults: AccountDeps = {
  gateway: async () => (await import('./supabase.ts')).supabaseGateway(),
  fetch: (input, init) => fetch(input, init),
  nowSeconds: () => Math.floor(Date.now() / 1000),
  keys: ACCOUNT_PASS_KEYS,
};
let deps: AccountDeps = defaults;

export function useAccountDeps(over: Partial<AccountDeps> | null): void {
  deps = over ? { ...defaults, ...over } : defaults;
}

const stored = () => store.getMeta<StoredAccount | null>(ACCOUNT_META, null);
const forget = () => store.setMeta(ACCOUNT_META, null);

async function statusOf(a: StoredAccount): Promise<AccountStatus> {
  const s = await checkPass(a.pass, a.userId, deps.nowSeconds(), deps.keys);
  return { email: a.email, pro: s.pro };
}

/** Who is signed in and whether that gives Pro, from this device only (works offline). */
export async function loadAccount(): Promise<AccountStatus | null> {
  const a = await stored();
  return a ? statusOf(a) : null;
}

export async function refreshDue(): Promise<boolean> {
  const a = await stored();
  return a !== null && deps.nowSeconds() - a.checkedAt >= REFRESH_AFTER_SECONDS;
}

function callFunction(name: string, session: Session, body: unknown): Promise<Response> {
  return deps.fetch(`${SUPABASE.url}/functions/v1/${name}`, {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      apikey: SUPABASE.publishableKey,
      authorization: `Bearer ${session.accessToken}`,
    },
    body: JSON.stringify(body),
  });
}

const offline = async (): Promise<Refreshed> => ({ account: await loadAccount(), note: 'offline' });

/**
 * Asks the server for a fresh pass and links this device's friend key to the
 * account. Offline keeps what is stored (the pass is trusted until it expires).
 */
export async function refreshEntitlement(): Promise<Refreshed> {
  let session: Session | null;
  try {
    session = await (await deps.gateway()).session();
  } catch {
    return offline();
  }
  if (!session) {
    await forget(); // revoked or expired for good
    return { account: null, note: null };
  }
  let note: RefreshNote = null;
  let res: Response;
  try {
    const key = await devicePass();
    res = await callFunction('entitlement', session, key ? { devicePass: key } : {});
    if (res.status === 409) note = 'key-full';
    // A friend pass the server won't take must not block the account's own Pro.
    if (res.status === 409 || (res.status === 400 && key)) res = await callFunction('entitlement', session, {});
  } catch {
    return offline();
  }
  const data = (await res.json().catch(() => ({}))) as { pass?: string };
  if (!res.ok || !data.pass) return offline();
  const checked = await checkPass(data.pass, session.userId, deps.nowSeconds(), deps.keys);
  // Signed out while we were waiting: don't bring the account back.
  if (!(await stored())) return { account: null, note: null };
  const next: StoredAccount = {
    userId: session.userId,
    email: session.email,
    pass: checked.pro ? data.pass : null,
    checkedAt: deps.nowSeconds(),
  };
  await store.setMeta(ACCOUNT_META, next);
  return { account: await statusOf(next), note };
}

async function signedIn(session: Session): Promise<Refreshed> {
  const old = await stored();
  const next: StoredAccount = {
    userId: session.userId,
    email: session.email,
    pass: old?.userId === session.userId ? old.pass : null,
    checkedAt: 0,
  };
  await store.setMeta(ACCOUNT_META, next);
  const r = await refreshEntitlement();
  return { account: r.account ?? { email: session.email, pro: false }, note: r.note };
}

export type Outcome<T = object> = ({ ok: true } & T) | { ok: false; message: string };

const UNREACHABLE = 'Couldn’t reach ZineMaker. Check your connection and try again.';
const TOO_MANY = 'Too many tries. Please wait a while and try again.';

/** Plain words for what Supabase Auth reports. */
export function authMessage(error: unknown): string {
  const e = (error ?? {}) as { code?: string; status?: number; message?: string; name?: string };
  const text = `${e.code ?? ''} ${e.message ?? ''}`.toLowerCase();
  if (e.status === 429 || text.includes('rate limit') || text.includes('rate_limit')) return TOO_MANY;
  if (text.includes('not authorized') || text.includes('email_address_not_authorized'))
    return 'We can’t email that address yet. Use Google instead.';
  if (text.includes('otp_expired') || text.includes('expired or is invalid')) return 'That code is wrong or has expired.';
  if (text.includes('email_address_invalid') || text.includes('invalid format') || text.includes('validate email'))
    return 'That doesn’t look like an email address.';
  if (e.name === 'AuthRetryableFetchError' || text.includes('fetch')) return UNREACHABLE;
  return 'Sign-in didn’t work. Please try again.';
}

export async function sendCode(email: string): Promise<Outcome> {
  try {
    await (await deps.gateway()).sendCode(email.trim());
    return { ok: true };
  } catch (e) {
    return { ok: false, message: authMessage(e) };
  }
}

export async function verifyCode(email: string, code: string): Promise<Outcome<Refreshed>> {
  let session: Session;
  try {
    session = await (await deps.gateway()).verifyCode(email.trim(), code.replace(/\s/g, ''));
  } catch (e) {
    return { ok: false, message: authMessage(e) };
  }
  return { ok: true, ...(await signedIn(session)) };
}

/** Leaves the page for Google; `finishRedirect` picks up on the way back. */
export async function signInWithGoogle(): Promise<Outcome> {
  try {
    await (await deps.gateway()).signInWithGoogle();
    return { ok: true };
  } catch (e) {
    return { ok: false, message: authMessage(e) };
  }
}

/** Marks the address Google sends people back to. */
export const CALLBACK_QUERY = 'auth=callback';

/**
 * Call at start-up, before the router rewrites the address: if we are coming
 * back from Google, finishes signing in and cleans the address bar.
 * Null when this wasn't a return from Google.
 */
export async function finishRedirect(url: string, cleanUrl: (path: string) => void): Promise<Outcome<Refreshed> | null> {
  const u = new URL(url);
  // `code` alone covers Supabase falling back to the bare site address.
  if (u.searchParams.get('auth') !== 'callback' && !u.searchParams.has('code')) return null;
  const cancelled = { ok: false, message: 'Google sign-in was cancelled or didn’t finish.' } as const;
  try {
    // Creating the client exchanges the ?code= in the address for a session.
    const session = u.searchParams.has('error') ? null : await (await deps.gateway()).session();
    cleanUrl(u.pathname);
    return session ? { ok: true, ...(await signedIn(session)) } : cancelled;
  } catch (e) {
    cleanUrl(u.pathname);
    return { ok: false, message: authMessage(e) };
  }
}

/** Zines and any friend-key Pro stay; only the account leaves this device. */
export async function signOut(): Promise<void> {
  await forget();
  try {
    await (await deps.gateway()).signOut();
  } catch {
    // offline: the stored account is already gone
  }
}

export async function deleteAccount(): Promise<Outcome> {
  try {
    const session = await (await deps.gateway()).session();
    if (!session) return { ok: false, message: 'Please sign in again, then delete the account.' };
    const res = await callFunction('delete-account', session, { confirm: DELETE_CONFIRM });
    if (res.status === 429) return { ok: false, message: TOO_MANY };
    if (!res.ok) return { ok: false, message: 'The account wasn’t deleted. Please try again.' };
  } catch {
    return { ok: false, message: UNREACHABLE };
  }
  await signOut();
  return { ok: true };
}
