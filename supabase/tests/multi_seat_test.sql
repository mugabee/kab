-- KAB — reserving more than one seat (pgTAP). Run with: supabase test db
-- Money rules per seat: each seat is one person sharing; a booking owes the per-person
-- share × its seats; riders together never pay more than the trip's fuel cost.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(20);

-- Driver Kim (4-seat car); riders Amy, Ben, Cal.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000c0', '+250780000600'),
  ('00000000-0000-0000-0000-0000000000c1', '+250780000601'),
  ('00000000-0000-0000-0000-0000000000c2', '+250780000602'),
  ('00000000-0000-0000-0000-0000000000c3', '+250780000603');
update public.profiles set first_name = 'Kim' where id = '00000000-0000-0000-0000-0000000000c0';
update public.profiles set first_name = 'Amy' where id = '00000000-0000-0000-0000-0000000000c1';
update public.profiles set first_name = 'Ben' where id = '00000000-0000-0000-0000-0000000000c2';
update public.profiles set first_name = 'Cal' where id = '00000000-0000-0000-0000-0000000000c3';
insert into public.drivers (user_id, licence_number, status) values ('00000000-0000-0000-0000-0000000000c0', 'RW-C0', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000c0', 'RAC 600 C', 'Toyota Noah', 'Silver', 4);
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000c0';
update public.settings set min_notice_minutes = 0, trip_start_early_minutes = 15,
                           collect_fuel_shares = true, commission_collect_at_rwf = 25000;

create temp table ids (name text primary key, id uuid);
grant select, insert on ids to authenticated;
create or replace function pg_temp.as_user(who text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', who), true);
$$;
create or replace function pg_temp.id(name text) returns uuid language sql as $$
  select id from ids where ids.name = id.name;
$$;
create or replace function pg_temp.cost(ride uuid) returns integer language sql as $$
  select fuel_cost_rwf from public.rides where id = ride;
$$;

-- Kim posts a long ride (Nyamata → Kigali, so the shares are well above 50 RWF) for
-- tomorrow, and one leaving in 10 minutes (the trip test).
select pg_temp.as_user('c0');
set local role authenticated;
with r as (
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         st_setsrid(st_makepoint(30.0950, -2.1500), 4326)::geography, 'Nyamata',
         st_setsrid(st_makepoint(30.0937, -1.9355), 4326)::geography, 'Kacyiru',
         now() + x.wait, 4, 0
    from (values (interval '1 day'), (interval '10 minutes')) x(wait)
  returning id, departure_at
)
insert into ids select case row_number() over (order by departure_at desc) when 1 then 'later' else 'trip' end, id from r;
reset role;

-- 1. Joining with two seats ---------------------------------------------------------------------
select pg_temp.as_user('c1');
set local role authenticated;
select is((select (per_seat_rwf, total_rwf, seats_left)::text from public.join_quote(pg_temp.id('later'), 2)),
          format('(%s,%s,4)', public.fuel_share(pg_temp.cost(pg_temp.id('later')), 2),
                              public.fuel_share(pg_temp.cost(pg_temp.id('later')), 2) * 2),
  'join_quote gives the per-seat share for 2 seats and the total');
select throws_ok($$select public.book_ride(pg_temp.id('later'), 0)$$, '23514', 'Choose 1 to 7 seats', 'zero seats are refused');
insert into ids select 'amy', booking_id from public.book_ride(pg_temp.id('later'), 2);
reset role;

select is((select seats_booked from public.rides where id = pg_temp.id('later')), 2, 'two seats are taken');
select is((select quoted_share_rwf from public.bookings where id = pg_temp.id('amy')),
          public.fuel_share(pg_temp.cost(pg_temp.id('later')), 2), 'the quote is per seat, for 2 people sharing');

-- 2. Not more seats than are left ----------------------------------------------------------------
select pg_temp.as_user('c2');
set local role authenticated;
select throws_ok($$select public.book_ride(pg_temp.id('later'), 3)$$, '23514', 'Only 2 seats left on this ride',
  'asking for more seats than are left says how many are left');
insert into ids select 'ben', booking_id from public.book_ride(pg_temp.id('later'), 2);
reset role;
select pg_temp.as_user('c3');
set local role authenticated;
select throws_ok($$select public.book_ride(pg_temp.id('later'))$$, '23514', 'This ride is full', 'a full ride is full');
reset role;

-- 3. Shares: per seat, totals per booking, never more than the fuel cost --------------------------
select is(public.rider_share(pg_temp.id('amy')),
          public.fuel_share(pg_temp.cost(pg_temp.id('later')), 4) * 2,
  'Amy now pays the share for 4 people, for her 2 seats');
select ok((select sum(public.rider_share(b.id)) from public.bookings b where b.ride_id = pg_temp.id('later') and b.status = 'booked')
          <= pg_temp.cost(pg_temp.id('later')),
  'riders together never pay more than the fuel cost');
select is((select amount_rwf from public.notifications
            where user_id = '00000000-0000-0000-0000-0000000000c1' and kind = 'share_dropped'),
          public.fuel_share(pg_temp.cost(pg_temp.id('later')), 4) * 2,
  'Amy is told her new total when Ben joins');

select pg_temp.as_user('c0');
set local role authenticated;
select is((select seats from public.ride_riders(pg_temp.id('later')) where booking_id = pg_temp.id('amy')), 2,
  'the driver sees how many seats each rider took');
reset role;
select pg_temp.as_user('c1');
set local role authenticated;
select is((select (seats, share_rwf)::text from public.my_bookings() where booking_id = pg_temp.id('amy')),
          format('(2,%s)', public.fuel_share(pg_temp.cost(pg_temp.id('later')), 4) * 2),
  'Your trips shows the seats and the total');

-- 4. Leaving gives the seats back; Amy's share never rises above her quote ----------------------------
select public.cancel_booking(pg_temp.id('amy'));
reset role;
select is((select seats_booked from public.rides where id = pg_temp.id('later')), 2, 'leaving gives back both seats');
select is(public.rider_share(pg_temp.id('ben')), public.fuel_share(pg_temp.cost(pg_temp.id('later')), 4) * 2,
  'Ben still pays no more than his quote after Amy leaves');

-- 5. The trip: boarded seats share; no-shows owe nothing ------------------------------------------------
select pg_temp.as_user('c1');
set local role authenticated;
insert into ids select 'amy_trip', booking_id from public.book_ride(pg_temp.id('trip'), 2);
reset role;
select pg_temp.as_user('c3');
set local role authenticated;
insert into ids select 'cal_trip', booking_id from public.book_ride(pg_temp.id('trip'), 1);
reset role;

create temp table amy_pin as select pin from public.bookings where id = pg_temp.id('amy_trip');
grant select on amy_pin to authenticated;
select pg_temp.as_user('c0');
set local role authenticated;
select public.start_ride(pg_temp.id('trip'));
select is(public.board_rider(pg_temp.id('amy_trip'), (select pin from amy_pin)), 'boarded', 'one PIN boards both of Amy''s seats');
select public.end_ride(pg_temp.id('trip'));
reset role;

select is((select final_share_rwf from public.bookings where id = pg_temp.id('amy_trip')),
          -- Her quote (she joined first: 2 people) and the share for the 2 seats on board.
          least((select quoted_share_rwf from public.bookings where id = pg_temp.id('amy_trip')),
                public.fuel_share(pg_temp.cost(pg_temp.id('trip')), 2)) * 2,
  'Amy owes the share for the 2 seats on board (never above her quote), times 2');
select is((select final_share_rwf from public.bookings where id = pg_temp.id('cal_trip')), null,
  'Cal never boarded: he owes nothing');
select ok((select sum(final_share_rwf) from public.bookings where ride_id = pg_temp.id('trip')) <= pg_temp.cost(pg_temp.id('trip')),
  'what boarded riders owe is never more than the fuel cost');
select is((select amount_rwf from public.commission_charges where booking_id = pg_temp.id('amy_trip')),
          (select final_share_rwf * 10 / 100 from public.bookings where id = pg_temp.id('amy_trip')),
  'KAB counts 10 % of Amy''s total, rounded down');
select is((select amount_rwf from public.notifications
            where user_id = '00000000-0000-0000-0000-0000000000c1' and kind = 'trip_ended'),
          (select final_share_rwf from public.bookings where id = pg_temp.id('amy_trip')),
  'Amy is told her total at the end of the trip');

-- 6. Old calls still work -----------------------------------------------------------------------------
select is((select column_default from information_schema.columns where table_name = 'bookings' and column_name = 'seats'),
          '1', 'a booking is one seat unless the rider asks for more');

select * from finish();
rollback;
