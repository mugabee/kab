-- KAB — Phase 1 database tests (pgTAP). Run with: supabase test db
-- Everything runs inside a transaction and is rolled back at the end.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(38);

-- Test users ----------------------------------------------------------------
-- Alice = rider, Bob = driver, Ada = admin
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-00000000000a', '+250780000001'),
  ('00000000-0000-0000-0000-00000000000b', '+250780000002'),
  ('00000000-0000-0000-0000-0000000000ad', '+250780000003');
update public.profiles set first_name = 'Alice', gender = 'female' where id = '00000000-0000-0000-0000-00000000000a';
update public.profiles set first_name = 'Bob'                       where id = '00000000-0000-0000-0000-00000000000b';
update public.profiles set first_name = 'Ada', is_admin = true      where id = '00000000-0000-0000-0000-0000000000ad';

-- Kigali test points: Kicukiro centre -> Kacyiru
create temp table pts as
select extensions.st_makepoint(30.1044, -1.9706)::extensions.geography as kicukiro,
       extensions.st_makepoint(30.0619, -1.9441)::extensions.geography as kacyiru;
grant select on pts to authenticated;

-- 1. Sign-up -------------------------------------------------------------------
-- Count only this file's test users, so people who signed in locally don't break the test.
create temp table test_users (id uuid primary key);
insert into test_users values ('00000000-0000-0000-0000-00000000000a'),
                              ('00000000-0000-0000-0000-00000000000b'),
                              ('00000000-0000-0000-0000-0000000000ad');
grant select on test_users to authenticated;

select is((select count(*)::int from public.profiles where id in (select id from test_users)), 3,
          'a profile is created for every new user');

-- 2. Pricing (as postgres) -----------------------------------------------------
select is(public.price_per_seat(3000, 1), 3000, 'one rider pays the whole trip fare');
select is(public.price_per_seat(3000, 2), 1500, 'two riders split the fare');
select is(public.price_per_seat(3000, 4), 750,  'four riders split the fare');
select is(public.price_per_seat(1000, 3), 500,  'seat price never goes below the minimum (500 RWF)');
select is(public.price_per_seat(4000, 3), 1350, 'seat price is rounded UP to the next 50 RWF (1333 -> 1350)');
select ok(public.price_per_seat(3000, 3) <= public.price_per_seat(3000, 2),
          'more riders never means a higher seat price');
select ok((select public.suggest_trip_fare(kicukiro, kacyiru) from pts) between 3000 and 4500,
          'suggested fare Kicukiro -> Kacyiru is in a sensible range');

-- 3. Profiles as Alice ---------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-00000000000a"}', true);
set local role authenticated;

select is((select count(*)::int from public.profiles), 1, 'a user sees only their own full profile');
select is((select count(*)::int from public.public_profiles where id in (select id from test_users)), 3,
          'everyone''s first name and photo are visible');
select throws_ok($$ update public.profiles set is_admin = true where id = auth.uid() $$,
                 '42501', null, 'a user cannot make themselves admin');
select lives_ok($$ update public.profiles set first_name = 'Alicia' where id = auth.uid() $$,
                'a user can change their first name');
update public.profiles set first_name = 'Hacked' where id = '00000000-0000-0000-0000-00000000000b';
select is((select first_name from public.public_profiles where id = '00000000-0000-0000-0000-00000000000b'),
          'Bob', 'a user cannot edit someone else''s profile');
select throws_ok($$ select public.approve_driver('00000000-0000-0000-0000-00000000000b', true) $$,
                 '42501', null, 'a non-admin cannot approve drivers');
update public.settings set base_fare_rwf = 1;
select isnt((select base_fare_rwf from public.settings), 1, 'a non-admin cannot change settings');
reset role;

-- 4. Bob applies as a driver ----------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-00000000000b"}', true);
set local role authenticated;

select lives_ok($$ insert into public.drivers (user_id, licence_number) values (auth.uid(), 'RW-12345') $$,
                'a user can apply to become a driver');
select is((select status::text from public.drivers where user_id = auth.uid()), 'pending',
          'a new application starts as pending');
select throws_ok($$ update public.drivers set status = 'approved' where user_id = auth.uid() $$,
                 '42501', null, 'a driver cannot approve themselves');
select lives_ok($$ insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
                   values (auth.uid(), 'RAD123A', 'Toyota Corolla', 'Silver', 4) $$,
                'a driver can register a vehicle');
select throws_ok($$ insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                                              departure_at, seats_offered, trip_fare_rwf)
                    select auth.uid(), (select id from public.vehicles where plate = 'RAD123A'),
                           kicukiro, 'Kicukiro', kacyiru, 'Kacyiru', now() + interval '1 day', 3,
                           public.suggest_trip_fare(kicukiro, kacyiru) from pts $$,
                 '42501', null, 'a pending driver cannot post rides');
reset role;

-- 5. Ada (admin) approves Bob ---------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000ad"}', true);
set local role authenticated;
select throws_ok($$ select public.approve_driver('00000000-0000-0000-0000-00000000000b', false) $$,
                 '23514', null, 'rejecting a driver needs a reason');
select lives_ok($$ select public.approve_driver('00000000-0000-0000-0000-00000000000b', true) $$,
                'an admin can approve a driver');
-- Only count this file's test users: drivers who applied locally don't break the test.
select is((select count(*)::int from public.drivers where user_id in (select id from test_users)), 1,
          'an admin sees all driver applications');
reset role;

-- 6. Bob posts rides -----------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-00000000000b"}', true);
set local role authenticated;

select lives_ok($$ insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                                             departure_at, seats_offered, trip_fare_rwf)
                   select auth.uid(), (select id from public.vehicles where plate = 'RAD123A'),
                          kicukiro, 'Kicukiro', kacyiru, 'Kacyiru', now() + interval '1 day', 3,
                          public.suggest_trip_fare(kicukiro, kacyiru) from pts $$,
                'an approved driver can post a ride at the suggested fare');
select throws_ok($$ insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                                              departure_at, seats_offered, trip_fare_rwf)
                    select auth.uid(), (select id from public.vehicles where plate = 'RAD123A'),
                           kicukiro, 'Kicukiro', kacyiru, 'Kacyiru', now() + interval '1 day', 3,
                           public.suggest_trip_fare(kicukiro, kacyiru) * 2 from pts $$,
                 '23514', null, 'a fare far above the suggested fare is rejected');
select throws_ok($$ insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                                              departure_at, seats_offered, trip_fare_rwf)
                    select auth.uid(), (select id from public.vehicles where plate = 'RAD123A'),
                           kicukiro, 'Kicukiro', kacyiru, 'Kacyiru', now() + interval '1 day', 6,
                           public.suggest_trip_fare(kicukiro, kacyiru) from pts $$,
                 '23514', null, 'a ride cannot offer more seats than the car has');
select throws_ok($$ insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                                              departure_at, seats_offered, trip_fare_rwf)
                    select auth.uid(), (select id from public.vehicles where plate = 'RAD123A'),
                           kicukiro, 'Kicukiro', kacyiru, 'Kacyiru', now() - interval '1 hour', 3,
                           public.suggest_trip_fare(kicukiro, kacyiru) from pts $$,
                 '23514', null, 'a ride cannot depart in the past');

-- Repeating ride: every weekday at 07:30 Kigali time
select lives_ok($$ insert into public.ride_series (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                                                   departure_time, repeat_days, seats_offered, trip_fare_rwf)
                   select auth.uid(), (select id from public.vehicles where plate = 'RAD123A'),
                          kicukiro, 'Kicukiro', kacyiru, 'Kacyiru', '07:30', '{1,2,3,4,5}', 3,
                          public.suggest_trip_fare(kicukiro, kacyiru) from pts $$,
                'a driver can create a weekday repeating ride');
reset role;

select ok((select count(*)::int from public.rides r join public.vehicles v on v.id = r.vehicle_id
           where r.series_id is not null and v.plate = 'RAD123A') between 4 and 6,
          'saving the weekday series creates 4 to 6 rides over the next 8 days');
select is(public.generate_series_rides(7), 0, 'running the generator again creates no duplicates');
select is((select count(*)::int from public.rides r join public.vehicles v on v.id = r.vehicle_id
           where r.series_id is not null and v.plate = 'RAD123A'  -- this test's rides only, not local test data
             and extract(isodow from r.departure_at at time zone 'Africa/Kigali') in (6, 7)), 0,
          'no repeating rides are created on weekends');

-- 7. Alice searches and tries to interfere ----------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-00000000000a"}', true);
set local role authenticated;
select ok((select count(*)::int from public.rides) >= 5, 'riders can see scheduled rides');
update public.rides set status = 'cancelled';
select is((select count(*)::int from public.rides where status = 'cancelled'), 0,
          'a rider cannot edit or cancel a driver''s rides');
select is((select count(*)::int from public.vehicles), 0, 'a rider cannot see drivers'' vehicle records');
reset role;

-- 8. Bob cancels a ride ---------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-00000000000b"}', true);
set local role authenticated;
-- Only Bob's own rides: rides posted while testing the app locally are visible too.
update public.rides set status = 'cancelled' where series_id is null and driver_id = auth.uid();
select isnt((select cancelled_at from public.rides where series_id is null and driver_id = auth.uid()), null,
            'cancelling a ride records when it was cancelled');
select throws_ok($$ update public.rides set status = 'scheduled' where series_id is null and driver_id = auth.uid() $$,
                 '23514', null, 'a cancelled ride cannot be reopened');
reset role;

-- 9. A suspended user sees nothing ---------------------------------------------------
update public.profiles set is_suspended = true where id = '00000000-0000-0000-0000-00000000000a';
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-00000000000a"}', true);
set local role authenticated;
select is((select count(*)::int from public.rides), 0, 'a suspended user cannot see rides');
reset role;

-- 10. Not signed in ------------------------------------------------------------------
set local role anon;
select throws_ok($$ select count(*) from public.rides $$, '42501', null, 'a visitor who is not signed in cannot read rides');
reset role;

select * from finish();
rollback;
