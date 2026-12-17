-- KAB — editing a repeating ride (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(14);

-- Driver Dan (approved, 4-seat car); riders Rose and Rex; another driver Ola.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000d0', '+250780000700'),
  ('00000000-0000-0000-0000-0000000000d1', '+250780000701'),
  ('00000000-0000-0000-0000-0000000000d2', '+250780000702'),
  ('00000000-0000-0000-0000-0000000000d3', '+250780000703');
update public.profiles set first_name = 'Dan'  where id = '00000000-0000-0000-0000-0000000000d0';
update public.profiles set first_name = 'Rose' where id = '00000000-0000-0000-0000-0000000000d1';
update public.profiles set first_name = 'Rex'  where id = '00000000-0000-0000-0000-0000000000d2';
update public.profiles set first_name = 'Ola'  where id = '00000000-0000-0000-0000-0000000000d3';
insert into public.drivers (user_id, licence_number, status) values
  ('00000000-0000-0000-0000-0000000000d0', 'RW-D0', 'approved'),
  ('00000000-0000-0000-0000-0000000000d3', 'RW-D3', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats) values
  ('00000000-0000-0000-0000-0000000000d0', 'RAD 700 D', 'Toyota Noah', 'Silver', 4),
  ('00000000-0000-0000-0000-0000000000d3', 'RAD 703 D', 'Toyota Vitz', 'Blue', 3);
update public.drivers set status = 'approved'
  where user_id in ('00000000-0000-0000-0000-0000000000d0', '00000000-0000-0000-0000-0000000000d3');
update public.settings set min_notice_minutes = 0, commission_collect_at_rwf = 25000;

create or replace function pg_temp.as_user(who text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', who), true);
$$;
create or replace function pg_temp.uid(who text) returns uuid language sql as $$
  select format('00000000-0000-0000-0000-0000000000%s', who)::uuid;
$$;
create temp table ids (name text primary key, id uuid);
grant select, insert on ids to authenticated;
create or replace function pg_temp.id(name text) returns uuid language sql as $$
  select id from ids where ids.name = id.name;
$$;
-- Upcoming scheduled rides of Dan's series.
create or replace function pg_temp.upcoming() returns setof public.rides language sql as $$
  select * from public.rides where series_id = pg_temp.id('series') and status = 'scheduled' and departure_at > now();
$$;
create or replace function pg_temp.kigali_time(r public.rides) returns time language sql as $$
  select (r.departure_at at time zone 'Africa/Kigali')::time;
$$;

-- Dan saves a ride every day at 23:59 Kigali (so even today's is still ahead), 3 seats.
select pg_temp.as_user('d0');
set local role authenticated;
with s as (
  insert into public.ride_series (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                                  departure_time, repeat_days, seats_offered, trip_fare_rwf)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
         st_setsrid(st_makepoint(30.0937, -1.9355), 4326)::geography, 'Kacyiru',
         '23:59', '{1,2,3,4,5,6,7}', 3, 0
  returning id
)
insert into ids select 'series', id from s;
reset role;

-- Rose joins the last ride; Rex joins the one before it, then leaves.
insert into ids select 'joined', id from public.rides where series_id = pg_temp.id('series') order by departure_at desc limit 1;
insert into ids select 'left', id from public.rides where series_id = pg_temp.id('series') order by departure_at desc offset 1 limit 1;
select pg_temp.as_user('d1');
set local role authenticated;
select public.book_ride(pg_temp.id('joined'));
select pg_temp.as_user('d2');
insert into ids select 'rex', booking_id from public.book_ride(pg_temp.id('left'));
select public.cancel_booking(pg_temp.id('rex'));
reset role;

-- 1. Others can't edit Dan's series ---------------------------------------------------------------
select pg_temp.as_user('d3');
set local role authenticated;
select throws_ok($$select public.update_series(pg_temp.id('series'), '18:00', '{1,2,3,4,5,6,7}', 3)$$, 'P0002', null,
  'another driver can''t edit someone else''s repeating ride');
reset role;

-- 2. Dan moves it to 23:30 every day ----------------------------------------------------------------
select pg_temp.as_user('d0');
set local role authenticated;
select is(public.update_series(pg_temp.id('series'), '23:30', '{1,2,3,4,5,6,7}', 3), 1,
  'the edit says one joined ride kept its old time');
reset role;

select is((select departure_time from public.ride_series where id = pg_temp.id('series')), '23:30'::time,
  'the series has the new time');
select is((select pg_temp.kigali_time(r) from public.rides r where id = pg_temp.id('joined')), '23:59'::time,
  'the ride Rose joined keeps its time');
select is((select count(*)::int from pg_temp.upcoming() r where pg_temp.kigali_time(r) = '23:59' and r.id <> pg_temp.id('joined')),
  0, 'no other ride is left at the old time');
select is((select status::text from public.rides where id = pg_temp.id('left')), 'cancelled',
  'a ride someone joined and left is cancelled (kept for its history), not deleted');
select ok((select count(*) from pg_temp.upcoming() r where pg_temp.kigali_time(r) = '23:30') >= 7,
  'the new rides are created at once, one per day');
select is((select count(*)::int from (
    select (departure_at at time zone 'Africa/Kigali')::date from pg_temp.upcoming() r
     where r.id <> pg_temp.id('joined')
     group by 1 having count(*) > 1) twice), 0,
  'no day has two new rides');

-- 3. Fewer days and seats -----------------------------------------------------------------------------
select pg_temp.as_user('d0');
set local role authenticated;
select lives_ok($$select public.update_series(pg_temp.id('series'), '23:30', '{1,3,3}', 1)$$,
  'Dan keeps only Mondays and Wednesdays, with one seat');
reset role;
select is((select repeat_days from public.ride_series where id = pg_temp.id('series')), '{1,3}'::smallint[],
  'repeated days are saved once each, in order');
select is((select count(*)::int from pg_temp.upcoming() r
            where r.id <> pg_temp.id('joined')
              and extract(isodow from (r.departure_at at time zone 'Africa/Kigali')) not in (1, 3)), 0,
  'rides on other days are gone (except the one Rose joined)');
select is((select array_agg(distinct seats_offered) from pg_temp.upcoming()), '{1}'::integer[],
  'upcoming rides offer the new number of seats (Rose''s ride still has room for her)');

-- 4. Checks still apply --------------------------------------------------------------------------------
select pg_temp.as_user('d0');
set local role authenticated;
select throws_ok($$select public.update_series(pg_temp.id('series'), '23:30', '{1,3}', 9)$$, null, null,
  'more seats than the car has are refused');
reset role;

-- A driver who owes KAB the collect amount can't create the new rides.
insert into public.commission_charges (driver_id, booking_id, ride_id, share_rwf, pct, amount_rwf)
select pg_temp.uid('d0'), b.id, b.ride_id, 300000, 10, 30000 from public.bookings b
 where b.ride_id = pg_temp.id('joined');
select pg_temp.as_user('d0');
set local role authenticated;
select throws_ok($$select public.update_series(pg_temp.id('series'), '22:00', '{1,3}', 1)$$, 'KB001', null,
  'a driver who owes KAB can''t move the ride to new dates until he pays');
reset role;

select * from finish();
rollback;
