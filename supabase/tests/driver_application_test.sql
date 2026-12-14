-- KAB — "Become a driver" tests (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(21);

-- Eve and Finn want to drive; Gil is an admin (ids chosen not to clash with other test files)
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000e1', '+250780000201'),
  ('00000000-0000-0000-0000-0000000000f1', '+250780000202'),
  ('00000000-0000-0000-0000-0000000000a1', '+250780000203');
update public.profiles set first_name = 'Eve'  where id = '00000000-0000-0000-0000-0000000000e1';
update public.profiles set first_name = 'Finn' where id = '00000000-0000-0000-0000-0000000000f1';
update public.profiles set first_name = 'Gil', is_admin = true where id = '00000000-0000-0000-0000-0000000000a1';

-- Eve applies --------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', true);
set local role authenticated;

select lives_ok(
  $$ select public.submit_driver_application('RW-123456',
       '00000000-0000-0000-0000-0000000000e1/national_id.jpg',
       '00000000-0000-0000-0000-0000000000e1/licence.jpg',
       'rab 123 c', 'Toyota Corolla', 'White', 4,
       '00000000-0000-0000-0000-0000000000e1/registration.jpg') $$,
  'a user can send a driver application with their car');

select is((select status::text from public.drivers), 'pending', 'a new application is pending');
select is((select plate from public.vehicles), 'RAB123C', 'the plate is saved in capitals without spaces');
select is((select count(*)::int from public.vehicles), 1, 'the car is saved with the application');

select throws_ok(
  $$ select public.submit_driver_application('RW-123456',
       '00000000-0000-0000-0000-0000000000f1/national_id.jpg',
       '00000000-0000-0000-0000-0000000000e1/licence.jpg',
       'RAB123C', 'Toyota Corolla', 'White', 4,
       '00000000-0000-0000-0000-0000000000e1/registration.jpg') $$,
  '23514', null, 'documents must be in your own folder');

select throws_ok(
  $$ select public.submit_driver_application('RW-123456',
       '00000000-0000-0000-0000-0000000000e1/national_id.jpg',
       '00000000-0000-0000-0000-0000000000e1/licence.jpg',
       'RAB123C', 'Toyota Corolla', 'White', 4, null) $$,
  '23502', null, 'all three document photos are required');

select throws_ok(
  $$ update public.drivers set status = 'approved' $$,
  '42501', null, 'a driver cannot approve themselves');
reset role;

-- Finn tries the same plate --------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', true);
set local role authenticated;
select throws_ok(
  $$ select public.submit_driver_application('RW-999',
       '00000000-0000-0000-0000-0000000000f1/national_id.jpg',
       '00000000-0000-0000-0000-0000000000f1/licence.jpg',
       'RAB 123C', 'Honda Fit', 'Blue', 3,
       '00000000-0000-0000-0000-0000000000f1/registration.jpg') $$,
  '23505', null, 'a plate cannot be registered twice');
select is((select count(*)::int from public.drivers), 0,
          'nothing is saved when the car is refused (all or nothing)');
reset role;

-- Admin rejects, Eve sends again ---------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;
select public.approve_driver('00000000-0000-0000-0000-0000000000e1', false, 'Licence photo is blurry');
reset role;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', true);
set local role authenticated;
select is((select rejection_reason from public.drivers), 'Licence photo is blurry',
          'the driver can read why they were rejected');

-- Same file names (a new photo replaces the old file), so only the submit tells us.
select public.submit_driver_application('RW-123456',
       '00000000-0000-0000-0000-0000000000e1/national_id.jpg',
       '00000000-0000-0000-0000-0000000000e1/licence.jpg',
       'RAB123C', 'Toyota Corolla', 'White', 4,
       '00000000-0000-0000-0000-0000000000e1/registration.jpg');
select is((select status::text || '/' || coalesce(rejection_reason, 'no reason') from public.drivers),
          'pending/no reason', 'sending again puts it back in review and clears the old reason');
select is((select count(*)::int from public.vehicles), 1, 'sending again updates the car, not a second one');
reset role;

-- Admin approves, Eve changes her car ----------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;
select public.approve_driver('00000000-0000-0000-0000-0000000000e1', true);
reset role;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', true);
set local role authenticated;
select ok(public.is_approved_driver(), 'the approved driver can drive');

update public.vehicles set colour = 'White';   -- no real change
select ok(public.is_approved_driver(), 'saving the car without changes keeps the approval');

update public.vehicles set passenger_seats = 6;
select is((select status::text from public.drivers), 'pending',
          'changing the car sends the driver back to review');

select throws_ok(
  $$ update public.vehicles set registration_doc_path = '00000000-0000-0000-0000-0000000000f1/registration.jpg' $$,
  '23514', null, 'a car document must be in the driver''s own folder');
reset role;

-- An admin applies to drive: another admin must review it -----------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;
select public.submit_driver_application('RW-999999',
  '00000000-0000-0000-0000-0000000000a1/national_id.jpg',
  '00000000-0000-0000-0000-0000000000a1/licence.jpg',
  'RAC 999 A', 'Nissan Note', 'Red', 4,
  '00000000-0000-0000-0000-0000000000a1/registration.jpg');
select throws_ok($$ select public.approve_driver('00000000-0000-0000-0000-0000000000a1', true) $$,
                 '42501', null, 'an admin cannot approve their own application');
select throws_ok($$ select public.approve_driver('00000000-0000-0000-0000-0000000000a1', false, 'test') $$,
                 '42501', null, 'an admin cannot reject their own application');
select is((select status::text from public.drivers where user_id = auth.uid()), 'pending',
          'the admin''s own application stays pending');
reset role;

select ok(not has_function_privilege('anon', 'public.approve_driver(uuid,boolean,text)', 'execute'),
          'visitors who are not signed in cannot call approve_driver');
select ok(not has_function_privilege('anon', 'public.set_user_suspended(uuid,boolean)', 'execute'),
          'visitors who are not signed in cannot call set_user_suspended');

select * from finish();
rollback;
