-- M8: Pro templates, Pro grants, rate buckets, keepalive.
-- docs/pro-accounts-payments.md §7.3, §8, §10. No payment tables (docs/payments.md, deferred).

-- ---------------------------------------------------------------- Pro grants
-- Until payments land, Pro comes from the friend-key pass (recorded here by
-- the entitlement function) or a manual grant. Written by the service role only.
create table public.pro_grants (
  user_id    uuid not null references auth.users (id) on delete cascade,
  source     text not null check (source in ('friend_key', 'manual')),
  until      timestamptz not null,
  created_at timestamptz not null default now(),
  primary key (user_id, source)
);
alter table public.pro_grants enable row level security;
create policy "read own grants" on public.pro_grants for select to authenticated
  using (user_id = (select auth.uid()));

create function public.is_pro(uid uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.pro_grants g where g.user_id = uid and g.until > now());
$$;

-- When the user's Pro last ended (null while Pro, or if never Pro).
create function public.pro_ended_at(uid uuid) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select case when public.is_pro(uid) then null
              else (select max(g.until) from public.pro_grants g where g.user_id = uid) end;
$$;

-- ---------------------------------------------------------------- templates
-- Light server-side check of a template body. The full rules are
-- shared/schema/template.v1.json, enforced by the apps and the Edge Functions.
create function public.template_body_ok(body jsonb, tid text, tname text) returns boolean
language sql immutable set search_path = '' as $$
  select jsonb_typeof(body) = 'object'
     and body ->> 'kind' = 'zinemaker.template'
     and body -> 'formatVersion' = '1'::jsonb
     and body ->> 'id' = tid
     and body ->> 'name' = tname
     and jsonb_typeof(body -> 'keepText') = 'boolean'
     and jsonb_typeof(body -> 'zine' -> 'pages') = 'array'
     and jsonb_array_length(body -> 'zine' -> 'pages') = (body -> 'zine' ->> 'pageCount')::int
     and position('imageId' in body::text) = 0
     and position('data:' in body::text) = 0;
$$;

create table public.templates (
  id             text primary key check (id ~ '^t_[a-z0-9]{6,40}$'),
  user_id        uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name           text not null check (char_length(name) between 1 and 60),
  body           jsonb not null check (octet_length(body::text) <= 65536),
  format_version int not null default 1 check (format_version = 1),
  rev            int not null default 1 check (rev >= 1),
  updated_at     timestamptz not null default now(),
  deleted_at     timestamptz,
  constraint body_valid check (public.template_body_ok(body, id, name))
);
create index templates_user on public.templates (user_id);

alter table public.templates enable row level security;
-- Owner only. Reading stays allowed after Pro ends (locked, T4); writing needs Pro.
create policy "owner reads" on public.templates for select to authenticated
  using (user_id = (select auth.uid()));
create policy "owner inserts while pro" on public.templates for insert to authenticated
  with check (user_id = (select auth.uid()) and public.is_pro((select auth.uid())));
create policy "owner updates while pro" on public.templates for update to authenticated
  using (user_id = (select auth.uid()) and public.is_pro((select auth.uid())))
  with check (user_id = (select auth.uid()));
create policy "owner deletes while pro" on public.templates for delete to authenticated
  using (user_id = (select auth.uid()) and public.is_pro((select auth.uid())));

-- 200 live templates per account; rev and updated_at are set by the server.
create function public.templates_before_write() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    if (select count(*) from public.templates t where t.user_id = new.user_id and t.deleted_at is null) >= 200 then
      raise exception 'template limit reached (200)' using errcode = 'check_violation';
    end if;
    new.rev := 1;
  else
    if new.user_id <> old.user_id or new.id <> old.id then
      raise exception 'id and owner cannot change' using errcode = 'check_violation';
    end if;
    new.rev := old.rev + 1;
  end if;
  new.updated_at := now();
  return new;
end $$;
create trigger templates_before_write before insert or update on public.templates
  for each row execute function public.templates_before_write();

-- T4: 45 days after Pro ends, templates are deleted; soft-deleted rows too. Daily (pg_cron).
create function public.delete_expired_templates() returns int
language sql security definer set search_path = '' as $$
  with gone as (
    delete from public.templates t
    where public.pro_ended_at(t.user_id) < now() - interval '45 days'
       or (t.deleted_at is not null and t.deleted_at < now() - interval '45 days')
    returning 1)
  select count(*)::int from gone;
$$;
revoke execute on function public.delete_expired_templates() from public, anon, authenticated;

-- ---------------------------------------------------------------- rate limits
-- Fixed-window counters for the Edge Functions (§8). Service role only.
create table public.rate_buckets (
  key          text not null,
  window_start timestamptz not null,
  count        int not null default 0,
  primary key (key, window_start)
);
alter table public.rate_buckets enable row level security; -- no policies: no client access

-- Takes one token; true while under the limit.
create function public.take_rate_token(bucket text, max_count int, window_seconds int) returns boolean
language plpgsql security definer set search_path = '' as $$
declare
  ws timestamptz := to_timestamp(floor(extract(epoch from now()) / window_seconds) * window_seconds);
  n int;
begin
  insert into public.rate_buckets as b (key, window_start, count) values (bucket, ws, 1)
  on conflict (key, window_start) do update set count = b.count + 1
  returning b.count into n;
  return n <= max_count;
end $$;
revoke execute on function public.take_rate_token(text, int, int) from public, anon, authenticated;

create function public.delete_old_rate_buckets() returns int
language sql security definer set search_path = '' as $$
  with gone as (delete from public.rate_buckets where window_start < now() - interval '2 days' returning 1)
  select count(*)::int from gone;
$$;
revoke execute on function public.delete_old_rate_buckets() from public, anon, authenticated;

-- ---------------------------------------------------------------- keepalive
-- One real query for the GitHub Actions keepalive (§10), callable with the anon key.
create function public.keepalive() returns int
language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.templates where false;
$$;
revoke execute on function public.keepalive() from public;
grant execute on function public.keepalive() to anon, authenticated;

-- Supabase grants new functions to anon/authenticated by default; lock the helpers down.
revoke execute on function public.pro_ended_at(uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------- schedules
create extension if not exists pg_cron with schema pg_catalog;
select cron.schedule('delete-expired-templates', '17 3 * * *', 'select public.delete_expired_templates()');
select cron.schedule('delete-old-rate-buckets', '27 3 * * *', 'select public.delete_old_rate_buckets()');
