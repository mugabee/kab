-- KAB — drivers who approve each rider (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(26);

-- Driver Nia (4 seats); riders Ali, Bea, Cy; outsider Ola (another driver).
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000b0', '+250780000500'),
  ('00000000-0000-0000-0000-0000000000b1', '+250780000501'),
  ('00000000-0000-0000-0000-0000000000b2', '+250780000502'),
  ('00000000-0000-0000-0000-0000000000b3', '+250780000503'),
  ('00000000-0000-0000-0000-0000000000b4', '+250780000504');
update public.profiles set first_name = 'Nia' where id = '00000000-0000-0000-0000-0000000000b0';
update public.profiles set first_name = 'Ali' where id = '00000000-0000-0000-0000-0000000000b1';
update public.profiles set first_name = 'Bea' where id = '00000000-0000-0000-0000-0000000000b2';
update public.profiles set first_name = 'Cy'  where id = '00000000-0000-0000-0000-0000000000b3';
update public.profiles set first_name = 'Ola' where id = '00000000-0000-0000-0000-0000000000b4';
insert into public.drivers (user_id, licence_number, status) values ('00000000-0000-0000-0000-0000000000b0', 'RW-B0', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000b0', 'RAB 500 B', 'Toyota Noah', 'Silver', 4);
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000b0';
update public.settings set min_notice_minutes = 0, commission_collect_at_rwf = 25000;

create temp table ids (name text primary key, id uuid);
grant select, insert on ids to authenticated;
create or replace function pg_temp.as_user(who text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', who), true);
$$;
create or replace function pg_temp.uid(who text) returns uuid language sql as $$
  select format('00000000-0000-0000-0000-0000000000%s', who)::uuid;
$$;
create or replace function pg_temp.id(name text) returns uuid language sql as $$
  select id from ids where ids.name = id.name;
$$;
create or replace function pg_temp.cost() returns integer language sql as $$
  select fuel_cost_rwf from public.rides where id = pg_temp.id('ride');
$$;

-- Nia posts a ride (Nyamata → Kacyiru) for tomorrow and approves each rider.
select pg_temp.as_user('b0');
set local role authenticated;
with r as (
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf, approve_riders)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         st_setsrid(st_makepoint(30.0950, -2.1500), 4326)::geography, 'Nyamata',
         st_setsrid(st_makepoint(30.0937, -1.9355), 4326)::geography, 'Kacyiru',
         now() + interval '1 day', 4, 0, true
  returning id
)
insert into ids select 'ride', id from r;
reset role;

-- 1. Requests instead of instant booking -------------------------------------------------------------
select pg_temp.as_user('b1');
set local role authenticated;
select throws_ok($$select public.book_ride(pg_temp.id('ride'))$$, '23514', 'This driver approves each rider: send a request',
  'a ride that needs approval can''t be reserved at once');
select is((select (approve_riders, already_requested)::text from public.search_rides(30.0950, -2.1500, 30.0937, -1.9355, now() + interval '1 day')),
  '(t,f)', 'search says the driver approves each rider');
insert into ids select 'ali', public.request_ride(pg_temp.id('ride'), 2);
select throws_ok($$select public.request_ride(pg_temp.id('ride'))$$, '23505', 'You have already asked to join this ride',
  'one request per rider and ride');
select is((select already_requested from public.search_rides(30.0950, -2.1500, 30.0937, -1.9355, now() + interval '1 day')),
  true, 'search shows the rider already asked');
reset role;

select is((select seats_booked from public.rides where id = pg_temp.id('ride')), 0, 'a request takes no seat');
select is((select quoted_share_rwf from public.ride_requests where id = pg_temp.id('ali')),
          public.fuel_share(pg_temp.cost(), 2), 'the request remembers the per-seat share Ali saw');
select is((select count(*)::int from public.notifications where user_id = pg_temp.uid('b0') and kind = 'ride_requested' and actor_name = 'Ali'),
  1, 'Nia is told Ali asked');

-- 2. Who sees requests ----------------------------------------------------------------------------------
select pg_temp.as_user('b0');
set local role authenticated;
select is((select (first_name, seats)::text from public.ride_requests_for(pg_temp.id('ride'))), '(Ali,2)',
  'the driver sees who asked and for how many seats');
select is((select (ride_id, waiting)::text from public.my_pending_requests()), format('(%s,1)', pg_temp.id('ride')),
  'Your rides can show one request waiting');
reset role;
select pg_temp.as_user('b4');
set local role authenticated;
select is((select count(*)::int from public.ride_requests_for(pg_temp.id('ride'))), 0, 'other drivers see nothing');
select is((select count(*)::int from public.ride_requests), 0, 'nor can they read the table');
select throws_ok($$select public.decide_request(pg_temp.id('ali'), true)$$, 'P0002', null, 'only the ride''s driver can decide');
select throws_ok($$insert into public.ride_requests (ride_id, rider_id, seats, quoted_share_rwf)
                   values (pg_temp.id('ride'), auth.uid(), 1, 0)$$, '42501', null, 'nobody writes requests directly');
reset role;

-- 3. Accepting: a booking with a PIN; never more per seat than Ali saw ------------------------------------
-- Bea asks for 1 seat and Nia accepts her first: Ali's seats are then cheaper per person.
select pg_temp.as_user('b2');
set local role authenticated;
insert into ids select 'bea', public.request_ride(pg_temp.id('ride'), 1);
reset role;
select pg_temp.as_user('b0');
set local role authenticated;
insert into ids select 'bea_booking', public.decide_request(pg_temp.id('bea'), true);
insert into ids select 'ali_booking', public.decide_request(pg_temp.id('ali'), true);
reset role;

select is((select seats_booked from public.rides where id = pg_temp.id('ride')), 3, 'accepting takes the seats');
select is((select (status, seats)::text from public.bookings where id = pg_temp.id('ali_booking')), '(booked,2)',
  'Ali has a booking for 2 seats');
select ok((select pin ~ '^[0-9]{4}$' from public.bookings where id = pg_temp.id('ali_booking')), 'with a 4-digit PIN');
select is((select quoted_share_rwf from public.bookings where id = pg_temp.id('ali_booking')),
          least(public.fuel_share(pg_temp.cost(), 2), public.fuel_share(pg_temp.cost(), 3)),
  'Ali''s per-seat share is never more than he saw when asking');
select is((select status from public.ride_requests where id = pg_temp.id('ali')), 'accepted', 'the request is marked accepted');
select is((select count(*)::int from public.notifications where user_id = pg_temp.uid('b1') and kind = 'request_accepted'),
  1, 'Ali is told he was accepted');
select ok((select sum(public.rider_share(b.id)) from public.bookings b where b.ride_id = pg_temp.id('ride') and b.status = 'booked')
          <= pg_temp.cost(), 'riders together still never pay more than the fuel cost');

-- 4. Declining, too many seats, withdrawing, cancelling --------------------------------------------------------
select pg_temp.as_user('b3');
set local role authenticated;
select throws_ok($$select public.request_ride(pg_temp.id('ride'), 2)$$, '23514', 'Only 1 seats left on this ride',
  'a request can''t ask for more seats than are left');
insert into ids select 'cy', public.request_ride(pg_temp.id('ride'), 1);
select public.withdraw_request(pg_temp.id('cy'));
insert into ids select 'cy2', public.request_ride(pg_temp.id('ride'), 1);
reset role;
select is((select status from public.ride_requests where id = pg_temp.id('cy')), 'withdrawn', 'a rider can withdraw, then ask again');

select pg_temp.as_user('b0');
set local role authenticated;
select is(public.decide_request(pg_temp.id('cy2'), false), null, 'declining makes no booking');
reset role;
select is((select count(*)::int from public.notifications where user_id = pg_temp.uid('b3') and kind = 'request_declined'),
  1, 'Cy is told');

-- Ola asks; then Nia cancels the ride: the request closes and Ola is told.
select pg_temp.as_user('b4');
set local role authenticated;
insert into ids select 'ola', public.request_ride(pg_temp.id('ride'), 1);
reset role;
select pg_temp.as_user('b0');
set local role authenticated;
update public.rides set status = 'cancelled' where id = pg_temp.id('ride');
reset role;
select is((select status from public.ride_requests where id = pg_temp.id('ola')), 'closed',
  'cancelling the ride closes its pending requests');
select is((select count(*)::int from public.notifications where user_id = pg_temp.uid('b4') and kind = 'ride_cancelled'), 1,
  'and the rider who asked is told');

select * from finish();
rollback;
