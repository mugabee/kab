-- KAB — wallet (pgTAP). Run with: supabase test db
-- The wallet only adds up what trips recorded; each person sees only their own money.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(16);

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

-- Tom runs the trip: Ann and Bob board, Cat doesn't come. Ann pays by MoMo; Bob not yet.
select pg_temp.as_user('c0');
set local role authenticated;
select public.start_ride(pg_temp.id('ride'));
select public.board_rider(pg_temp.id('ann'), (select pin from pins where name = 'ann'));
select public.board_rider(pg_temp.id('bob'), (select pin from pins where name = 'bob'));
select public.end_ride(pg_temp.id('ride'));
select public.confirm_payment(pg_temp.id('ann'), 'momo');
reset role;
-- An admin records 20 RWF paid by Tom to KAB.
select pg_temp.as_user('c4');
set local role authenticated;
select public.record_commission_payment(pg_temp.uid('c0'), 20, 'momo');
reset role;

create temp table money as
  select (select final_share_rwf from public.bookings where id = pg_temp.id('ann')) as ann,
         (select final_share_rwf from public.bookings where id = pg_temp.id('bob')) as bob,
         (select sum(amount_rwf)::integer from public.commission_charges where ride_id = pg_temp.id('ride')) as kab;
grant select on money to authenticated;
select ok((select ann > 0 and bob > 0 and kab > 0 from money), 'the trip had a travel cost and a commission');

-- Ann (paid)
select pg_temp.as_user('c1');
set local role authenticated;
select is((select count(*)::integer from public.my_payments()), 1, 'Ann sees her trip');
select is((select amount_rwf from public.my_payments()), (select ann from money), '...with what she owed');
select is((select paid_method from public.my_payments()), 'momo', '...paid by MoMo');
select is((select owe_now_rwf from public.wallet_summary()), 0, 'Ann owes nothing now');
select is((select paid_this_month_rwf from public.wallet_summary()), (select ann from money), 'paid this month');
select is((select count(*)::integer from public.my_earnings()), 0, 'riders have no earnings');

-- Bob (not paid yet)
select pg_temp.as_user('c2');
select is((select owe_now_rwf from public.wallet_summary()), (select bob from money), 'Bob still owes his share');
select is((select paid_at from public.my_payments()), null, '...and it shows as not paid');

-- Cat (no-show)
select pg_temp.as_user('c3');
select is((select count(*)::integer from public.my_payments()), 0, 'a rider who never boarded owes nothing');

-- Tom (driver)
select pg_temp.as_user('c0');
select results_eq(
  $$ select seats_boarded, due_rwf, received_rwf, commission_rwf from public.my_earnings() $$,
  $$ select 2, ann + bob, ann, kab from money $$,
  'Tom sees the trip: 2 riders, what they owed, what he received, KAB''s share');
select results_eq(
  $$ select received_this_month_rwf, still_due_from_riders_rwf, commission_owed_rwf from public.wallet_summary() $$,
  $$ select ann, bob, kab - 20 from money $$,
  'Tom''s totals: received, still due from riders, what he owes KAB after paying 20');
select is((select amount_rwf from public.my_commission_payments()), 20, 'Tom sees his payment to KAB');

-- Dan (another driver) sees none of it
select pg_temp.as_user('c5');
select is((select count(*)::integer from public.my_earnings()), 0, 'another driver sees nothing');
select is((select commission_owed_rwf from public.wallet_summary()), 0, '...and owes nothing');
reset role;

set local role anon;
select throws_ok($$ select * from public.wallet_summary() $$, '42501', null, 'signed-out people cannot read wallets');
reset role;

select * from finish();
rollback;
