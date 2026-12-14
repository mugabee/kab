-- KAB — finding a ride: near the route, right direction, ±30 minutes (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(14);

-- Driver Sara (female, 2 seats) and riders Rina (female) and Remi (male).
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000c0', '+250780000600'),
  ('00000000-0000-0000-0000-0000000000c1', '+250780000601'),
  ('00000000-0000-0000-0000-0000000000c2', '+250780000602');
update public.profiles set first_name = 'Sara', gender = 'female' where id = '00000000-0000-0000-0000-0000000000c0';
update public.profiles set first_name = 'Rina', gender = 'female' where id = '00000000-0000-0000-0000-0000000000c1';
update public.profiles set first_name = 'Remi', gender = 'male'   where id = '00000000-0000-0000-0000-0000000000c2';
insert into public.drivers (user_id, licence_number, status) values ('00000000-0000-0000-0000-0000000000c0', 'RW-C0', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000c0', 'RAC 600 C', 'Suzuki Swift', 'Red', 2);
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000c0';

-- Sara's ride: Kicukiro -> Kacyiru, in 2 days at a fixed time (a quiet hour, so no local test rides match).
create temp table t as select date_trunc('hour', now() + interval '2 days') + interval '3 hours 17 minutes' as leaves;
create temp table ids (name text primary key, id uuid);
grant select on t to authenticated;
grant select, insert on ids to authenticated;

create or replace function pg_temp.as_user(who text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', who), true);
$$;
-- Searches from a quarter of the way along the route to three quarters, unless told otherwise.
create or replace function pg_temp.search(shift interval default '0', from_lng float default 30.1011,
                                          from_lat float default -1.9618, to_lng float default 30.0962,
                                          to_lat float default -1.9443)
returns setof uuid language sql as $$
  select ride_id from public.search_rides(from_lng, from_lat, to_lng, to_lat, (select leaves from t) + shift);
$$;

select pg_temp.as_user('c0');
set local role authenticated;
with r as (
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf, women_only)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         st_setsrid(st_makepoint(30.1035, -1.9706), 4326), 'Kicukiro',
         st_setsrid(st_makepoint(30.0937, -1.9355), 4326), 'Kacyiru', (select leaves from t), 2, 0, w
  from (values (false), (true)) x(w)
  returning id, women_only
)
insert into ids select case when women_only then 'women' else 'open' end, id from r;
reset role;
create or replace function pg_temp.ride(name text) returns uuid language sql as $$
  select id from ids where ids.name = ride.name;
$$;

-- 1. What matches ---------------------------------------------------------------------------
select pg_temp.as_user('c2');  -- Remi
set local role authenticated;
select ok(pg_temp.ride('open') in (select pg_temp.search()), 'a ride along the rider''s way is found');
select is((select share_if_join_rwf from public.search_rides(30.1011, -1.9618, 30.0962, -1.9443, (select leaves from t))
            where ride_id = pg_temp.ride('open')),
          (select fuel_share(fuel_cost_rwf, 1) from public.rides where id = pg_temp.ride('open')),
          'the result shows what the rider would pay if they joined now');
select ok((select pickup_walk_m < 100 and dropoff_walk_m < 100
             from public.search_rides(30.1011, -1.9618, 30.0962, -1.9443, (select leaves from t))
            where ride_id = pg_temp.ride('open')), 'points on the route are a short walk away');
select ok(pg_temp.ride('open') not in (select pg_temp.search('0', 30.0962, -1.9443, 30.1011, -1.9618)),
          'a ride going the other way is not found');
select ok(pg_temp.ride('open') not in (select pg_temp.search('0', 30.1011, -1.9618, 30.0700, -1.9443)),
          'a drop-off 2.5 km from the route is not found');
select ok(pg_temp.ride('open') in (select pg_temp.search('25 minutes')), 'a ride leaving 25 minutes from the rider''s time is found');
select ok(pg_temp.ride('open') not in (select pg_temp.search('45 minutes')), 'a ride leaving 45 minutes away is not found');

-- 2. Women-only, own rides, full and cancelled rides -------------------------------------------
select ok(pg_temp.ride('women') not in (select pg_temp.search()), 'a man does not see women-only rides');
select pg_temp.as_user('c1');  -- Rina
select ok(pg_temp.ride('women') in (select pg_temp.search()), 'a woman sees women-only rides');
select pg_temp.as_user('c0');  -- Sara
select ok(pg_temp.ride('open') not in (select pg_temp.search()), 'a driver does not find their own ride');

reset role;
update public.rides set seats_booked = 2 where id = pg_temp.ride('open');  -- full (set directly for the test)
select pg_temp.as_user('c2');
set local role authenticated;
select ok(pg_temp.ride('open') not in (select pg_temp.search()), 'a full ride is not shown');
reset role;
update public.rides set seats_booked = 1 where id = pg_temp.ride('open');
select pg_temp.as_user('c2');
set local role authenticated;
select lives_ok($$ select public.book_ride(pg_temp.ride('open')) $$, 'Remi joins the ride');
select ok((select already_joined from public.search_rides(30.1011, -1.9618, 30.0962, -1.9443, (select leaves from t))
            where ride_id = pg_temp.ride('open')), 'a ride the rider has joined is shown as joined, even when full');
reset role;
update public.rides set status = 'cancelled' where id = pg_temp.ride('women');
select pg_temp.as_user('c1');
set local role authenticated;
select ok(pg_temp.ride('women') not in (select pg_temp.search()), 'a cancelled ride is not shown');
reset role;

select * from finish();
rollback;
