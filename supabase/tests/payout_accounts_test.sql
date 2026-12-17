-- KAB — how riders pay their driver: MoMo numbers, bank accounts and cash (pgTAP).
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(21);

-- Driver Tom; riders Ann (boards) and Bob (no-show); another driver Dan; Oli, who isn't a driver.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000e0', '+250780000950'),
  ('00000000-0000-0000-0000-0000000000e1', '+250780000951'),
  ('00000000-0000-0000-0000-0000000000e2', '+250780000952'),
  ('00000000-0000-0000-0000-0000000000e3', '+250780000953'),
  ('00000000-0000-0000-0000-0000000000e4', '+250780000954');
update public.profiles set first_name = 'Tom' where id = '00000000-0000-0000-0000-0000000000e0';
update public.profiles set first_name = 'Ann' where id = '00000000-0000-0000-0000-0000000000e1';
update public.profiles set first_name = 'Bob' where id = '00000000-0000-0000-0000-0000000000e2';
update public.profiles set first_name = 'Dan' where id = '00000000-0000-0000-0000-0000000000e3';
update public.profiles set first_name = 'Oli' where id = '00000000-0000-0000-0000-0000000000e4';
insert into public.drivers (user_id, licence_number, status) values
  ('00000000-0000-0000-0000-0000000000e0', 'RW-E0', 'approved'),
  ('00000000-0000-0000-0000-0000000000e3', 'RW-E3', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000e0', 'RAE 950 E', 'Toyota Noah', 'Silver', 4);
-- New applications always start as pending (a trigger), so approve them afterwards.
update public.drivers set status = 'approved' where user_id in ('00000000-0000-0000-0000-0000000000e0', '00000000-0000-0000-0000-0000000000e3');

-- Riders pay in this test (not the free beta).
update public.settings set min_notice_minutes = 0, collect_fuel_shares = true, trip_start_early_minutes = 15;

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
create or replace function pg_temp.options(who text) returns integer language sql as $$
  select count(*)::integer from public.trip_payment_options(pg_temp.id(who));
$$;

-- Tom's ride leaves in 10 minutes; Ann and Bob join.
select pg_temp.as_user('e0');
set local role authenticated;
with r as (
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
         st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography, 'Remera',
         now() + interval '10 minutes', 4, 0
  returning id)
insert into ids select 'ride', id from r;
select pg_temp.as_user('e1');
insert into ids select 'ann', booking_id from public.book_ride(pg_temp.id('ride'));
select pg_temp.as_user('e2');
insert into ids select 'bob', booking_id from public.book_ride(pg_temp.id('ride'));
reset role;

-- 1. Adding accounts ---------------------------------------------------------------------------------
select pg_temp.as_user('e4');
set local role authenticated;
select throws_ok($$ insert into public.payout_accounts (kind, account_name, account_number)
                    values ('momo', 'Oli', '0781234567') $$, '42501', null, 'someone who is not a driver cannot add an account');
select throws_ok($$ select public.set_accepts_cash(false) $$, '42501', null, '...nor change cash');

select pg_temp.as_user('e0');
select lives_ok($$ insert into public.payout_accounts (kind, account_name, account_number)
                   values ('momo', 'Tom Habimana', '0781234567') $$, 'a driver adds a MoMo number');
select throws_ok($$ insert into public.payout_accounts (kind, account_name, account_number)
                    values ('momo', 'Tom', '+250 781 234') $$, '23514', null, 'a MoMo number must look like 07XXXXXXXX');
select throws_ok($$ insert into public.payout_accounts (kind, account_name, account_number)
                    values ('bank', 'Tom', '00012345678') $$, '23514', null, 'a bank account needs the bank''s name');
select throws_ok($$ insert into public.payout_accounts (kind, bank_name, account_name, account_number)
                    values ('momo', 'BK', 'Tom', '0781234568') $$, '23514', null, 'a MoMo number has no bank name');
select lives_ok($$ insert into public.payout_accounts (kind, bank_name, account_name, account_number)
                   values ('bank', 'Bank of Kigali', 'Tom Habimana', '00012345678') $$, 'a driver adds a bank account');
select throws_ok($$ insert into public.payout_accounts (driver_id, kind, account_name, account_number)
                    values (pg_temp.uid('e3'), 'momo', 'Dan', '0791234567') $$, '42501', null,
                 'a driver cannot add an account for another driver');
select is((select count(*)::integer from public.payout_accounts), 2, 'the driver sees his two accounts');
insert into public.payout_accounts (kind, account_name, account_number)
  values ('momo', 'Tom', '0721234567'), ('momo', 'Tom', '0731234567'), ('momo', 'Tom', '0791234567');
select throws_ok($$ insert into public.payout_accounts (kind, account_name, account_number)
                    values ('momo', 'Tom', '0781111111') $$, '42501', null, 'at most 5 accounts');
delete from public.payout_accounts where account_number in ('0721234567', '0731234567', '0791234567');
select is((select count(*)::integer from public.payout_accounts), 2, 'a driver deletes his own accounts');

select pg_temp.as_user('e3');
select is((select count(*)::integer from public.payout_accounts), 0, 'another driver sees none of them');
reset role;
set local role anon;
select throws_ok($$ select * from public.payout_accounts $$, '42501', null, 'the public cannot read them');
reset role;

-- 2. What riders see ------------------------------------------------------------------------------------
select pg_temp.as_user('e1');
set local role authenticated;
select is(pg_temp.options('ann'), 0, 'nothing shown before the trip');
reset role;

-- Tom starts the trip, boards Ann (Bob never comes) and ends it.
select pg_temp.as_user('e0');
create temp table ann_pin as select pin from public.bookings where id = pg_temp.id('ann');
grant select on ann_pin to authenticated;
set local role authenticated;
select public.start_ride(pg_temp.id('ride'));
select public.board_rider(pg_temp.id('ann'), (select pin from ann_pin));
select public.end_ride(pg_temp.id('ride'));

select pg_temp.as_user('e1');
select is((select string_agg(kind || ':' || coalesce(bank_name || '/', '') || coalesce(account_number, '-'), ', ')
             from public.trip_payment_options(pg_temp.id('ann'))),
          'momo:0781234567, bank:Bank of Kigali/00012345678, cash:-',
          'after the trip, the rider who boarded sees MoMo, bank and cash');
select pg_temp.as_user('e2');
select is(pg_temp.options('bob'), 0, 'a no-show sees nothing (owes nothing)');
select pg_temp.as_user('e4');
select is(pg_temp.options('ann'), 0, 'someone else cannot see them through another rider''s booking');

select pg_temp.as_user('e0');
select public.set_accepts_cash(false);
select is(public.my_accepts_cash(), false, 'the driver turns cash off');
select pg_temp.as_user('e1');
select is(pg_temp.options('ann'), 2, '...and the rider no longer sees cash');

select pg_temp.as_user('e0');
select lives_ok($$ select public.confirm_payment(pg_temp.id('ann'), 'bank') $$, 'the driver marks a bank transfer paid');
select pg_temp.as_user('e1');
select is(pg_temp.options('ann'), 0, 'once paid, the accounts are no longer shown');
reset role;

select * from finish();
rollback;
