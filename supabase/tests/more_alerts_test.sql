-- KAB — alerts for applications, reports, chat and departure (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(33);

-- Driver Tom; riders Ann and Bob; admin Ada; suspended admin Sam; outsider Oli.
insert into auth.users (id, phone)
select format('00000000-0000-0000-0000-0000000000%s', w)::uuid, '+2507800009' || right(w, 1) || '0'
  from unnest(array['a0', 'a1', 'a2', 'a3', 'a4', 'a5']) w;
create or replace function pg_temp.uid(who text) returns uuid language sql as $$
  select format('00000000-0000-0000-0000-0000000000%s', who)::uuid;
$$;
update public.profiles set is_admin = false;  -- local admins must not change the counts
update public.profiles set first_name = 'Tom' where id = pg_temp.uid('a0');
update public.profiles set first_name = 'Ann' where id = pg_temp.uid('a1');
update public.profiles set first_name = 'Bob' where id = pg_temp.uid('a2');
update public.profiles set first_name = 'Ada', is_admin = true where id = pg_temp.uid('a3');
update public.profiles set first_name = 'Sam', is_admin = true, is_suspended = true where id = pg_temp.uid('a4');
update public.profiles set first_name = 'Oli' where id = pg_temp.uid('a5');
update public.settings set min_notice_minutes = 0, reminder_minutes = 30;

create temp table ids (name text primary key, id uuid);
grant select, insert on ids to authenticated;
create or replace function pg_temp.id(name text) returns uuid language sql as $$
  select id from ids where ids.name = id.name;
$$;
create or replace function pg_temp.as_user(who text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', who), true);
$$;
-- How many alerts of this kind a person has (read as postgres, past RLS).
create or replace function pg_temp.count(who text, k text) returns int language sql as $$
  select count(*)::int from public.notifications where user_id = pg_temp.uid(who) and kind::text = k;
$$;

-- 1. Applications ----------------------------------------------------------------------------------
insert into public.drivers (user_id, licence_number) values (pg_temp.uid('a0'), 'RW-A0');
select is(pg_temp.count('a3', 'new_application'), 1, 'the admin is told about a new application');
select is((select actor_name from public.notifications where user_id = pg_temp.uid('a3') and kind = 'new_application'),
          'Tom', '...with the first name of who applied');
select is(pg_temp.count('a4', 'new_application'), 0, 'a suspended admin is not told');
select is(pg_temp.count('a1', 'new_application'), 0, 'other people are not told');

select pg_temp.as_user('a3');
set local role authenticated;
select public.approve_driver(pg_temp.uid('a0'), false, 'The licence photo is blurred');
reset role;
select is(pg_temp.count('a0', 'driver_rejected'), 1, 'the driver is told the application needs changes');
update public.drivers set status = 'pending' where user_id = pg_temp.uid('a0');
select is(pg_temp.count('a3', 'new_application'), 2, 'the admin is told when it is sent again');
update public.drivers set licence_number = 'RW-A0-2' where user_id = pg_temp.uid('a0');
select is(pg_temp.count('a3', 'new_application'), 2, '...but not on every small change while it waits');
set local role authenticated;
select public.approve_driver(pg_temp.uid('a0'), true);
select public.approve_driver(pg_temp.uid('a0'), true);
reset role;
select is(pg_temp.count('a0', 'driver_approved'), 1, 'the driver is told once when approved');
select pg_temp.as_user('a0');
set local role authenticated;
select is((select count(*)::int from public.my_notifications() where kind = 'driver_approved' and ride_id is null), 1,
          'the bell shows an alert that is not about a ride');
select is((select count(*)::int from public.notifications where user_id <> auth.uid()), 0,
          'nobody reads other people''s alerts');
reset role;

-- Tom's rides: one leaving in 20 minutes, one in 3 hours, one in 20 minutes nobody joined.
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values (pg_temp.uid('a0'), 'RAF 910 A', 'Toyota Noah', 'Silver', 4);
update public.drivers set status = 'approved' where user_id = pg_temp.uid('a0');
select pg_temp.as_user('a0');
set local role authenticated;
with r as (
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
         st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography, 'Remera', now() + x.wait, 4, 0
    from (values (interval '20 minutes'), (interval '21 minutes'), (interval '3 hours')) x(wait)
  returning id, departure_at
)
insert into ids select case row_number() over (order by departure_at) when 1 then 'soon' when 2 then 'empty' else 'later' end, id from r;
select pg_temp.as_user('a1');
select public.book_ride(pg_temp.id('soon'));
select public.book_ride(pg_temp.id('later'));
select pg_temp.as_user('a2');
select public.book_ride(pg_temp.id('soon'));
reset role;

-- 2. Chat ----------------------------------------------------------------------------------------------
select pg_temp.as_user('a1');
set local role authenticated;
select public.send_ride_message(pg_temp.id('soon'), 'I am at the gate');
reset role;
select is(pg_temp.count('a0', 'chat_message') + pg_temp.count('a2', 'chat_message'), 2,
          'the driver and the other rider are told about a message');
select is(pg_temp.count('a1', 'chat_message'), 0, 'the sender is not');
select is(pg_temp.count('a5', 'chat_message'), 0, 'someone not on the ride is not');
select is((select row(actor_name, amount_rwf)::text from public.notifications
            where user_id = pg_temp.uid('a0') and kind = 'chat_message'), '(Ann,)', 'it has the sender''s name, not the message');
set local role authenticated;
select public.send_ride_message(pg_temp.id('soon'), 'Next to the shop');
select public.send_ride_message(pg_temp.id('soon'), 'In a blue jacket');
reset role;
select is(pg_temp.count('a0', 'chat_message'), 1, 'more messages give no more alerts until the person looks');
select pg_temp.as_user('a0');
set local role authenticated;
select public.mark_chat_read(pg_temp.id('soon'));
reset role;
select is((select count(*)::int from public.notifications
            where user_id = pg_temp.uid('a0') and kind = 'chat_message' and read_at is null), 0,
          'opening the chat marks its alert read');
select isnt((select read_at from public.notifications where user_id = pg_temp.uid('a0') and kind = 'chat_message'), null,
          '...and only that one is touched');
select is((select count(*)::int from public.notifications
            where user_id = pg_temp.uid('a2') and kind = 'chat_message' and read_at is null), 1,
          'Bob has not looked: his alert stays unread');
select pg_temp.as_user('a1');
set local role authenticated;
select public.send_ride_message(pg_temp.id('soon'), 'I see you');
reset role;
select is((select count(*)::int from public.notifications
            where user_id = pg_temp.uid('a0') and kind = 'chat_message' and read_at is null), 1,
          'the next message after looking gives a new alert');
select is(pg_temp.count('a0', 'chat_message'), 1, '...which replaces the old one');

-- 3. Reports ---------------------------------------------------------------------------------------------
set local role authenticated;
select public.report_user(pg_temp.uid('a0'), pg_temp.id('soon'), 'unsafe_driving');
reset role;
select is(pg_temp.count('a3', 'new_report'), 1, 'the admin is told about a new report');
select is(pg_temp.count('a0', 'new_report'), 0, 'the person reported is not');
update public.profiles set is_admin = true where id = pg_temp.uid('a0');
set local role authenticated;
select public.report_user(pg_temp.uid('a0'), pg_temp.id('soon'), 'other');
reset role;
select is(pg_temp.count('a0', 'new_report'), 0, '...not even if they are an admin');
update public.profiles set is_admin = false where id = pg_temp.uid('a0');

-- 4. Reminders ---------------------------------------------------------------------------------------------
update public.bookings set created_at = now() - interval '1 hour' where rider_id = pg_temp.uid('a1');
select public.send_ride_reminders();
select is(pg_temp.count('a0', 'driver_reminder'), 1, 'the driver is reminded of the ride that has riders');
select is((select ride_id from public.notifications where user_id = pg_temp.uid('a0') and kind = 'driver_reminder'),
          pg_temp.id('soon'), '...not of the one nobody joined, nor the one leaving later');
select is(pg_temp.count('a1', 'rider_reminder'), 1, 'the rider is reminded of the ride leaving soon');
select is(pg_temp.count('a2', 'rider_reminder'), 0, 'a rider who joined a moment ago is not');
select public.send_ride_reminders();
select is(pg_temp.count('a0', 'driver_reminder') + pg_temp.count('a1', 'rider_reminder'), 2, 'nobody is reminded twice');
update public.settings set reminder_minutes = 0;
delete from public.notifications where kind in ('driver_reminder', 'rider_reminder');
select public.send_ride_reminders();
select is(pg_temp.count('a0', 'driver_reminder') + pg_temp.count('a1', 'rider_reminder'), 0, '0 minutes switches reminders off');

-- 5. Safety -------------------------------------------------------------------------------------------------
select pg_temp.as_user('a5');
set local role authenticated;
select lives_ok($$ select public.raise_sos() $$, 'SOS works outside a trip too');
select throws_ok($$ select public.send_ride_reminders() $$, '42501', null, 'people cannot run the reminders');
update public.settings set reminder_minutes = 5;
reset role;
select is((select reminder_minutes from public.settings), 0, 'only admins change the reminder time');
select is((select count(*)::int from cron.job where jobname = 'ride-reminders'), 1, 'the reminders run by themselves');

select * from finish();
rollback;
