-- pgTAP: two Pro users must never see or change each other's data (issue #129).
-- Run with `supabase test db`.
begin;
create extension if not exists pgtap with schema extensions;
select plan(16);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000e1', 'erin@example.test'),
  ('00000000-0000-0000-0000-0000000000e2', 'finn@example.test');
insert into public.pro_grants (user_id, source, until) values
  ('00000000-0000-0000-0000-0000000000e1', 'friend_key', now() + interval '30 days'),
  ('00000000-0000-0000-0000-0000000000e2', 'friend_key', now() + interval '30 days');
-- Server-only rows that no signed-in user may ever see.
insert into public.rate_buckets (key, window_start, count) values ('cross-user-test', now(), 1);

create function pg_temp.body(tid text, tname text) returns jsonb language sql as $$
  select jsonb_build_object(
    'kind', 'zinemaker.template', 'formatVersion', 1, 'id', tid, 'name', tname, 'keepText', false,
    'zine', jsonb_build_object('format', 'booklet', 'pageCount', 8, 'paper', 'a4', 'layout', 'photo-left',
      'pages', (select jsonb_agg(jsonb_build_object('photo', null)) from generate_series(1, 8))));
$$;
grant execute on function pg_temp.body(text, text) to anon, authenticated;
create function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;
grant execute on function pg_temp.login(uuid) to anon, authenticated;

-- ------------------------------------------------------------ Erin saves a template
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-0000000000e1');
insert into public.templates (id, name, body) values ('t_erin001', 'Erin', pg_temp.body('t_erin001', 'Erin'));
select is((select count(*)::int from public.pro_grants), 1, 'Erin sees only her own Pro grant');
select is((select user_id::text from public.pro_grants), '00000000-0000-0000-0000-0000000000e1', 'and it is hers');

-- ------------------------------------------------------------ Finn (also Pro) tries to reach it
select pg_temp.login('00000000-0000-0000-0000-0000000000e2');
select is((select count(*)::int from public.templates), 0, 'Finn cannot read Erin''s templates');
select is((select count(*)::int from public.pro_grants where user_id = '00000000-0000-0000-0000-0000000000e1'), 0, 'Finn cannot read Erin''s Pro grant');
update public.templates set name = 'hacked' where id = 't_erin001';
delete from public.templates where id = 't_erin001';
select throws_ok($$ insert into public.templates (id, user_id, name, body) values ('t_finn001', '00000000-0000-0000-0000-0000000000e1', 'Plant', pg_temp.body('t_finn001', 'Plant')) $$,
  '42501', null, 'Finn cannot plant a template under Erin''s id');
select throws_ok($$ insert into public.templates (id, name, body) values ('t_erin001', 'Clash', pg_temp.body('t_erin001', 'Clash')) $$,
  '23505', null, 'Finn cannot overwrite Erin''s template by reusing its id');
select throws_ok($$ select public.is_pro('00000000-0000-0000-0000-0000000000e1') $$, '42501', null, 'Finn cannot ask whether Erin is Pro');
select is(public.is_pro_self(), true, 'Finn can ask about himself');
select is((select count(*)::int from public.rate_buckets), 0, 'rate buckets are invisible to signed-in users');
select throws_ok($$ select public.claim_friend_key('00000000-0000-0000-0000-0000000000e2', 'x', 2) $$, '42501', null, 'Finn cannot call the key claim function');
select throws_ok($$ insert into public.pro_grants (user_id, source, until) values ('00000000-0000-0000-0000-0000000000e2', 'manual', now() + interval '999 days') $$,
  '42501', null, 'Finn cannot grant himself Pro');

-- ------------------------------------------------------------ signed-out visitors
reset role;
set local role anon;
select is((select count(*)::int from public.templates), 0, 'signed-out visitors see no templates');
select is((select count(*)::int from public.pro_grants), 0, 'signed-out visitors see no Pro grants');

-- ------------------------------------------------------------ the server's view: Erin's data is untouched
reset role;
select is((select name from public.templates where id = 't_erin001'), 'Erin', 'Erin''s template was not changed by Finn');
select * from finish();
rollback;
