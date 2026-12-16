-- KAB — in-app notifications (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(18);

-- Driver Nora, riders Nia, Ned and Nat.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000e0', '+250780000800'),
  ('00000000-0000-0000-0000-0000000000e1', '+250780000801'),
  ('00000000-0000-0000-0000-0000000000e2', '+250780000802'),
  ('00000000-0000-0000-0000-0000000000e3', '+250780000803');
update public.profiles set first_name = 'Nora' where id = '00000000-0000-0000-0000-0000000000e0';
update public.profiles set first_name = 'Nia'  where id = '00000000-0000-0000-0000-0000000000e1';
update public.profiles set first_name = 'Ned'  where id = '00000000-0000-0000-0000-0000000000e2';
update public.profiles set first_name = 'Nat'  where id = '00000000-0000-0000-0000-0000000000e3';
insert into public.drivers (user_id, licence_number, status) values ('00000000-0000-0000-0000-0000000000e0', 'RW-E0', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000e0', 'RAE 800 E', 'Toyota Rav4', 'Grey', 3);
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000e0';

create temp table ids (name text primary key, id uuid);
grant select, insert, update on ids to authenticated;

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
-- How many notifications of a kind a person has (read as the database owner).
create or replace function pg_temp.count(who text, k text) returns integer language sql as $$
  select count(*)::integer from public.notifications
   where user_id = pg_temp.uid(who) and kind::text = k;
$$;

-- Nora posts a ride Kicukiro -> Remera tomorrow (long enough that each new rider lowers the share).
select pg_temp.as_user('e0');
set local role authenticated;
with r as (
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
         st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography, 'Remera',
         now() + interval '1 day', 3, 0
  returning id)
insert into ids select 'ride', id from r;
reset role;

-- 1. Joining -------------------------------------------------------------------------------------
select pg_temp.as_user('e1');
set local role authenticated;
insert into ids select 'nia', booking_id from public.book_ride(pg_temp.id('ride'));
reset role;
select is(pg_temp.count('e0', 'rider_joined'), 1, 'the driver is told when a rider joins');
select is((select actor_name from public.notifications where user_id = pg_temp.uid('e0')), 'Nia',
          'the notification names the rider by first name');
select is(pg_temp.count('e1', 'share_dropped'), 0, 'the first rider gets no share notification');

select pg_temp.as_user('e2');
set local role authenticated;
insert into ids select 'ned', booking_id from public.book_ride(pg_temp.id('ride'));
reset role;
select is(pg_temp.count('e0', 'rider_joined'), 2, 'the driver is told about the second rider too');
select is(pg_temp.count('e1', 'share_dropped'), 1, 'the first rider is told their share went down');
select is((select amount_rwf from public.notifications where user_id = pg_temp.uid('e1') and kind = 'share_dropped'),
          public.rider_share(pg_temp.id('nia')), 'the notification carries the new share');
select is(pg_temp.count('e2', 'share_dropped'), 0, 'the rider who joined is not told about their own join');

-- 2. Leaving --------------------------------------------------------------------------------------
select pg_temp.as_user('e2');
set local role authenticated;
select lives_ok($$ select public.cancel_booking(pg_temp.id('ned')) $$, 'a rider can leave');
reset role;
select is(pg_temp.count('e0', 'rider_left'), 1, 'the driver is told when a rider leaves');
select is(pg_temp.count('e1', 'share_dropped'), 1, 'nobody is told about a share going up (it never does)');

-- 3. What each person may read -------------------------------------------------------------------
select pg_temp.as_user('e1');
set local role authenticated;
select is((select count(*)::integer from public.notifications), 1, 'a rider reads only their own notifications');
select is((select count(*)::integer from public.my_notifications()), 1, 'my_notifications() lists them');
select is((select pickup_label || ' -> ' || dropoff_label from public.my_notifications()), 'Kicukiro -> Remera',
          'with the ride''s places');
select throws_ok($$ insert into public.notifications (user_id, kind, ride_id)
                    values (auth.uid(), 'ride_cancelled', pg_temp.id('ride')) $$,
                 '42501', null, 'nobody can write a notification directly');
select lives_ok($$ select public.mark_notifications_read() $$, 'a user can mark their notifications read');
select ok((select bool_and(is_read) from public.my_notifications()), 'they are now read');
reset role;

-- 4. The driver cancels ---------------------------------------------------------------------------
select pg_temp.as_user('e0');
set local role authenticated;
update public.rides set status = 'cancelled' where id = pg_temp.id('ride');
reset role;
select is(pg_temp.count('e1', 'ride_cancelled'), 1, 'a booked rider is told the ride was cancelled');
select is(pg_temp.count('e2', 'ride_cancelled'), 0, 'a rider who already left is not told');

select * from finish();
rollback;
