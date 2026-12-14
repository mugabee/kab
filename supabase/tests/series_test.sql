-- KAB — repeating rides (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(17);

-- Driver Sam (approved, one car) and rider Rita.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000e1', '+250780000401'),
  ('00000000-0000-0000-0000-0000000000e2', '+250780000402');
update public.profiles set first_name = 'Sam'  where id = '00000000-0000-0000-0000-0000000000e1';
update public.profiles set first_name = 'Rita' where id = '00000000-0000-0000-0000-0000000000e2';
insert into public.drivers (user_id, licence_number, status) values ('00000000-0000-0000-0000-0000000000e1', 'RW-E1', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000e1', 'RAE 101 E', 'Toyota Corolla', 'White', 4);
-- Approve after adding the car: adding a car sends a driver back to review.
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000e1';

-- Kicukiro -> Kacyiru
create temp table pts as
  select st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography as a,
         st_setsrid(st_makepoint(30.0937, -1.9355), 4326)::geography as b;
create temp table series_ids (name text primary key, id uuid);
grant select on pts to authenticated;
grant select, insert on series_ids to authenticated;

-- Saves a series for Sam and remembers its id under a name.
create or replace function pg_temp.save(name text, leaves time, days smallint[], plate text default 'RAE101E',
                                        active boolean default true)
returns void language plpgsql as $$
declare
  new_id uuid;
begin
  insert into public.ride_series (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                                  departure_time, repeat_days, seats_offered, trip_fare_rwf, is_active)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid() and vehicles.plate = public.normalize_plate(save.plate)),
         a, 'Kicukiro', b, 'Kacyiru', leaves, days, 3,
         0, active  -- the fare sent is ignored: the database sets the fuel cost
  from pts
  returning id into new_id;
  insert into series_ids values (name, new_id);
end;
$$;

create or replace function pg_temp.rides_of(which text) returns setof public.rides language sql as $$
  select r.* from public.rides r join series_ids s on s.id = r.series_id where s.name = which;
$$;

-- 1. Saving a series makes its rides at once ----------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', true);
set local role authenticated;

select lives_ok($$ select pg_temp.save('weekdays', '07:30', '{1,2,3,4,5}') $$,
                'an approved driver can save a weekday repeating ride');
select is((select count(*)::int from pg_temp.rides_of('weekdays')),
          (select count(*)::int
             from generate_series((now() at time zone 'Africa/Kigali')::date,
                                  (now() at time zone 'Africa/Kigali')::date + 7, interval '1 day') d
            where extract(isodow from d) <= 5
              and (d::date + time '07:30') at time zone 'Africa/Kigali' >= now() + interval '30 minutes'),
          'its rides for the next days appear straight away, one per weekday');
select ok((select bool_and(to_char(departure_at at time zone 'Africa/Kigali', 'HH24:MI') = '07:30')
             from pg_temp.rides_of('weekdays')),
          'every ride leaves at 07:30 Kigali time');
select is((select count(*)::int from pg_temp.rides_of('weekdays')
            where extract(isodow from departure_at at time zone 'Africa/Kigali') in (6, 7)), 0,
          'no rides on Saturday or Sunday');
select ok((select bool_and(driver_id = auth.uid() and seats_offered = 3 and status = 'scheduled')
             from pg_temp.rides_of('weekdays')),
          'the rides belong to the driver and copy the seats');

-- Too soon: every day, 10 minutes from now.
select lives_ok($$ select pg_temp.save('soon', ((now() + interval '10 minutes') at time zone 'Africa/Kigali')::time,
                                       '{1,2,3,4,5,6,7}') $$,
                'a daily series leaving in 10 minutes can be saved');
select ok((select min(departure_at) >= now() + interval '30 minutes' from pg_temp.rides_of('soon')),
          'no ride is made that leaves less than 30 minutes from now');

select lives_ok($$ select pg_temp.save('paused', '08:00', '{1,2,3,4,5,6,7}', active => false) $$,
                'a paused series can be saved');
select is((select count(*)::int from pg_temp.rides_of('paused')), 0, 'a paused series makes no rides');
reset role;

-- 2. The nightly run ------------------------------------------------------------------------
create temp table before as select count(*)::int as n from public.rides r join series_ids s on s.id = r.series_id;
select generate_series_rides();
select is((select count(*)::int from public.rides r join series_ids s on s.id = r.series_id), (select n from before),
          'running the nightly job again makes no duplicates');

-- A series whose car is no longer active is skipped, the others still get their rides.
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000e1', 'RAE 102 E', 'Toyota Vitz', 'Blue', 4);
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000e1';
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', true);
set local role authenticated;
select pg_temp.save('dear', '18:00', '{1,2,3,4,5,6,7}', plate => 'RAE 102 E');
select pg_temp.save('fair', '19:00', '{1,2,3,4,5,6,7}');
reset role;
delete from public.rides where series_id in (select id from series_ids where name in ('dear', 'fair'));
update public.vehicles set is_active = false where plate = 'RAE102E';  -- its car is taken off the road
select lives_ok('select generate_series_rides()', 'the nightly job does not stop when one series fails');
select is((select count(*)::int from pg_temp.rides_of('dear')), 0, 'the series that fails its checks is skipped');
select ok((select count(*)::int from pg_temp.rides_of('fair')) >= 7, 'the other series still gets its rides');

-- A suspended driver gets no new rides.
delete from public.rides where series_id in (select id from series_ids where name = 'fair');
update public.profiles set is_suspended = true where id = '00000000-0000-0000-0000-0000000000e1';
select generate_series_rides();
select is((select count(*)::int from pg_temp.rides_of('fair')), 0, 'a suspended driver gets no new rides');
update public.profiles set is_suspended = false where id = '00000000-0000-0000-0000-0000000000e1';

select is((select schedule from cron.job where jobname = 'generate-series-rides'), '0 1 * * *',
          'the nightly job runs at 01:00 UTC (03:00 in Kigali)');

-- 3. A rider can't see, add or run series ---------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e2","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.ride_series where driver_id = '00000000-0000-0000-0000-0000000000e1'), 0,
          'a rider cannot see a driver''s repeating rides');
select throws_ok('select generate_series_rides()', '42501', null, 'a rider cannot run the nightly job');
reset role;

select * from finish();
rollback;
