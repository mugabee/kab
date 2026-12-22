-- KAB — everyone's phone number on their profile, without SMS (pgTAP). Run with: supabase test db
-- People type their number once; only they and admins see it; admins see it on reports
-- and SOS alerts; deleting the account erases it; sign-in hides phone codes while SMS is off.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(16);

-- Fay and Gus signed up by email; Hal is an admin (phone confirmed by SMS).
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000f1', 'fay@example.test'),
  ('00000000-0000-0000-0000-0000000000f2', 'gus@example.test');
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000f3', '250780000601');
update public.profiles set first_name = 'Fay' where id = '00000000-0000-0000-0000-0000000000f1';
update public.profiles set first_name = 'Gus' where id = '00000000-0000-0000-0000-0000000000f2';
update public.profiles set first_name = 'Hal', is_admin = true where id = '00000000-0000-0000-0000-0000000000f3';

create function pg_temp.as_user(u text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', u), true);
$$;

-- Signed out, the app can ask whether SMS codes are on (no: admin calls for now).
set local role anon;
select is(public.sms_codes_on(), false, 'signed out, the app learns that SMS codes are off');
reset role;

-- Fay types her number. A wrong one is refused.
select pg_temp.as_user('f1');
set local role authenticated;
select throws_ok(
  $$ update public.profiles set contact_phone = '0788123456' where id = auth.uid() $$,
  '23514', null, 'a number must be in the form +2507xxxxxxxx');
select throws_ok(
  $$ update public.profiles set contact_phone = '+250255123456' where id = auth.uid() $$,
  '23514', null, 'a landline is refused');
select lives_ok(
  $$ update public.profiles set contact_phone = '+250788600001' where id = auth.uid() $$,
  'she saves her mobile number');
select is((select contact_phone from public.profiles where id = auth.uid()), '+250788600001',
  'she sees her own number');

-- Gus can't see or change Fay's number.
select pg_temp.as_user('f2');
select is((select count(*)::int from public.profiles where id = '00000000-0000-0000-0000-0000000000f1'), 0,
  'another user can''t read her profile row');
update public.profiles set contact_phone = '+250788999999' where id = '00000000-0000-0000-0000-0000000000f1';
select pg_temp.as_user('f1');
select is((select contact_phone from public.profiles where id = auth.uid()), '+250788600001',
  'another user can''t change her number');
select hasnt_column('public', 'public_profiles', 'contact_phone',
  'the public profile view has no phone number');
select ok(not exists (select 1 from public.person_profile('00000000-0000-0000-0000-0000000000f1') x where x::text like '%250788600001%'),
  'her person page shows no phone number');

-- Gus saves his number too, then reports Fay; admins see both numbers.
select pg_temp.as_user('f2');
update public.profiles set contact_phone = '+250788600002' where id = auth.uid();
reset role;
insert into public.reports (reporter_id, reported_id, reason)
values ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000f1', 'other');
insert into public.sos_alerts (user_id) values ('00000000-0000-0000-0000-0000000000f1');

select pg_temp.as_user('f3');
set local role authenticated;
select is((select reported_phone from public.open_reports() where reported_id = '00000000-0000-0000-0000-0000000000f1'),
  '+250788600001', 'admins see the reported person''s number');
select is((select reporter_phone from public.open_reports() where reported_id = '00000000-0000-0000-0000-0000000000f1'),
  '+250788600002', 'admins see the reporter''s number');
select is((select phone from public.open_sos_alerts() where first_name = 'Fay'), '+250788600001',
  'the SOS list shows the typed number for someone without an SMS-confirmed phone');
select is((select contact_phone from public.profiles where id = '00000000-0000-0000-0000-0000000000f1'),
  '+250788600001', 'admins can read profile numbers');

-- Riders get nothing from the admin lists.
select pg_temp.as_user('f2');
select is((select count(*)::int from public.open_reports()), 0, 'non-admins get no reports or numbers');

-- Deleting her account erases her number.
select pg_temp.as_user('f1');
select lives_ok($$ select public.delete_my_account() $$, 'she deletes her account');
reset role;
select is((select contact_phone from public.profiles where id = '00000000-0000-0000-0000-0000000000f1'), null,
  'her number is erased');

select * from finish();
rollback;
