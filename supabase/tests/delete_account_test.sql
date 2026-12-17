-- KAB — "Delete my account" (pgTAP). Run with: supabase test db
-- Personal data is erased and sign-in is impossible; trips and money records stay.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(23);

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


-- Ann can't delete her account during the trip.
select pg_temp.as_user('c0');
set local role authenticated;
select public.start_ride(pg_temp.id('ride'));
select public.board_rider(pg_temp.id('ann'), (select pin from pins where name = 'ann'));
select pg_temp.as_user('c1');
select throws_ok($$ select public.delete_my_account() $$, 'KB003', null, 'not during a trip that has started');
select pg_temp.as_user('c0');
select throws_ok($$ select public.delete_my_account() $$, 'KB003', null, '...for the driver either');
select public.end_ride(pg_temp.id('ride'));

-- Afterwards Ann has things: a chat message, a rating comment, a saved place, an upcoming booking.
select public.send_ride_message(pg_temp.id('ride'), 'Thanks all');
select pg_temp.as_user('c1');
select public.send_ride_message(pg_temp.id('ride'), 'My number is 0788 000 000');
select public.rate_trip(pg_temp.id('ride'), pg_temp.uid('c0'), 5, 'Kind driver');
select public.save_place('home', 'Home', 'Kicukiro', -1.97, 30.10);
select pg_temp.as_user('c0');
insert into ids values ('later', pg_temp.post_ride());
update public.rides set departure_at = now() + interval '1 day' where id = pg_temp.id('later');
select pg_temp.as_user('c1');
insert into ids select 'ann_later', booking_id from public.book_ride(pg_temp.id('later'));
reset role;
select is((select seats_booked from public.rides where id = pg_temp.id('later')), 1, 'Ann booked a later ride');

-- Ann deletes her account.
select pg_temp.as_user('c1');
set local role authenticated;
select lives_ok($$ select public.delete_my_account() $$, 'Ann deletes her account');
reset role;

select is((select first_name from public.profiles where id = pg_temp.uid('c1')), null, 'her name is gone');
select ok((select is_suspended and deleted_at is not null from public.profiles where id = pg_temp.uid('c1')),
  'her profile is marked deleted and blocked');
select is((select phone from auth.users where id = pg_temp.uid('c1')), null, 'her phone number is removed');
select is((select banned_until from auth.users where id = pg_temp.uid('c1')), 'infinity'::timestamptz,
  'nobody can sign in to the account');
select is((select count(*)::int from auth.identities where user_id = pg_temp.uid('c1')), 0, 'no sign-in methods are left');
select is((select status::text from public.bookings where id = pg_temp.id('ann_later')), 'cancelled',
  'her upcoming booking is cancelled');
select is((select seats_booked from public.rides where id = pg_temp.id('later')), 0, '...and the seat is free again');
select is((select count(*)::int from public.ride_messages where sender_id = pg_temp.uid('c1')), 0, 'her messages are deleted');
select is((select count(*)::int from public.ride_messages where sender_id = pg_temp.uid('c0')), 1, 'Tom''s stay');
select is((select comment from public.ratings where rater_id = pg_temp.uid('c1')), null, 'her rating comment is erased');
select is((select stars::int from public.ratings where rater_id = pg_temp.uid('c1')), 5, '...the stars stay');
select is((select count(*)::int from public.saved_places where user_id = pg_temp.uid('c1')), 0, 'her saved places are gone');
select ok((select final_share_rwf > 0 from public.bookings where id = pg_temp.id('ann')), 'the finished trip and its amount stay');
select ok((select count(*) > 0 from public.commission_charges where driver_id = pg_temp.uid('c0')),
  'Tom''s commission for that trip stays');

-- The same phone number can sign up again, as a new person.
select lives_ok($$ insert into auth.users (id, phone) values ('00000000-0000-0000-0000-0000000000cf', '+250780000961') $$,
  'her phone number can be used for a new account');

-- Tom (a driver) deletes his: rides cancelled, riders told, documents and payment accounts gone.
insert into public.payout_accounts (driver_id, kind, account_name, account_number)
  values (pg_temp.uid('c0'), 'momo', 'Tom', '0781111111');
select pg_temp.as_user('c2');
set local role authenticated;
select public.book_ride(pg_temp.id('later'));
select pg_temp.as_user('c0');
select public.delete_my_account();
reset role;
select is((select status::text from public.rides where id = pg_temp.id('later')), 'cancelled', 'Tom''s upcoming ride is cancelled');
select is((select count(*)::int from public.notifications where user_id = pg_temp.uid('c2') and kind = 'ride_cancelled'), 1,
  'Bob is told');
select is((select count(*)::int from public.payout_accounts where driver_id = pg_temp.uid('c0')), 0, 'his payment accounts are gone');
select is((select status::text || '/' || licence_number from public.drivers where user_id = pg_temp.uid('c0')), 'rejected/deleted',
  'he can no longer drive, and his licence number is erased');

select * from finish();
rollback;
