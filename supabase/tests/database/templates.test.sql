-- pgTAP tests for the M8 schema. Run with `supabase test db` (see supabase/README.md).
begin;
create extension if not exists pgtap with schema extensions;
select plan(19);

-- Two users: alice has Pro (friend key), bob never had it.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'alice@example.test'),
  ('00000000-0000-0000-0000-00000000000b', 'bob@example.test');
insert into public.pro_grants (user_id, source, until)
  values ('00000000-0000-0000-0000-00000000000a', 'friend_key', now() + interval '30 days');

-- A minimal valid body for id/name, built by a helper for the tests.
create function pg_temp.body(tid text, tname text, pages int default 8, extra jsonb default '{}') returns jsonb
language sql as $$
  select jsonb_build_object(
    'kind', 'zinemaker.template', 'formatVersion', 1, 'id', tid, 'name', tname, 'keepText', false,
    'zine', jsonb_build_object('format', 'booklet', 'pageCount', 8, 'paper', 'a4', 'layout', 'photo-left',
      'pages', (select jsonb_agg(jsonb_build_object('photo', null)) from generate_series(1, pages)))) || extra;
$$;
grant execute on function pg_temp.body(text, text, int, jsonb) to authenticated;

create function pg_temp.login(uid uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;
grant execute on function pg_temp.login(uuid) to authenticated;

-- ---------------------------------------------------------------- as alice (Pro)
set local role authenticated;
select pg_temp.login('00000000-0000-0000-0000-00000000000a');

select lives_ok($$ insert into public.templates (id, name, body) values ('t_alice01', 'Summer', pg_temp.body('t_alice01', 'Summer')) $$,
  'a Pro user can save a template');
select is((select user_id::text from public.templates where id = 't_alice01'), '00000000-0000-0000-0000-00000000000a',
  'user_id defaults to the signed-in user');
select lives_ok($$ update public.templates set name = 'Summer 2', body = pg_temp.body('t_alice01', 'Summer 2') where id = 't_alice01' $$,
  'the owner can update it');
select is((select rev from public.templates where id = 't_alice01'), 2, 'rev goes up on update');
select throws_ok($$ insert into public.templates (id, user_id, name, body) values ('t_alice02', '00000000-0000-0000-0000-00000000000b', 'X', pg_temp.body('t_alice02', 'X')) $$,
  '42501', null, 'cannot save a template for someone else');
select throws_ok($$ insert into public.templates (id, name, body) values ('t_alice03', 'Bad', pg_temp.body('t_alice03', 'Bad', 6)) $$,
  '23514', null, 'pages must match pageCount');
select throws_ok($$ insert into public.templates (id, name, body) values ('t_alice04', 'Img', pg_temp.body('t_alice04', 'Img', 8, '{"thumb":"data:image/png;base64,AAAA"}')) $$,
  '23514', null, 'no image data');
select throws_ok($$ insert into public.templates (id, name, body) values ('t_alice05', 'Other', pg_temp.body('t_alice99', 'Other')) $$,
  '23514', null, 'body id must match the row id');
select throws_ok($$ insert into public.templates (id, name, body) values ('zine1234', 'Id', pg_temp.body('zine1234', 'Id')) $$,
  '23514', null, 'id must look like t_…');
select throws_ok(format($$ insert into public.templates (id, name, body) values ('t_alice06', 'Big', pg_temp.body('t_alice06', 'Big', 8, jsonb_build_object('pad', %L))) $$, repeat('x', 70000)),
  '23514', null, 'body is at most 64 KB');

-- ---------------------------------------------------------------- as bob (not Pro)
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select is((select count(*)::int from public.templates), 0, 'bob cannot see alice''s templates');
select throws_ok($$ insert into public.templates (id, name, body) values ('t_bob0001', 'Mine', pg_temp.body('t_bob0001', 'Mine')) $$,
  '42501', null, 'a free user cannot save templates');
update public.templates set name = 'hacked' where id = 't_alice01'; -- silently matches no rows under RLS
select throws_ok($$ select public.take_rate_token('x', 1, 60) $$, '42501', null, 'clients cannot use the rate limiter');
select is(public.keepalive(), 0, 'keepalive works for signed-in users');

-- ---------------------------------------------------------------- as the server
reset role;
select is((select name from public.templates where id = 't_alice01'), 'Summer 2', 'bob could not change alice''s template');

-- 200-template limit (counted as the server, which bypasses RLS).
insert into public.templates (id, user_id, name, body)
  select 't_fill' || lpad(i::text, 4, '0'), '00000000-0000-0000-0000-00000000000a', 'F' || i, pg_temp.body('t_fill' || lpad(i::text, 4, '0'), 'F' || i)
  from generate_series(1, 199) i;
select throws_ok($$ insert into public.templates (id, user_id, name, body) values ('t_over0001', '00000000-0000-0000-0000-00000000000a', 'Over', pg_temp.body('t_over0001', 'Over')) $$,
  '23514', 'template limit reached (200)', 'at most 200 templates per account');

-- Rate limiter: 2 per window.
select is(array[public.take_rate_token('test:1', 2, 3600), public.take_rate_token('test:1', 2, 3600), public.take_rate_token('test:1', 2, 3600)],
  array[true, true, false], 'rate limiter allows max_count per window');

-- 45-day clean-up: Pro ended 46 days ago removes everything; account deletion cascades too.
update public.pro_grants set until = now() - interval '46 days';
select public.delete_expired_templates();
select is((select count(*)::int from public.templates), 0, 'templates deleted 45 days after Pro ends');

delete from auth.users where id = '00000000-0000-0000-0000-00000000000a';
select is((select count(*)::int from public.pro_grants), 0, 'deleting the account removes its data');

select * from finish();
rollback;
