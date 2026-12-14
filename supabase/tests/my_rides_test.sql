-- KAB — "Your rides": a driver edits, cancels and stops only their own rides (pgTAP).
-- Run with: supabase test db
-- Uses the same updates as the app (app/lib/features/rides/ride_repository.dart).
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(13);

-- Two approved drivers, Sam and Dan, each with a 4-seat car.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000f1', '+250780000501'),
  ('00000000-0000-0000-0000-0000000000f2', '+250780000502');
update public.profiles set first_name = 'Sam' where id = '00000000-0000-0000-0000-0000000000f1';
update public.profiles set first_name = 'Dan' where id = '00000000-0000-0000-0000-0000000000f2';
insert into public.drivers (user_id, licence_number, status) values
  ('00000000-0000-0000-0000-0000000000f1', 'RW-F1', 'approved'),
  ('00000000-0000-0000-0000-0000000000f2', 'RW-F2', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats) values
  ('00000000-0000-0000-0000-0000000000f1', 'RAF 101 F', 'Toyota Corolla', 'White', 4),
  ('00000000-0000-0000-0000-0000000000f2', 'RAF 202 F', 'Suzuki Swift', 'Blue', 4);
-- Approve after adding the cars: adding a car sends a driver back to review.
update public.drivers set status = 'approved'
 where user_id in ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000f2');

-- Kicukiro -> Kacyiru
create temp table pts as
  select st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography as a,
         st_setsrid(st_makepoint(30.0937, -1.9355), 4326)::geography as b;
grant select on pts to authenticated;

-- Sam posts a one-off ride for tomorrow and a ride every day at noon.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', true);
set local role authenticated;

insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                          departure_at, seats_offered, trip_fare_rwf)
select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
       a, 'Kicukiro', b, 'Kacyiru', now() + interval '1 day', 3, public.suggest_trip_fare(a, b)
from pts;
insert into public.ride_series (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                                departure_time, repeat_days, seats_offered, trip_fare_rwf)
select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
       a, 'Kimironko', b, 'Town', '12:00', '{1,2,3,4,5,6,7}', 3, public.suggest_trip_fare(a, b)
from pts;

reset role;
create temp table ids as
  select (select id from public.rides where driver_id = '00000000-0000-0000-0000-0000000000f1' and series_id is null) as ride,
         (select id from public.ride_series where driver_id = '00000000-0000-0000-0000-0000000000f1') as series;
grant select on ids to authenticated;

select ok((select count(*) from public.rides r, ids where r.series_id = ids.series) >= 7,
          'the daily ride has rides for the coming week');

-- 1. Dan can't touch Sam's rides ---------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f2","role":"authenticated"}', true);
set local role authenticated;
update public.rides set seats_offered = 1 where id = (select ride from ids);
update public.rides set status = 'cancelled' where id = (select ride from ids);
update public.ride_series set is_active = false where id = (select series from ids);
reset role;

select is((select seats_offered from public.rides, ids where id = ids.ride), 3,
          'another driver cannot change the seats of my ride');
select is((select status::text from public.rides, ids where id = ids.ride), 'scheduled',
          'another driver cannot cancel my ride');
select is((select is_active from public.ride_series, ids where id = ids.series), true,
          'another driver cannot stop my repeating ride');

-- 2. Sam edits and cancels his own ride --------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', true);
set local role authenticated;

select lives_ok($$ update public.rides set seats_offered = 2 where id = (select ride from ids) $$,
                'a driver can change the seats of their ride');
select is((select seats_offered from public.rides, ids where id = ids.ride), 2, 'the new seats are saved');
select throws_ok($$ update public.rides set seats_offered = 5 where id = (select ride from ids) $$,
                 '23514', null, 'seats cannot go above the car''s passenger seats');
select throws_ok($$ update public.rides set departure_at = now() + interval '5 minutes' where id = (select ride from ids) $$,
                 '23514', null, 'a new time must respect the minimum notice');
select lives_ok($$ update public.rides set status = 'cancelled' where id = (select ride from ids) $$,
                'a driver can cancel their ride');
select isnt((select cancelled_at from public.rides, ids where id = ids.ride), null, 'the cancel time is recorded');
select throws_ok($$ update public.rides set status = 'scheduled' where id = (select ride from ids) $$,
                 '23514', null, 'a cancelled ride cannot be reopened');

-- 3. Sam stops his repeating ride (the same two updates as the app) ------------------------------
update public.ride_series set is_active = false where id = (select series from ids);
update public.rides set status = 'cancelled'
 where series_id = (select series from ids) and status = 'scheduled' and departure_at > now();
reset role;

select is((select count(*)::int from public.rides r, ids where r.series_id = ids.series and r.status = 'scheduled'), 0,
          'stopping a repeating ride cancels its upcoming rides');

-- The nightly job then adds nothing for it.
select public.generate_series_rides();
select is((select count(*)::int from public.rides r, ids where r.series_id = ids.series and r.status = 'scheduled'), 0,
          'the nightly job adds no rides to a stopped repeating ride');

select * from finish();
rollback;
