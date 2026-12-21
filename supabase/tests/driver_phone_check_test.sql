-- KAB — drivers' phone numbers checked by an admin's call (pgTAP). Run with: supabase test db
-- With driver_phone_check = 'admin_call', a driver types a number in the application, an admin
-- calls it and marks it checked, and only then can approve. Riders never see the number.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(22);

-- Eva signed up by email (no phone on her account); Rob is a rider; Ada and Ben are admins;
-- Kim signed up by phone (confirmed by SMS).
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000e1', 'eva@example.test'),
  ('00000000-0000-0000-0000-0000000000e2', 'rob@example.test');
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000e3', '250780000501'),
  ('00000000-0000-0000-0000-0000000000e4', '250780000502'),
  ('00000000-0000-0000-0000-0000000000e5', '250780000503');
update public.profiles set first_name = 'Eva' where id = '00000000-0000-0000-0000-0000000000e1';
update public.profiles set first_name = 'Rob' where id = '00000000-0000-0000-0000-0000000000e2';
update public.profiles set first_name = 'Ada', is_admin = true where id = '00000000-0000-0000-0000-0000000000e3';
update public.profiles set first_name = 'Ben', is_admin = true where id = '00000000-0000-0000-0000-0000000000e4';
update public.profiles set first_name = 'Kim' where id = '00000000-0000-0000-0000-0000000000e5';

create function pg_temp.as_user(u text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', u), true);
$$;

select is((select driver_phone_check from public.settings), 'admin_call',
  'phone checks start with an admin''s call (SMS not live yet)');

-- Eva applies. Without a number she can't; a wrong number is refused; a Rwandan mobile works.
select pg_temp.as_user('e1');
set local role authenticated;
select throws_ok(
  $$ select public.submit_driver_application('RW-500001',
       '00000000-0000-0000-0000-0000000000e1/national_id.jpg',
       '00000000-0000-0000-0000-0000000000e1/licence.jpg',
       'RAE501E', 'Toyota Vitz', 'Blue', 3,
       '00000000-0000-0000-0000-0000000000e1/registration.jpg') $$,
  'KB002', 'Add a phone number for KAB to call before applying to drive',
  'without a phone she must give a number to call');
select throws_ok(
  $$ select public.submit_driver_application('RW-500001',
       '00000000-0000-0000-0000-0000000000e1/national_id.jpg',
       '00000000-0000-0000-0000-0000000000e1/licence.jpg',
       'RAE501E', 'Toyota Vitz', 'Blue', 3,
       '00000000-0000-0000-0000-0000000000e1/registration.jpg',
       'petrol', null, '0788123456') $$,
  '23514', 'Enter a Rwandan mobile number (+2507xxxxxxxx)',
  'the number must be +2507xxxxxxxx');
select lives_ok(
  $$ select public.submit_driver_application('RW-500001',
       '00000000-0000-0000-0000-0000000000e1/national_id.jpg',
       '00000000-0000-0000-0000-0000000000e1/licence.jpg',
       'RAE501E', 'Toyota Vitz', 'Blue', 3,
       '00000000-0000-0000-0000-0000000000e1/registration.jpg',
       'petrol', null, '+250788123456') $$,
  'with a number to call she can apply without an SMS code');
select is((select contact_phone from public.drivers where user_id = auth.uid()), '+250788123456',
  'she sees the number she gave');
select throws_ok(
  $$ update public.drivers set phone_checked_at = now() where user_id = auth.uid() $$,
  '42501', null, 'she can''t mark her own number checked');
reset role;

-- Rob, a rider, can't see her number (or her application).
select pg_temp.as_user('e2');
set local role authenticated;
select is((select count(*)::int from public.drivers where contact_phone is not null), 0,
  'other users never see a driver''s number');
select throws_ok($$ select public.mark_driver_phone_checked('00000000-0000-0000-0000-0000000000e1') $$,
  '42501', null, 'only admins can mark a number checked');
select throws_ok($$ select public.drivers_with_sms_phone() $$, '42501', null,
  'only admins can ask who confirmed a phone by SMS');
reset role;

-- Ada, an admin, sees the number but can't approve before calling.
select pg_temp.as_user('e3');
set local role authenticated;
select is((select contact_phone from public.drivers where user_id = '00000000-0000-0000-0000-0000000000e1'),
  '+250788123456', 'admins see the number to call');
select throws_ok($$ select public.approve_driver('00000000-0000-0000-0000-0000000000e1', true) $$,
  'KB004', 'Call the driver to check their phone number before approving',
  'approving waits for the phone check');
select lives_ok($$ select public.approve_driver('00000000-0000-0000-0000-0000000000e1', false, 'Blurry licence') $$,
  'rejecting doesn''t need the phone check');
select lives_ok($$ select public.mark_driver_phone_checked('00000000-0000-0000-0000-0000000000e1') $$,
  'after calling, she marks the number checked');
select is((select phone_checked_by from public.drivers where user_id = '00000000-0000-0000-0000-0000000000e1'),
  '00000000-0000-0000-0000-0000000000e3'::uuid, 'the check records which admin called');
select lives_ok($$ select public.approve_driver('00000000-0000-0000-0000-0000000000e1', true) $$,
  'then she can approve');
reset role;

-- Eva changes her number: it must be checked again, and she goes back to review.
select pg_temp.as_user('e1');
set local role authenticated;
update public.drivers set contact_phone = '+250722000111' where user_id = auth.uid();
reset role;
select is((select phone_checked_at from public.drivers where user_id = '00000000-0000-0000-0000-0000000000e1'),
  null, 'a new number clears the check');
select is((select status::text from public.drivers where user_id = '00000000-0000-0000-0000-0000000000e1'),
  'pending', 'and an approved driver goes back to review');

-- Admins can't check their own number.
update auth.users set phone = null where id = '00000000-0000-0000-0000-0000000000e4';
insert into public.drivers (user_id, licence_number, contact_phone)
  values ('00000000-0000-0000-0000-0000000000e4', 'RW-500004', '+250788000444');
select pg_temp.as_user('e4');
set local role authenticated;
select throws_ok($$ select public.mark_driver_phone_checked('00000000-0000-0000-0000-0000000000e4') $$,
  '42501', null, 'admins can''t check their own number');
reset role;

-- A driver whose phone was confirmed by SMS needs no call.
insert into public.drivers (user_id, licence_number)
  values ('00000000-0000-0000-0000-0000000000e5', 'RW-500005');
select pg_temp.as_user('e3');
set local role authenticated;
select is((select array_agg(x) from public.drivers_with_sms_phone() x),
  array['00000000-0000-0000-0000-0000000000e5'::uuid], 'admins see who confirmed a phone by SMS (not the number)');
select lives_ok($$ select public.approve_driver('00000000-0000-0000-0000-0000000000e5', true) $$,
  'a phone confirmed by SMS counts as checked');
reset role;

-- In 'sms' mode a typed number is not enough: the account's phone must be confirmed.
update public.settings set driver_phone_check = 'sms';
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000e6', 'zoe@example.test');
select pg_temp.as_user('e6');
set local role authenticated;
select throws_ok(
  $$ select public.submit_driver_application('RW-500006',
       '00000000-0000-0000-0000-0000000000e6/national_id.jpg',
       '00000000-0000-0000-0000-0000000000e6/licence.jpg',
       'RAE506E', 'Toyota Vitz', 'Blue', 3,
       '00000000-0000-0000-0000-0000000000e6/registration.jpg',
       'petrol', null, '+250788000666') $$,
  'KB002', 'Add a phone number to your account before applying to drive',
  'with SMS on, the account phone must be confirmed by SMS');
reset role;

-- Deleting her account forgets Eva's number.
update public.profiles set deleted_at = now() where id = '00000000-0000-0000-0000-0000000000e1';
select is((select contact_phone from public.drivers where user_id = '00000000-0000-0000-0000-0000000000e1'),
  null, 'a deleted account''s number is erased');

select * from finish();
rollback;
