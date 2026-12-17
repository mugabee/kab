-- KAB — trip safety: live location, SOS, trip-sharing links (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(31);

-- Driver Tom; riders Ann and Bob; outsider Oli; admin Ada.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000d0', '+250780000700'),
  ('00000000-0000-0000-0000-0000000000d1', '+250780000701'),
  ('00000000-0000-0000-0000-0000000000d2', '+250780000702'),
  ('00000000-0000-0000-0000-0000000000d4', '+250780000704'),
  ('00000000-0000-0000-0000-0000000000d5', '+250780000705');
update public.profiles set first_name = 'Tom' where id = '00000000-0000-0000-0000-0000000000d0';
update public.profiles set first_name = 'Ann' where id = '00000000-0000-0000-0000-0000000000d1';
update public.profiles set first_name = 'Bob' where id = '00000000-0000-0000-0000-0000000000d2';
update public.profiles set first_name = 'Oli' where id = '00000000-0000-0000-0000-0000000000d4';
update public.profiles set first_name = 'Ada', is_admin = true where id = '00000000-0000-0000-0000-0000000000d5';
-- Other admins from local test data must not change the counts below.
update public.profiles set is_admin = false where is_admin and id <> '00000000-0000-0000-0000-0000000000d5';
insert into public.drivers (user_id, licence_number, status) values ('00000000-0000-0000-0000-0000000000d0', 'RW-D0', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000d0', 'RAD 700 D', 'Toyota Noah', 'Silver', 4);
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000d0';
update public.settings set min_notice_minutes = 0, trip_start_early_minutes = 15;

create temp table ids (name text primary key, id uuid);
grant select, insert on ids to authenticated, service_role;
create temp table seen (name text primary key, value text);
grant select, insert on seen to authenticated, service_role;
create or replace function pg_temp.as_user(who text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', who), true);
$$;
create or replace function pg_temp.id(name text) returns uuid language sql as $$
  select id from ids where ids.name = id.name;
$$;
create or replace function pg_temp.seen(key text) returns text language sql as $$
  select value from seen where seen.name = key;
$$;

-- Tom posts a ride leaving in 10 minutes; Ann and Bob join.
select pg_temp.as_user('d0');
set local role authenticated;
with r as (
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
         st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography, 'Remera',
         now() + interval '10 minutes', 4, 0
  returning id
)
insert into ids select 'trip', id from r;
select pg_temp.as_user('d1');
select public.book_ride(pg_temp.id('trip'));
select pg_temp.as_user('d2');
select public.book_ride(pg_temp.id('trip'));

-- 1. Live location ----------------------------------------------------------------------------------------
select pg_temp.as_user('d0');
select throws_ok($$ select public.update_ride_location(pg_temp.id('trip'), -1.97, 30.10) $$,
                 '42501', null, 'no position is shared before the trip starts');
select public.start_ride(pg_temp.id('trip'));
select lives_ok($$ select public.update_ride_location(pg_temp.id('trip'), -1.9700, 30.1040) $$,
                'the driver shares the car''s position during the trip');
select lives_ok($$ select public.update_ride_location(pg_temp.id('trip'), -1.9650, 30.1060) $$,
                'and updates it as the car moves');
select is((select count(*)::integer from public.ride_locations), 1, 'only the latest position is kept');
select throws_ok($$ insert into public.ride_locations (ride_id, lat, lng) values (pg_temp.id('trip'), 0, 0) $$,
                 '42501', null, 'nobody writes positions directly');

select pg_temp.as_user('d1');
select is((select (lat, lng)::text from public.ride_locations where ride_id = pg_temp.id('trip')),
          '(-1.965,30.106)', 'a rider on the trip sees the car''s latest position');
select throws_ok($$ select public.update_ride_location(pg_temp.id('trip'), 0, 0) $$,
                 '42501', null, 'a rider cannot move the car');
select pg_temp.as_user('d4');
select is((select count(*)::integer from public.ride_locations), 0, 'an outsider sees no positions');
select pg_temp.as_user('d5');
select is((select count(*)::integer from public.ride_locations), 1, 'an admin sees the position');

-- 2. Trip-sharing links --------------------------------------------------------------------------------------
select pg_temp.as_user('d4');
select throws_ok($$ select public.share_trip(pg_temp.id('trip')) $$,
                 '42501', null, 'an outsider cannot get a link for someone''s trip');
select pg_temp.as_user('d1');
insert into seen values ('token', public.share_trip(pg_temp.id('trip')));
select matches(pg_temp.seen('token'), '^[0-9a-f]{32}$', 'Ann gets a long random link token');
select is(public.share_trip(pg_temp.id('trip')), pg_temp.seen('token'), 'asking again gives the same link');
select throws_ok($$ select count(*) from public.trip_shares $$, '42501', null, 'nobody reads link tokens directly');
select throws_ok($$ select * from public.shared_trip(pg_temp.seen('token')) $$,
                 '42501', null, 'the app cannot read a shared trip; only the page''s server can');
reset role;
set local role service_role;
select is((select (driver_first_name, car_plate, pickup_label, lat)::text
           from public.shared_trip(pg_temp.seen('token'))),
          '(Tom,RAD700D,Kicukiro,-1.965)', 'the shared page shows the driver, plate, route and position');
select is((select count(*)::integer from public.shared_trip('0123456789abcdef0123456789abcdef')), 0,
          'a made-up link shows nothing');
reset role;

-- 3. SOS ---------------------------------------------------------------------------------------------------
set local role authenticated;
select pg_temp.as_user('d4');
select throws_ok($$ select public.raise_sos(pg_temp.id('trip'), -1.96, 30.10) $$,
                 '42501', null, 'an outsider cannot raise SOS on someone''s ride');
select pg_temp.as_user('d1');
insert into seen values ('sos1', public.raise_sos(pg_temp.id('trip'), -1.9600, 30.1000)::text);
select is(public.raise_sos(pg_temp.id('trip'), -1.9600, 30.1000)::text, pg_temp.seen('sos1'),
          'pressing SOS twice within a minute makes one alert');
select is((select count(*)::integer from public.sos_alerts), 1, 'Ann sees her own alert');
select pg_temp.as_user('d4');
select is((select count(*)::integer from public.sos_alerts), 0, 'others do not see it');
select pg_temp.as_user('d0');
select lives_ok($$ select public.raise_sos(pg_temp.id('trip')) $$, 'the driver raises SOS without a phone position');
reset role;
select is((select (lat, lng)::text from public.sos_alerts where user_id = '00000000-0000-0000-0000-0000000000d0'),
          '(-1.965,30.106)', '... and the car''s last position is used');
select is((select count(*)::integer from public.notifications where kind = 'sos'
           and user_id = '00000000-0000-0000-0000-0000000000d5'), 2, 'the admin is alerted once per alert');
select is((select actor_name from public.notifications where kind = 'sos'
            and user_id = '00000000-0000-0000-0000-0000000000d5' order by created_at limit 1), 'Ann',
          'the alert names who pressed SOS');

-- A suspended rider can still ask for help.
update public.profiles set is_suspended = true where id = '00000000-0000-0000-0000-0000000000d2';
set local role authenticated;
select pg_temp.as_user('d2');
select lives_ok($$ select public.raise_sos(pg_temp.id('trip'), -1.96, 30.10) $$, 'a suspended rider can still press SOS');

select pg_temp.as_user('d1');
select is((select count(*)::integer from public.open_sos_alerts()), 0, 'riders cannot list alerts');
select throws_ok($$ select public.resolve_sos(pg_temp.seen('sos1')::uuid) $$,
                 '42501', null, 'riders cannot close alerts');
select pg_temp.as_user('d5');
select is((select phone from public.open_sos_alerts() where first_name = 'Ann'), '+250780000701',
          'the admin sees the phone number to call back');
select public.resolve_sos(pg_temp.seen('sos1')::uuid);
select is((select count(*)::integer from public.open_sos_alerts()), 2, 'a resolved alert leaves the list');

-- 4. When the trip ends --------------------------------------------------------------------------------------
select pg_temp.as_user('d0');
select public.end_ride(pg_temp.id('trip'));
reset role;
select is((select count(*)::integer from public.ride_locations), 0, 'the car''s position is deleted when the trip ends');
set local role service_role;
select is((select count(*)::integer from public.shared_trip(pg_temp.seen('token'))), 0,
          'the shared link stops working when the trip ends');
reset role;

select * from finish();
rollback;
