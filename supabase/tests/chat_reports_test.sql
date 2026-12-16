-- KAB — group chat per ride, and reporting a user (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(24);

-- Driver Dan, riders Rae and Ray (joined), outsider Oto, admin Ada.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000d0', '+250780000700'),
  ('00000000-0000-0000-0000-0000000000d1', '+250780000701'),
  ('00000000-0000-0000-0000-0000000000d2', '+250780000702'),
  ('00000000-0000-0000-0000-0000000000d3', '+250780000703'),
  ('00000000-0000-0000-0000-0000000000d4', '+250780000704');
update public.profiles set first_name = 'Dan' where id = '00000000-0000-0000-0000-0000000000d0';
update public.profiles set first_name = 'Rae' where id = '00000000-0000-0000-0000-0000000000d1';
update public.profiles set first_name = 'Ray' where id = '00000000-0000-0000-0000-0000000000d2';
update public.profiles set first_name = 'Oto' where id = '00000000-0000-0000-0000-0000000000d3';
update public.profiles set first_name = 'Ada', is_admin = true where id = '00000000-0000-0000-0000-0000000000d4';
insert into public.drivers (user_id, licence_number, status) values ('00000000-0000-0000-0000-0000000000d0', 'RW-D0', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000d0', 'RAD 700 D', 'Kia Picanto', 'White', 3);
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000d0';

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

select pg_temp.as_user('d0');
set local role authenticated;
with r as (
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf)
  values (auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
          st_setsrid(st_makepoint(30.1035, -1.9706), 4326), 'Kicukiro',
          st_setsrid(st_makepoint(30.0937, -1.9355), 4326), 'Kacyiru', now() + interval '1 day', 3, 0)
  returning id
)
insert into ids select 'ride', id from r;
select pg_temp.as_user('d1');
select public.book_ride(pg_temp.id('ride'));
select pg_temp.as_user('d2');
select public.book_ride(pg_temp.id('ride'));

-- 1. Who may write and read ------------------------------------------------------------------
select pg_temp.as_user('d1');
select lives_ok($$ select public.send_ride_message(pg_temp.id('ride'), '  I am at the gate  ') $$,
                'a rider in the ride can write in its chat');
select pg_temp.as_user('d0');
select lives_ok($$ select public.send_ride_message(pg_temp.id('ride'), 'Leaving in 5 minutes') $$,
                'the driver can write in the chat');
select pg_temp.as_user('d3');
select throws_ok($$ select public.send_ride_message(pg_temp.id('ride'), 'hello') $$, '42501', null,
                 'someone not in the ride cannot write');
select is((select count(*)::int from public.ride_messages), 0, 'someone not in the ride sees no messages');
select is((select count(*)::int from public.ride_chat(pg_temp.id('ride'))), 0, '...not even through ride_chat()');
select is((select count(*)::int from public.ride_members(pg_temp.id('ride'))), 0, '...nor who is in the ride');

select pg_temp.as_user('d2');
select is((select string_agg(first_name || ':' || body, ' | ' order by created_at, message_id)
             from public.ride_chat(pg_temp.id('ride'))),
          'Rae:I am at the gate | Dan:Leaving in 5 minutes',
          'riders read the chat with first names; spaces around a message are trimmed');
select is((select count(*)::int from public.ride_chat(pg_temp.id('ride')) where is_driver), 1,
          'the driver''s messages are marked');
select is((select string_agg(first_name, ',') from public.ride_members(pg_temp.id('ride'))), 'Dan,Rae,Ray',
          'members: the driver first, then riders by first name');
select ok(not exists (select 1 from information_schema.columns
                       where table_name = 'ride_chat' and column_name ilike '%phone%'),
          'no phone numbers in the chat');
select throws_ok($$ select public.send_ride_message(pg_temp.id('ride'), '   ') $$, '23514', null,
                 'an empty message is refused');
select throws_ok($$ select public.send_ride_message(pg_temp.id('ride'), repeat('a', 501)) $$, '23514', null,
                 'a message over 500 characters is refused');
select throws_ok($$ insert into public.ride_messages (ride_id, sender_id, body)
                    values (pg_temp.id('ride'), auth.uid(), 'sneaky') $$, '42501', null,
                 'nobody inserts messages directly');

-- A rider who leaves no longer sees the chat.
select public.cancel_booking((select id from public.bookings where rider_id = auth.uid() and ride_id = pg_temp.id('ride')));
select is((select count(*)::int from public.ride_chat(pg_temp.id('ride'))), 0, 'a rider who left no longer reads the chat');
select throws_ok($$ select public.send_ride_message(pg_temp.id('ride'), 'still here?') $$, '42501', null,
                 '...nor writes in it');

-- 2. Reports -------------------------------------------------------------------------------------
select pg_temp.as_user('d1');
select lives_ok($$ insert into ids values ('report', public.report_user(pg_temp.uid('d0'), pg_temp.id('ride'), 'unsafe_driving', 'Drove too fast')) $$,
                'a rider reports the driver of their ride');
select throws_ok($$ select public.report_user(pg_temp.uid('d1'), pg_temp.id('ride'), 'other') $$, 'P0001',
                 'You cannot report yourself', 'nobody reports themselves');
select throws_ok($$ select public.report_user(pg_temp.uid('d3'), pg_temp.id('ride'), 'other') $$, '42501', null,
                 'you can only report people from your rides');
select pg_temp.as_user('d2');
select lives_ok($$ select public.report_user(pg_temp.uid('d0'), pg_temp.id('ride'), 'harassment') $$,
                'a rider who left the ride can still report its driver');
select pg_temp.as_user('d0');
select is((select count(*)::int from public.reports), 0, 'the reported driver cannot see the reports');
select is((select count(*)::int from public.open_reports()), 0, '...nor the admin list');
select throws_ok($$ insert into public.reports (reporter_id, reported_id, reason)
                    values (auth.uid(), pg_temp.uid('d1'), 'other') $$, '42501', null,
                 'nobody inserts reports directly');

select pg_temp.as_user('d4');  -- Ada, admin
-- Both reports were made in this one transaction, so they share created_at: sort by name.
select is((select string_agg(reporter_first_name || '>' || reported_first_name || ':' || reason, ', ' order by reporter_first_name)
             from public.open_reports()),
          'Rae>Dan:unsafe_driving, Ray>Dan:harassment', 'admins see open reports with first names');
select public.resolve_report(pg_temp.id('report'), 'Spoke with the driver');
select is((select count(*)::int from public.open_reports()), 1, 'a resolved report leaves the open list');

select * from finish();
rollback;
