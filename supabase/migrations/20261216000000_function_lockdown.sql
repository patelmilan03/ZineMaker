-- Launch security pass (issue #128), from the Supabase security advisor run on 2026-12-14.
--
-- 1. is_pro(uuid): any signed-in user could call it through /rest/v1/rpc/is_pro
--    with someone else's user id and learn whether that account has Pro. The
--    templates policies only ever ask about the caller, so they now use
--    is_pro_self(), which takes no argument and reads auth.uid().
-- 2. rls_auto_enable(): created by the Supabase dashboard, not by our migrations.
--    It is a trigger helper; nobody needs to call it through the API.
-- 3. keepalive(): stays callable by anon (the GitHub Actions keepalive uses the
--    anon key) but signed-in users have no use for it. It only counts zero rows.

create function public.is_pro_self() returns boolean
language sql stable security definer set search_path = '' as $$
  select public.is_pro((select auth.uid()));
$$;
revoke execute on function public.is_pro_self() from public, anon;
grant execute on function public.is_pro_self() to authenticated;

drop policy "owner inserts while pro" on public.templates;
create policy "owner inserts while pro" on public.templates for insert to authenticated
  with check (user_id = (select auth.uid()) and public.is_pro_self());

drop policy "owner updates while pro" on public.templates;
create policy "owner updates while pro" on public.templates for update to authenticated
  using (user_id = (select auth.uid()) and public.is_pro_self())
  with check (user_id = (select auth.uid()));

drop policy "owner deletes while pro" on public.templates;
create policy "owner deletes while pro" on public.templates for delete to authenticated
  using (user_id = (select auth.uid()) and public.is_pro_self());

revoke execute on function public.is_pro(uuid) from public, anon, authenticated;

do $$
begin
  if to_regprocedure('public.rls_auto_enable()') is not null then
    execute 'revoke execute on function public.rls_auto_enable() from public, anon, authenticated';
  end if;
end $$;

revoke execute on function public.keepalive() from authenticated;
