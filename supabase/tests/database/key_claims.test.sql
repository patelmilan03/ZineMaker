-- pgTAP: friend-key claims by accounts.
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000c1', 'c1@example.test'),
  ('00000000-0000-0000-0000-0000000000c2', 'c2@example.test'),
  ('00000000-0000-0000-0000-0000000000c3', 'c3@example.test');

select is(public.pro_source('00000000-0000-0000-0000-0000000000c1'), null, 'no Pro before claiming');
select is(public.claim_friend_key('00000000-0000-0000-0000-0000000000c1', '0123456789'), 'ok', 'first account claims the key');
select is(public.claim_friend_key('00000000-0000-0000-0000-0000000000c1', '0123456789'), 'ok', 'claiming again is fine');
select is(public.claim_friend_key('00000000-0000-0000-0000-0000000000c2', '0123456789'), 'ok', 'second account claims it');
select is(public.claim_friend_key('00000000-0000-0000-0000-0000000000c3', '0123456789'), 'key-full', 'a third account is refused');
select ok(public.is_pro('00000000-0000-0000-0000-0000000000c1') and public.pro_source('00000000-0000-0000-0000-0000000000c1') = 'key',
  'a claim gives Pro from the key');

set local role authenticated;
select throws_ok($$ select public.claim_friend_key('00000000-0000-0000-0000-0000000000c3', '0123456789') $$,
  '42501', null, 'clients cannot claim directly');

select * from finish();
rollback;
