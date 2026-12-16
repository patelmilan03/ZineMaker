-- pgTAP: function permissions and indexes from 20261201000200_hardening.sql.
begin;
create extension if not exists pgtap with schema extensions;
select plan(12);

select ok(not has_function_privilege('anon', 'public.is_pro(uuid)', 'execute'), 'anon cannot execute is_pro');
select ok(not has_function_privilege('authenticated', 'public.is_pro(uuid)', 'execute'), 'signed-in users cannot ask whether another user is Pro');
select ok(has_function_privilege('authenticated', 'public.is_pro_self()', 'execute'), 'signed-in users can execute is_pro_self (RLS needs it)');
select ok(not has_function_privilege('anon', 'public.is_pro_self()', 'execute'), 'anon cannot execute is_pro_self');
select ok(not has_function_privilege('authenticated', 'public.keepalive()', 'execute'), 'signed-in users cannot call keepalive');
select ok(to_regprocedure('public.rls_auto_enable()') is null
          or (not has_function_privilege('anon', 'public.rls_auto_enable()', 'execute')
              and not has_function_privilege('authenticated', 'public.rls_auto_enable()', 'execute')),
          'rls_auto_enable is not callable through the API');
select ok(not has_function_privilege('anon', 'public.templates_before_write()', 'execute'), 'anon cannot execute templates_before_write');
select ok(not has_function_privilege('authenticated', 'public.templates_before_write()', 'execute'), 'signed-in users cannot execute templates_before_write');
select ok(has_function_privilege('anon', 'public.keepalive()', 'execute'), 'keepalive stays callable with the anon key');
select has_index('public', 'key_claims', 'key_claims_user_id_idx', 'key_claims has an index on user_id');

-- The trigger still fires for a Pro user's insert through RLS.
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000d1', 'd1@example.test');
insert into public.pro_grants (user_id, source, until) values ('00000000-0000-0000-0000-0000000000d1', 'manual', now() + interval '1 day');
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}', true);
select lives_ok($$
  insert into public.templates (id, name, body) values ('t_hard01', 'H', jsonb_build_object(
    'kind', 'zinemaker.template', 'formatVersion', 1, 'id', 't_hard01', 'name', 'H', 'keepText', false,
    'zine', jsonb_build_object('pageCount', 8, 'pages', (select jsonb_agg('{}'::jsonb) from generate_series(1, 8)))))
$$, 'a Pro user can still save a template');
select is((select rev from public.templates where id = 't_hard01'), 1, 'the write trigger still ran');

select * from finish();
rollback;
