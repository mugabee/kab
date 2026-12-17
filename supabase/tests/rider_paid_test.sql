-- KAB — "I've paid" (pgTAP). Run with: supabase test db
-- A rider says they paid; the driver is told; only the driver's confirmation counts.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(13);

-- Driver Tom; riders Ann and Bob (board) and Cat (no-show); admin Ada; another driver Dan.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000c0', '+250780000960'),
  ('00000000-0000-0000-0000-0000000000c1', '+250780000961'),
  ('00000000-0000-0000-0000-0000000000c2', '+250780000962'),
  ('00000000-0000-0000-0000-0000000000c3', '+250780000963'),
  ('00000000-0000-0000-0000-0000000000c4', '+250780000964'),
  ('00000000-0000-0000-0000-0000000000c5', '+250780000965');
update public.profiles set first_name = 'Tom' where id = '00000000-0000-0000-0000-0000000000c0';
update public.profiles set first_name = 'Ann' where id = '00000000-0000-0000-0000-0000000000c1';
update public.profiles set first_name = 'Bob' where id = '00000000-0000-0000-0000-0000000000c2';
update public.profiles set first_name = 'Cat' where id = '00000000-0000-0000-0000-0000000000c3';
update public.profiles set first_name = 'Ada', is_admin = true where id = '00000000-0000-0000-0000-0000000000c4';
update public.profiles set first_name = 'Dan' where id = '00000000-0000-0000-0000-0000000000c5';
insert into public.drivers (user_id, licence_number) values
  ('00000000-0000-0000-0000-0000000000c0', 'RW-C0'),
  ('00000000-0000-0000-0000-0000000000c5', 'RW-C5');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000c0', 'RAC 960 C', 'Toyota Noah', 'Silver', 4);
-- Approve after adding the car (a car added later waits for review).
update public.drivers set status = 'approved'
 where user_id in ('00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c5');

-- Riders pay in this test, and KAB collects from the first franc (to test blocking).
update public.settings set min_notice_minutes = 0, collect_fuel_shares = true, trip_start_early_minutes = 15,
                           commission_pct = 10, commission_collect_at_rwf = 25000;

create temp table ids (name text primary key, id uuid);
grant select, insert on ids to authenticated;
create or replace function pg_temp.as_user(who text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', who), true);
$$;
create or replace function pg_temp.id(name text) returns uuid language sql as $$
  select id from ids where ids.name = id.name;
$$;
create or replace function pg_temp.uid(who text) returns uuid language sql as $$
  select format('00000000-0000-0000-0000-0000000000%s', who)::uuid;
$$;
-- Tom posts a ride leaving in 10 minutes (as himself).
create or replace function pg_temp.post_ride() returns uuid language sql as $$
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
         st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography, 'Remera',
         now() + interval '10 minutes', 4, 0
  returning id;
$$;

select pg_temp.as_user('c0');
set local role authenticated;
insert into ids values ('ride', pg_temp.post_ride());
select pg_temp.as_user('c1');
insert into ids select 'ann', booking_id from public.book_ride(pg_temp.id('ride'));
select pg_temp.as_user('c2');
insert into ids select 'bob', booking_id from public.book_ride(pg_temp.id('ride'));
select pg_temp.as_user('c3');
insert into ids select 'cat', booking_id from public.book_ride(pg_temp.id('ride'));
reset role;
create temp table pins as select i.name, b.pin from ids i join public.bookings b on b.id = i.id;
grant select on pins to authenticated;

create or replace function pg_temp.notes() returns integer language sql as $$
  select count(*)::integer from public.notifications
  where user_id = pg_temp.uid('c0') and kind = 'rider_paid';
$$;

-- Before the trip ends there is nothing to pay.
select pg_temp.as_user('c1');
set local role authenticated;
select throws_ok($$ select public.rider_paid(pg_temp.id('ann'), 'momo') $$, '23514', null,
  'nothing to say before the trip ends');
reset role;

-- Tom runs the trip: Ann and Bob board, Cat doesn't come.
select pg_temp.as_user('c0');
set local role authenticated;
select public.start_ride(pg_temp.id('ride'));
select public.board_rider(pg_temp.id('ann'), (select pin from pins where name = 'ann'));
select public.board_rider(pg_temp.id('bob'), (select pin from pins where name = 'bob'));
select public.end_ride(pg_temp.id('ride'));
reset role;

select pg_temp.as_user('c1');
set local role authenticated;
select lives_ok($$ select public.rider_paid(pg_temp.id('ann'), 'momo') $$, 'Ann says she paid by MoMo');
select is((select rider_paid_method from public.my_bookings() where booking_id = pg_temp.id('ann')), 'momo',
  'she sees what she said');
select is((select paid_method from public.my_bookings() where booking_id = pg_temp.id('ann')), null,
  'it is not counted as paid until Tom confirms');
select lives_ok($$ select public.rider_paid(pg_temp.id('ann'), 'cash') $$, 'she can correct the method');
select throws_ok($$ select public.rider_paid(pg_temp.id('ann'), 'gold') $$, '23514', null, 'only MoMo, bank or cash');
reset role;
select is(pg_temp.notes(), 1, 'Tom is told once');
select is((select amount_rwf from public.notifications where user_id = pg_temp.uid('c0') and kind = 'rider_paid'),
  (select final_share_rwf from public.bookings where id = pg_temp.id('ann')), '...with the amount');

-- Others can't say it for her; a no-show has nothing to pay.
select pg_temp.as_user('c2');
set local role authenticated;
select throws_ok($$ select public.rider_paid(pg_temp.id('ann'), 'momo') $$, 'P0002', null,
  'Bob cannot say Ann paid');
select pg_temp.as_user('c3');
select throws_ok($$ select public.rider_paid(pg_temp.id('cat'), 'momo') $$, '23514', null,
  'a rider who never boarded has nothing to pay');

-- Tom sees it next to Ann, and confirms.
select pg_temp.as_user('c0');
select is((select rider_paid_method from public.ride_riders(pg_temp.id('ride')) where booking_id = pg_temp.id('ann')),
  'cash', 'Tom sees what Ann said');
select public.confirm_payment(pg_temp.id('ann'), 'cash');
select pg_temp.as_user('c1');
select lives_ok($$ select public.rider_paid(pg_temp.id('ann'), 'cash') $$, 'saying it again after Tom confirmed does nothing');
reset role;
select is(pg_temp.notes(), 1, '...and tells Tom nothing new');

select * from finish();
rollback;
