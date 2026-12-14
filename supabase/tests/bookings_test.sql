-- KAB — joining rides: seats, PINs and live fuel shares (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(30);

-- Driver Dora (female, approved, 3 seats) and riders Rose (female), Remy, Rita, Raoul.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000b0', '+250780000500'),
  ('00000000-0000-0000-0000-0000000000b1', '+250780000501'),
  ('00000000-0000-0000-0000-0000000000b2', '+250780000502'),
  ('00000000-0000-0000-0000-0000000000b3', '+250780000503'),
  ('00000000-0000-0000-0000-0000000000b4', '+250780000504');
update public.profiles set first_name = 'Dora', gender = 'female' where id = '00000000-0000-0000-0000-0000000000b0';
update public.profiles set first_name = 'Rose', gender = 'female' where id = '00000000-0000-0000-0000-0000000000b1';
update public.profiles set first_name = 'Remy', gender = 'male'   where id = '00000000-0000-0000-0000-0000000000b2';
update public.profiles set first_name = 'Rita'                    where id = '00000000-0000-0000-0000-0000000000b3';
update public.profiles set first_name = 'Raoul'                   where id = '00000000-0000-0000-0000-0000000000b4';
insert into public.drivers (user_id, licence_number, status) values ('00000000-0000-0000-0000-0000000000b0', 'RW-B0', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000b0', 'RAB 500 B', 'Toyota Corolla', 'White', 3);
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000b0';

-- Two rides Kicukiro -> Kacyiru tomorrow: an ordinary one and a women-only one.
create temp table pts as
  select st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography as a,
         st_setsrid(st_makepoint(30.0937, -1.9355), 4326)::geography as b;
create temp table ids (name text primary key, id uuid);
grant select on pts to authenticated;
grant select, insert, update on ids to authenticated;

create or replace function pg_temp.as_user(who text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', who), true);
$$;
create or replace function pg_temp.ride(name text) returns uuid language sql as $$
  select id from ids where ids.name = ride.name;
$$;
create or replace function pg_temp.join_as(who text, ride text) returns text language plpgsql as $$
declare
  result text;
begin
  perform pg_temp.as_user(who);
  select b.booking_id::text into result from public.book_ride(pg_temp.ride(ride)) b;
  insert into ids values (who || '@' || ride, result::uuid)
    on conflict (name) do update set id = excluded.id;  -- joining again: remember the new booking
  return result;
end;
$$;

select pg_temp.as_user('b0');
set local role authenticated;
with r as (
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf, women_only)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         a, 'Kicukiro', b, 'Kacyiru', now() + interval '1 day', 3, 0, w
  from pts, (values (false), (true)) x(w)
  returning id, women_only
)
insert into ids select case when women_only then 'women' else 'open' end, id from r;
reset role;

create temp table cost as select fuel_cost_rwf as n from public.rides where id = pg_temp.ride('open');
grant select on cost to authenticated;

-- 1. Joining --------------------------------------------------------------------------------
set local role authenticated;
select lives_ok($$ select pg_temp.join_as('b1', 'open') $$, 'a rider can join a ride');
reset role;
select is((select seats_booked from public.rides where id = pg_temp.ride('open')), 1, 'the seat is taken');
select ok((select pin ~ '^[0-9]{4}$' from public.bookings where id = pg_temp.ride('b1@open')),
          'the rider gets a 4-digit boarding PIN');
select is((select quoted_share_rwf from public.bookings where id = pg_temp.ride('b1@open')),
          (select fuel_share(n, 1) from cost), 'the first rider is quoted the share for one rider');

set local role authenticated;
select lives_ok($$ select pg_temp.join_as('b2', 'open') $$, 'a second rider can join');
select is(public.rider_share(pg_temp.ride('b1@open')), (select fuel_share(n, 2) from cost),
          'when someone joins, the first rider''s share drops');
select throws_ok($$ select pg_temp.join_as('b2', 'open') $$, '23505', 'You have already joined this ride',
                 'a rider cannot join the same ride twice');
select throws_ok($$ select pg_temp.join_as('b0', 'open') $$, '23514', 'You cannot join your own ride',
                 'a driver cannot join their own ride');
select lives_ok($$ select pg_temp.join_as('b3', 'open') $$, 'a third rider takes the last seat');
select throws_ok($$ select pg_temp.join_as('b4', 'open') $$, '23514', 'This ride is full', 'a full ride refuses more riders');

-- 2. Riders together never pay more than the fuel cost ---------------------------------------
select ok((select sum(public.rider_share(b.id)) from public.bookings b
            where b.ride_id = pg_temp.ride('open') and b.status = 'booked') <= (select n from cost),
          'with three riders, riders together pay no more than the fuel cost');

-- 3. Leaving --------------------------------------------------------------------------------
select pg_temp.as_user('b1');
select lives_ok($$ select public.cancel_booking(pg_temp.ride('b1@open')) $$, 'a rider can leave a ride');
select is((select seats_booked from public.rides where id = pg_temp.ride('open')), 2, 'the seat is free again');
select pg_temp.as_user('b3');
select is(public.rider_share(pg_temp.ride('b3@open')),
          (select quoted_share_rwf from public.bookings where id = pg_temp.ride('b3@open')),
          'when someone leaves, a rider never pays more than the share quoted when joining');
select ok((select sum(public.rider_share(b.id)) from public.bookings b
            where b.ride_id = pg_temp.ride('open') and b.status = 'booked') <= (select n from cost),
          'after someone leaves, riders together still pay no more than the fuel cost');
select pg_temp.as_user('b1');
select throws_ok($$ select public.cancel_booking(pg_temp.ride('b1@open')) $$, 'P0002', null,
                 'a cancelled booking cannot be cancelled again');
select lives_ok($$ select pg_temp.join_as('b1', 'open') $$, 'a rider who left can join again');

-- 4. Who sees what --------------------------------------------------------------------------
select pg_temp.as_user('b2');
select is((select count(*)::int from public.bookings), 1, 'a rider sees only their own booking');
select is((select count(*)::int from public.my_bookings()), 1, 'my_bookings() lists only the rider''s own');
select is((select car_plate from public.my_bookings()), 'RAB500B', 'a rider sees the car and plate of a ride they joined');
select is((select count(*)::int from public.ride_riders(pg_temp.ride('open'))), 0,
          'a rider cannot list the other riders');
select throws_ok($$ insert into public.bookings (ride_id, rider_id, pin, quoted_share_rwf)
                    values (pg_temp.ride('open'), auth.uid(), '1234', 0) $$,
                 '42501', null, 'a rider cannot add a booking directly');
select throws_ok($$ update public.bookings set quoted_share_rwf = 0 $$,
                 '42501', null, 'a rider cannot change their share');

select pg_temp.as_user('b0');
select is((select count(*)::int from public.ride_riders(pg_temp.ride('open'))), 3,
          'the driver sees the three riders who joined');
-- (One test transaction has one clock, so compare names in alphabetical order.)
select is((select string_agg(first_name, ',' order by first_name) from public.ride_riders(pg_temp.ride('open'))),
          'Remy,Rita,Rose', 'the driver sees the riders'' first names');
select is((select count(*)::int from public.bookings), 0, 'the driver cannot read the bookings table (PINs)');
select throws_ok($$ update public.rides set seats_offered = 2 where id = pg_temp.ride('open') $$,
                 '23514', null, 'a driver cannot offer fewer seats than riders have taken');

-- 5. Women-only rides -----------------------------------------------------------------------
select throws_ok($$ select pg_temp.join_as('b2', 'women') $$, '23514', 'This ride is for women only',
                 'a man cannot join a women-only ride');
select lives_ok($$ select pg_temp.join_as('b1', 'women') $$, 'a woman can join a women-only ride');
reset role;
update public.profiles set gender = 'male' where id = '00000000-0000-0000-0000-0000000000b0';
select pg_temp.as_user('b0');
set local role authenticated;
select throws_ok($$ insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                                              departure_at, seats_offered, trip_fare_rwf, women_only)
                    select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
                           a, 'Kicukiro', b, 'Kacyiru', now() + interval '2 days', 3, 0, true from pts $$,
                 '23514', 'Only women can offer women-only rides', 'only women can offer women-only rides');
reset role;

select * from finish();
rollback;
