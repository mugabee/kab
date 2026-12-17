-- KAB — ride alerts, unread chat counts, ride points in my_bookings() (pgTAP).
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(20);

-- Drivers Tom (a woman, so she can offer women-only rides) and Dan; riders Ann (woman) and Bob.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000e0', '250780000970'),
  ('00000000-0000-0000-0000-0000000000e1', '250780000971'),
  ('00000000-0000-0000-0000-0000000000e2', '250780000972'),
  ('00000000-0000-0000-0000-0000000000e3', '250780000973');
update public.profiles set first_name = 'Tom', gender = 'female' where id = '00000000-0000-0000-0000-0000000000e0';
update public.profiles set first_name = 'Ann', gender = 'female' where id = '00000000-0000-0000-0000-0000000000e1';
update public.profiles set first_name = 'Bob', gender = 'male' where id = '00000000-0000-0000-0000-0000000000e2';
update public.profiles set first_name = 'Dan' where id = '00000000-0000-0000-0000-0000000000e3';
insert into public.drivers (user_id, licence_number) values
  ('00000000-0000-0000-0000-0000000000e0', 'RW-E0'),
  ('00000000-0000-0000-0000-0000000000e3', 'RW-E3');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats) values
  ('00000000-0000-0000-0000-0000000000e0', 'RAE 970 E', 'Toyota Noah', 'Silver', 4),
  ('00000000-0000-0000-0000-0000000000e3', 'RAE 973 E', 'Suzuki Swift', 'Red', 3);
update public.drivers set status = 'approved'
 where user_id in ('00000000-0000-0000-0000-0000000000e0', '00000000-0000-0000-0000-0000000000e3');
update public.settings set min_notice_minutes = 0, match_radius_m = 1000, match_window_minutes = 30,
                           commission_collect_at_rwf = 25000;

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
-- The signed-in driver posts Kicukiro → Remera (or back) at a given time.
create or replace function pg_temp.post(at timestamptz, back boolean default false, women boolean default false)
returns uuid language sql as $$
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf, women_only)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         case when back then st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography
              else st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography end, 'A',
         case when back then st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography
              else st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography end, 'B',
         at, 3, 0, women
  returning id;
$$;
create or replace function pg_temp.alerts_for(who text) returns integer language sql security definer as $$
  select count(*)::integer from public.notifications where user_id = pg_temp.uid(who) and kind = 'ride_alert';
$$;
-- Tomorrow 07:30 Kigali time.
create temp table t as select ((date_trunc('day', now() at time zone 'Africa/Kigali') + interval '1 day 7 hours 30 minutes')
                               at time zone 'Africa/Kigali') as at;
grant select on t to authenticated;

-- Ann asks to be told about rides near Kicukiro → Remera around 07:30.
select pg_temp.as_user('e1');
set local role authenticated;
select lives_ok($$ select public.create_ride_alert('Kicukiro stop', -1.9710, 30.1030, 'Remera stop', -1.9445, 30.1120,
                                                   (select at from t)) $$, 'Ann creates a ride alert');
select is((select count(*)::int from public.my_ride_alerts()), 1, 'she sees it');
select is((select leave_minute::int from public.my_ride_alerts()), 450, '...kept as 07:30 Kigali time');

-- Tom posts a ride on her route at 07:40 (tomorrow; any day counts).
select pg_temp.as_user('e0');
insert into ids values ('tom1', pg_temp.post((select at from t) + interval '10 minutes'));
reset role;
select is(pg_temp.alerts_for('e1'), 1, 'Ann is told');
select is((select actor_name from public.notifications where user_id = pg_temp.uid('e1') and kind = 'ride_alert'),
  'Tom', '...who posted it');

-- More of Tom's dates within the hour (a repeating ride) don't tell her again.
select pg_temp.as_user('e0');
set local role authenticated;
select pg_temp.post((select at from t) + interval '1 day');
select pg_temp.post((select at from t) + interval '2 days');
reset role;
select is(pg_temp.alerts_for('e1'), 1, 'one alert per driver per hour');

-- Dan: the wrong direction, then the wrong time, then a good one.
select pg_temp.as_user('e3');
set local role authenticated;
select pg_temp.post((select at from t), back => true);
select pg_temp.post((select at from t) + interval '2 hours');
reset role;
select is(pg_temp.alerts_for('e1'), 1, 'not for the other direction or another time');
select pg_temp.as_user('e3');
set local role authenticated;
select pg_temp.post((select at from t) - interval '25 minutes');
reset role;
select is(pg_temp.alerts_for('e1'), 2, 'Dan''s ride within 30 minutes counts');

-- Bob's alert: women-only rides are not for him; expired alerts tell nobody.
select pg_temp.as_user('e2');
set local role authenticated;
select public.create_ride_alert('Kicukiro', -1.9706, 30.1035, 'Remera', -1.9440, 30.1127, (select at from t));
select pg_temp.as_user('e0');
select pg_temp.post((select at from t) + interval '3 days', women => true);
reset role;
select is(pg_temp.alerts_for('e2'), 0, 'a women-only ride is not offered to Bob');
update public.ride_alerts set expires_at = now() - interval '1 minute' where user_id = pg_temp.uid('e2');
select pg_temp.as_user('e3');
set local role authenticated;
select pg_temp.post((select at from t) + interval '3 days');
reset role;
select is(pg_temp.alerts_for('e2'), 0, 'an expired alert tells nobody');

-- Limits and privacy.
select pg_temp.as_user('e1');
set local role authenticated;
select public.create_ride_alert('X', -1.9, 30.0, 'Y', -1.8, 30.1, now()) from generate_series(1, 4);
select throws_ok($$ select public.create_ride_alert('X', -1.9, 30.0, 'Y', -1.8, 30.1, now()) $$, '23514', null,
  'up to 5 active alerts');
select throws_ok($$ insert into public.ride_alerts (user_id, pickup_name, pickup, dropoff_name, dropoff, leave_minute)
                   values (auth.uid(), 'x', 'POINT(30 -1.9)', 'y', 'POINT(30 -1.8)', 0) $$, '42501', null,
  'alerts are written only through create_ride_alert()');
select is((select pickup_name from public.alert_search_for_ride(pg_temp.id('tom1'))), 'Kicukiro stop',
  'the alert opens the search for its route');
select is((select leave_at from public.alert_search_for_ride(pg_temp.id('tom1'))),
  (select departure_at from public.rides where id = pg_temp.id('tom1')), '...at the ride''s time');
select pg_temp.as_user('e2');
select is((select count(*)::int from public.ride_alerts where user_id = pg_temp.uid('e1')), 0,
  'Bob cannot read Ann''s alerts');

-- Unread chat: Ann joins Tom's ride; Tom writes.
select pg_temp.as_user('e1');
select public.book_ride(pg_temp.id('tom1'));
select pg_temp.as_user('e0');
select public.send_ride_message(pg_temp.id('tom1'), 'I wait at the petrol station');
select public.send_ride_message(pg_temp.id('tom1'), 'White Noah');
select is((select count(*)::int from public.my_unread_chats()), 0, 'his own messages are not unread for Tom');
select pg_temp.as_user('e1');
select is((select unread from public.my_unread_chats() where ride_id = pg_temp.id('tom1')), 2, 'Ann has 2 unread');
select public.mark_chat_read(pg_temp.id('tom1'));
select is((select count(*)::int from public.my_unread_chats()), 0, 'opening the chat reads them');
select pg_temp.as_user('e2');
select throws_ok($$ select public.mark_chat_read(pg_temp.id('tom1')) $$, '42501', null,
  'only people on the ride');

-- "Find this trip again" needs the ride's points.
select pg_temp.as_user('e1');
select is((select round(pickup_lat::numeric, 4) from public.my_bookings() where ride_id = pg_temp.id('tom1')),
  -1.9706, 'my_bookings() gives the ride''s pickup point');
reset role;

select * from finish();
rollback;
