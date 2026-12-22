-- KAB — trips never started or ended, and suspensions (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(37);

-- Drivers Tom and Tim; riders Ann and Bob; admin Ada.
create or replace function pg_temp.uid(who text) returns uuid language sql as $$
  select format('00000000-0000-0000-0000-0000000000%s', who)::uuid;
$$;
insert into auth.users (id, phone)
select pg_temp.uid(w), '+25078000092' || right(w, 1) from unnest(array['a0', 'a1', 'a2', 'a3', 'a4']) w;
update public.profiles set is_admin = false;
update public.profiles set first_name = 'Tom' where id = pg_temp.uid('a0');
update public.profiles set first_name = 'Ann' where id = pg_temp.uid('a1');
update public.profiles set first_name = 'Bob' where id = pg_temp.uid('a2');
update public.profiles set first_name = 'Ada', is_admin = true where id = pg_temp.uid('a3');
update public.profiles set first_name = 'Tim' where id = pg_temp.uid('a4');
insert into public.drivers (user_id, licence_number) values (pg_temp.uid('a0'), 'RW-A0'), (pg_temp.uid('a4'), 'RW-A4');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values (pg_temp.uid('a0'), 'RAF 920 A', 'Toyota Noah', 'Silver', 4), (pg_temp.uid('a4'), 'RAF 921 A', 'Toyota Vitz', 'Red', 4);
update public.drivers set status = 'approved' where user_id in (pg_temp.uid('a0'), pg_temp.uid('a4'));
update public.settings set min_notice_minutes = 0, collect_fuel_shares = true;

create temp table ids (name text primary key, id uuid);
grant select, insert on ids to authenticated;
create or replace function pg_temp.id(name text) returns uuid language sql as $$
  select id from ids where ids.name = id.name;
$$;
create or replace function pg_temp.as_user(who text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', who), true);
$$;
create or replace function pg_temp.count(who text, k text, ride text) returns int language sql as $$
  select count(*)::int from public.notifications
   where user_id = pg_temp.uid(who) and kind::text = k and ride_id = pg_temp.id(ride);
$$;
create or replace function pg_temp.st(ride text) returns text language sql as $$
  select status::text from public.rides where id = pg_temp.id(ride);
$$;
create or replace function pg_temp.post(who text, nm text, wait interval) returns void language plpgsql as $$
begin
  perform pg_temp.as_user(who);
  with r as (
    insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                              departure_at, seats_offered, trip_fare_rwf)
    select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
           st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
           st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography, 'Remera', now() + wait, 4, 0
    returning id)
  insert into ids select nm, id from r;
end;
$$;
-- Moves a ride's times into the past, past the rules that protect started trips.
create or replace function pg_temp.age(ride text, departed interval, started interval default null)
returns void language plpgsql as $$
begin
  set local session_replication_role = replica;
  update public.rides set departure_at = now() - departed,
         started_at = case when started is null then started_at else now() - started end
   where id = pg_temp.id(ride);
  set local session_replication_role = origin;
end;
$$;

set local role authenticated;
select pg_temp.post('a0', n, w) from (values ('late', interval '1 hour'), ('forgot', interval '2 hours'),
  ('empty', interval '3 hours'), ('open', interval '4 hours'), ('recent', interval '5 hours')) v(n, w);
select pg_temp.as_user('a1');
select public.book_ride(pg_temp.id(n)) from unnest(array['late', 'forgot', 'open', 'recent']) n;
select pg_temp.as_user('a2');
select public.book_ride(pg_temp.id(n)) from unnest(array['late', 'open']) n;
reset role;
select pg_temp.age('open', interval '-5 minutes');
select pg_temp.age('recent', interval '-5 minutes');
select pg_temp.as_user('a0');
set local role authenticated;
select public.start_ride(pg_temp.id('open'));
select public.start_ride(pg_temp.id('recent'));
reset role;
update public.bookings set boarded_at = now() where ride_id = pg_temp.id('open') and rider_id = pg_temp.uid('a1');
update public.notifications set read_at = now();

-- 1. Never started ------------------------------------------------------------------------------------
select pg_temp.age('late', interval '1 hour 59 minutes');
select pg_temp.age('forgot', interval '2 hours 1 minute');
select pg_temp.age('empty', interval '2 hours 1 minute');
select pg_temp.age('open', interval '3 hours 5 minutes', interval '3 hours 1 minute');
select pg_temp.age('recent', interval '1 hour', interval '1 hour');
select public.check_forgotten_trips();
select is(pg_temp.st('late'), 'scheduled', 'a driver less than 2 hours late can still start');
select is(pg_temp.st('forgot'), 'cancelled', 'a ride not started after 2 hours is cancelled');
select is(pg_temp.count('a1', 'ride_not_started', 'forgot'), 1, 'its rider is told why');
select is(pg_temp.count('a1', 'ride_cancelled', 'forgot'), 0, '...and not that the driver cancelled');
select is(pg_temp.count('a0', 'my_ride_not_started', 'forgot'), 1, 'its driver is told');
select is(pg_temp.st('empty'), 'cancelled', 'a ride nobody joined is cancelled too');
select is(pg_temp.count('a0', 'my_ride_not_started', 'empty'), 0, '...quietly');

-- 2. Leaving while the driver is late ---------------------------------------------------------------------
select pg_temp.as_user('a2');
set local role authenticated;
select lives_ok($$ select public.cancel_booking((select id from public.bookings
                     where rider_id = auth.uid() and ride_id = pg_temp.id('late'))) $$,
                'a rider can leave a ride whose driver is late');
select throws_ok($$ select public.cancel_booking((select id from public.bookings
                     where rider_id = auth.uid() and ride_id = pg_temp.id('open'))) $$,
                 '23514', 'The ride has already left', '...but not one that has started');
reset role;
select is((select seats_booked from public.rides where id = pg_temp.id('late')), 1, 'the seat is free again');

-- 3. Never ended ----------------------------------------------------------------------------------------------
select is(pg_temp.st('open'), 'in_progress', 'a trip open for 3 hours goes on');
select is(pg_temp.count('a0', 'trip_not_ended', 'open'), 1, 'its driver is reminded to end it');
select is(pg_temp.count('a0', 'trip_not_ended', 'recent'), 0, 'a trip open for 1 hour gives no reminder');
select public.check_forgotten_trips();
select is(pg_temp.count('a0', 'trip_not_ended', 'open'), 1, 'the driver is reminded once');
select is(pg_temp.count('a1', 'ride_not_started', 'forgot') + pg_temp.count('a0', 'my_ride_not_started', 'forgot'), 2,
          'nobody is told twice about a cancelled ride');
select pg_temp.age('open', interval '13 hours', interval '12 hours 1 minute');
select public.check_forgotten_trips();
select is(pg_temp.st('open'), 'completed', 'after 12 hours KAB ends the trip');
select is(pg_temp.count('a0', 'trip_auto_ended', 'open'), 1, 'its driver is told');
select is(pg_temp.count('a1', 'trip_ended', 'open'), 1, 'the rider on board is told the trip ended');
select ok((select final_share_rwf > 0 and final_share_rwf <= quoted_share_rwf * seats from public.bookings
            where ride_id = pg_temp.id('open') and rider_id = pg_temp.uid('a1')),
          'the rider on board owes no more than quoted');
select is((select final_share_rwf from public.bookings where ride_id = pg_temp.id('open') and rider_id = pg_temp.uid('a2')),
          null, 'the no-show owes nothing');
select ok((select sum(final_share_rwf) <= max(r.fuel_cost_rwf) from public.bookings b join public.rides r on r.id = b.ride_id
            where r.id = pg_temp.id('open')), 'riders together never pay more than the trip cost');
select is((select amount_rwf from public.commission_charges where ride_id = pg_temp.id('open')),
          (select final_share_rwf * 10 / 100 from public.bookings where ride_id = pg_temp.id('open') and rider_id = pg_temp.uid('a1')),
          'the commission is counted as when the driver ends the trip');

-- 4. Suspending a driver -------------------------------------------------------------------------------------------
set local role authenticated;
select pg_temp.post('a0', 'tomorrow', interval '20 hours');
select pg_temp.post('a4', 'tims', interval '20 hours');
insert into public.ride_series (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                                departure_time, repeat_days, seats_offered, trip_fare_rwf)
select pg_temp.uid('a4'), (select id from public.vehicles where driver_id = pg_temp.uid('a4')),
       st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
       st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography, 'Remera', '07:30', '{1,2,3,4,5,6,7}', 3, 0;
select pg_temp.as_user('a1');
select public.book_ride(pg_temp.id('tomorrow'));
select throws_ok($$ select public.set_user_suspended(pg_temp.uid('a0'), true) $$, '42501', null, 'only admins suspend');
select is((select count(*)::int from public.suspended_people()), 0, 'others cannot see who is suspended');
select pg_temp.as_user('a3');
select public.set_user_suspended(pg_temp.uid('a0'), true);
select public.set_user_suspended(pg_temp.uid('a4'), true);
reset role;
select is(pg_temp.st('tomorrow'), 'cancelled', 'suspending a driver cancels their coming rides');
select is(pg_temp.count('a1', 'ride_cancelled', 'tomorrow'), 1, 'the rider is told');
select is(pg_temp.st('recent'), 'in_progress', 'a trip under way goes on');
select is((select count(*)::int from public.ride_series where driver_id = pg_temp.uid('a4') and is_active), 0,
          'their repeating rides stop');
select is((select count(*)::int from public.rides where driver_id = pg_temp.uid('a4') and status = 'scheduled'), 0,
          '...and the rides already made from them are cancelled');
select pg_temp.as_user('a0');
set local role authenticated;
select lives_ok($$ select public.end_ride(pg_temp.id('recent')) $$, 'a suspended driver can end the trip under way');
select pg_temp.as_user('a4');
select throws_ok($$ select public.end_ride(pg_temp.id('late')) $$, 'P0002', null, 'nobody ends someone else''s trip');

-- 5. Lifting it ----------------------------------------------------------------------------------------------------------
select pg_temp.as_user('a3');
select is((select string_agg(first_name, ',' order by first_name) from public.suspended_people()
            where user_id in (pg_temp.uid('a0'), pg_temp.uid('a4'))), 'Tim,Tom', 'admins see who is suspended');
select public.set_user_suspended(pg_temp.uid('a0'), false);
reset role;
select is((select is_suspended from public.profiles where id = pg_temp.uid('a0')), false, 'an admin lifts a suspension');
select is(pg_temp.st('tomorrow'), 'cancelled', 'cancelled rides stay cancelled');
update public.profiles set deleted_at = now() where id = pg_temp.uid('a4');
set local role authenticated;
select public.set_user_suspended(pg_temp.uid('a4'), false);
reset role;
select is((select is_suspended from public.profiles where id = pg_temp.uid('a4')), true, 'a deleted account cannot be reopened');

-- 6. Safety ----------------------------------------------------------------------------------------------------------------
set local role authenticated;
select throws_ok($$ select public.check_forgotten_trips() $$, '42501', null, 'people cannot run the check');
select throws_ok($$ select public.finish_trip(r) from public.rides r limit 1 $$, '42501', null, '...nor end trips past the rules');
reset role;

select * from finish();
rollback;
