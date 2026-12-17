-- KAB — the 10% commission drivers owe KAB on what riders pay them (pgTAP).
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(24);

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
                           commission_pct = 10, commission_collect_at_rwf = 1;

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

-- 1. Nothing is owed before the trip ends ---------------------------------------------------------------
select pg_temp.as_user('c0');
set local role authenticated;
select is((select owed_rwf from public.my_commission()), 0, 'a new driver owes nothing');
select public.start_ride(pg_temp.id('ride'));
select public.board_rider(pg_temp.id('ann'), (select pin from pins where name = 'ann'));
select public.board_rider(pg_temp.id('bob'), (select pin from pins where name = 'bob'));
select is((select owed_rwf from public.my_commission()), 0, '...nor during the trip');
select public.end_ride(pg_temp.id('ride'));
reset role;

-- 2. Counting -------------------------------------------------------------------------------------------
select is((select count(*)::integer from public.commission_charges where ride_id = pg_temp.id('ride')), 2,
          'one charge for each rider who boarded');
select is((select count(*)::integer from public.commission_charges where booking_id = pg_temp.id('cat')), 0,
          'nothing for a rider who never boarded');
select ok((select bool_and(share_rwf = b.final_share_rwf)
             from public.commission_charges c join public.bookings b on b.id = c.booking_id),
          'the charge is based on the rider''s final share');
select ok((select bool_and(amount_rwf = share_rwf * 10 / 100 and amount_rwf * 100 <= share_rwf * 10)
             from public.commission_charges),
          '10%, rounded down to a whole franc');
select is((select count(*)::integer from public.notifications
            where user_id = pg_temp.uid('c0') and kind = 'commission_due'), 1,
          'the driver is told once when he reaches the amount KAB collects');

select pg_temp.as_user('c0');
set local role authenticated;
select is((select owed_rwf from public.my_commission()),
          (select sum(amount_rwf)::integer from public.commission_charges),
          'the driver sees what he owes');
select is((select count(*)::integer from public.commission_charges), 2, 'the driver reads his own charges');
select throws_ok($$ insert into public.commission_charges (driver_id, booking_id, ride_id, share_rwf, pct, amount_rwf)
                    values (auth.uid(), pg_temp.id('cat'), pg_temp.id('ride'), 100, 10, 10) $$,
                 '42501', null, 'nobody writes charges directly');
select throws_ok($$ delete from public.commission_charges $$, '42501', null, '...or deletes them');
select throws_ok($$ select public.record_commission_payment(auth.uid(), 10, 'momo') $$, '42501', null,
                 'a driver cannot record his own payment');
select throws_ok($$ select * from public.commission_balances() $$, '42501', null, 'drivers cannot list what others owe');

-- 3. Blocking -------------------------------------------------------------------------------------------
select ok((select blocked from public.my_commission()), 'he owes the amount KAB collects: blocked');
select throws_ok($$ select pg_temp.post_ride() $$, 'KB001', null, 'a blocked driver cannot post a ride');
select throws_ok($$ insert into public.ride_series (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                                                    departure_time, repeat_days, seats_offered, trip_fare_rwf)
                    select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
                           st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
                           st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography, 'Remera',
                           '07:00', '{1,2,3,4,5}', 3, 0 $$,
                 'KB001', null, '...nor a repeating ride');

select pg_temp.as_user('c5');
select is((select count(*)::integer from public.commission_charges), 0, 'another driver sees none of it');
select is((select owed_rwf from public.my_commission()), 0, '...and owes nothing');
reset role;

-- 4. An admin records the payment ------------------------------------------------------------------------
select pg_temp.as_user('c4');
set local role authenticated;
select is((select string_agg(first_name || ':' || blocked, ', ') from public.commission_balances()), 'Tom:true',
          'admins see who owes and who is blocked');
select throws_ok($$ select public.record_commission_payment(pg_temp.uid('c0'), 1000000, 'momo') $$, '23514', null,
                 'no more than he owes');
select is(public.record_commission_payment(pg_temp.uid('c0'),
            (select owed_rwf from public.commission_balances() where first_name = 'Tom'), 'cash', 'Paid at the office'),
          0, 'paid in full: he owes nothing');
select is((select count(*)::integer from public.commission_balances()), 0, 'nobody owes anything now');

select pg_temp.as_user('c0');
select lives_ok($$ select pg_temp.post_ride() $$, 'once paid, he can post rides again');
reset role;
set local role anon;
select throws_ok($$ select * from public.commission_charges $$, '42501', null, 'the public cannot read any of it');
reset role;

select * from finish();
rollback;
