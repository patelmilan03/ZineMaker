-- M8: a signed-in account claims Pro from a friend key (Milan, 2026-12-01: 1a).
-- The app sends its device pass (from the Cloudflare redeem function); the
-- entitlement Edge Function checks the signature, then calls claim_friend_key().
-- At most 2 accounts per key. Service role only.

create table public.key_claims (
  key_id     text not null check (key_id ~ '^[0-9a-f]{10}$'),
  user_id    uuid not null references auth.users (id) on delete cascade,
  claimed_at timestamptz not null default now(),
  primary key (key_id, user_id)
);
alter table public.key_claims enable row level security; -- no policies: no client access

create function public.claim_friend_key(uid uuid, kid text, max_accounts int default 2) returns text
language plpgsql security definer set search_path = '' as $$
begin
  -- Serialise claims of the same key so two at once can't both pass the count.
  perform pg_advisory_xact_lock(hashtext('key_claims:' || kid));
  if not exists (select 1 from public.key_claims c where c.key_id = kid and c.user_id = uid) then
    if (select count(*) from public.key_claims c where c.key_id = kid) >= max_accounts then
      return 'key-full';
    end if;
    insert into public.key_claims (key_id, user_id) values (kid, uid);
  end if;
  insert into public.pro_grants (user_id, source, until) values (uid, 'friend_key', 'infinity')
  on conflict (user_id, source) do update set until = 'infinity';
  return 'ok';
end $$;
revoke execute on function public.claim_friend_key(uuid, text, int) from public, anon, authenticated;

-- Where the user's Pro comes from right now, for the account pass ('key', 'grant' or null).
create function public.pro_source(uid uuid) returns text
language sql stable security definer set search_path = '' as $$
  select case
    when exists (select 1 from public.pro_grants g where g.user_id = uid and g.source = 'friend_key' and g.until > now()) then 'key'
    when exists (select 1 from public.pro_grants g where g.user_id = uid and g.source = 'manual' and g.until > now()) then 'grant'
  end;
$$;
revoke execute on function public.pro_source(uuid) from public, anon, authenticated;
