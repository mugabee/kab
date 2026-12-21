-- KAB — email sign-in tests (pgTAP). Run with: supabase test db
-- People may sign up with an email only. Riders need nothing more; drivers must add a
-- phone number before applying; the admins' SOS list shows the email when there's no phone.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(7);
-- These tests are about the SMS rule (driver_phone_check = 'sms'); driver_phone_check_test.sql covers 'admin_call'.
update public.settings set driver_phone_check = 'sms';

-- Mia signed up by email only; Noah by phone; Ola is an admin.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000c7', 'mia@example.test');
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000c8', '250780000301'),
  ('00000000-0000-0000-0000-0000000000c9', '250780000302');
update public.profiles set first_name = 'Mia' where id = '00000000-0000-0000-0000-0000000000c7';
update public.profiles set first_name = 'Noah' where id = '00000000-0000-0000-0000-0000000000c8';
update public.profiles set first_name = 'Ola', is_admin = true where id = '00000000-0000-0000-0000-0000000000c9';

select is((select count(*)::int from public.profiles where id = '00000000-0000-0000-0000-0000000000c7'), 1,
  'an email-only sign-up gets a profile like a phone sign-up');

create function pg_temp.as_user(u text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', u), true);
$$;

-- Mia (email only) can't apply to drive.
select pg_temp.as_user('c7');
set local role authenticated;
select is(public.my_phone_confirmed(), false, 'an email-only account has no phone');
select throws_ok(
  $$ select public.submit_driver_application('RW-777777',
       '00000000-0000-0000-0000-0000000000c7/national_id.jpg',
       '00000000-0000-0000-0000-0000000000c7/licence.jpg',
       'RAC777C', 'Toyota Vitz', 'Blue', 3,
       '00000000-0000-0000-0000-0000000000c7/registration.jpg') $$,
  'KB002', 'Add a phone number to your account before applying to drive',
  'drivers need a phone number on their account');
reset role;

-- Once she has added (and confirmed) a phone, she can.
update auth.users set phone = '250780000303' where id = '00000000-0000-0000-0000-0000000000c7';
select pg_temp.as_user('c7');
set local role authenticated;
select is(public.my_phone_confirmed(), true, 'a confirmed phone counts');
select lives_ok(
  $$ select public.submit_driver_application('RW-777777',
       '00000000-0000-0000-0000-0000000000c7/national_id.jpg',
       '00000000-0000-0000-0000-0000000000c7/licence.jpg',
       'RAC777C', 'Toyota Vitz', 'Blue', 3,
       '00000000-0000-0000-0000-0000000000c7/registration.jpg') $$,
  'with a phone number she can apply');
reset role;

-- SOS list: the phone when there is one, otherwise the email.
update auth.users set phone = null where id = '00000000-0000-0000-0000-0000000000c7';
insert into public.sos_alerts (user_id, created_at) values
  ('00000000-0000-0000-0000-0000000000c7', now() - interval '1 minute'),
  ('00000000-0000-0000-0000-0000000000c8', now());
select pg_temp.as_user('c9');
set local role authenticated;
select is((select phone from public.open_sos_alerts() where first_name = 'Mia'), 'mia@example.test',
  'admins see the email of someone with no phone');
select is((select phone from public.open_sos_alerts() where first_name = 'Noah'), '250780000301',
  'and the phone when there is one');
reset role;

select * from finish();
rollback;
