-- Hardening after the first security/performance advisor run (2026-12-01).
--
-- Not included: public.rls_auto_enable(). Supabase creates it for the
-- dashboard's "auto-enable RLS" option; it is not in our migrations, so it is
-- handled in the dashboard / by a separate one-off, not here.

-- is_pro(): the templates RLS policies call it as the signed-in user, so
-- `authenticated` keeps EXECUTE. Signed-out callers have no use for it and
-- could probe whether a guessed user id has Pro.
revoke execute on function public.is_pro(uuid) from anon, public;

-- Trigger function: it fires on writes without anyone holding EXECUTE;
-- calling it directly through the API is never needed.
revoke execute on function public.templates_before_write() from anon, authenticated, public;

-- Covering index for the key_claims -> auth.users foreign key (account deletion).
create index if not exists key_claims_user_id_idx on public.key_claims (user_id);
