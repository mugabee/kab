-- KAB — ride preferences and a person's profile page (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(16);

-- Driver Pat; rider Ria; Sam is suspended.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000f0', '+250780000900'),
  ('00000000-0000-0000-0000-0000000000f1', '+250780000901'),
  ('00000000-0000-0000-0000-0000000000f2', '+250780000902');
update public.profiles set first_name = 'Pat' where id = '00000000-0000-0000-0000-0000000000f0';
update public.profiles set first_name = 'Ria' where id = '00000000-0000-0000-0000-0000000000f1';
update public.profiles set first_name = 'Sam', is_suspended = true where id = '00000000-0000-0000-0000-0000000000f2';
insert into public.drivers (user_id, licence_number, status) values ('00000000-0000-0000-0000-0000000000f0', 'RW-F0', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000f0', 'RAF 900 F', 'Toyota Noah', 'Silver', 4);
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000f0';
update public.settings set min_notice_minutes = 0;

create or replace function pg_temp.as_user(who text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', who), true);
$$;
create or replace function pg_temp.uid(who text) returns uuid language sql as $$
  select format('00000000-0000-0000-0000-0000000000%s', who)::uuid;
$$;

-- 1. Editing your own about and preferences --------------------------------------------------
select pg_temp.as_user('f0');
set local role authenticated;
update public.profiles set about = 'I drive to Remera every morning.', preferences = '{no_smoking,quiet}'
  where id = auth.uid();
select is((select preferences from public.profiles where id = auth.uid()), '{no_smoking,quiet}'::text[],
  'a person saves their own preferences');
select throws_ok($$update public.profiles set preferences = '{smoking_ok}' where id = auth.uid()$$, '23514', null,
  'only preferences from the fixed list are allowed');
select throws_ok($$update public.profiles set about = repeat('a', 201) where id = auth.uid()$$, '23514', null,
  '"about" is at most 200 characters');

-- Ria can't change Pat's profile (RLS: the update touches no row).
select pg_temp.as_user('f1');
update public.profiles set about = 'hacked' where id = pg_temp.uid('f0');
reset role;
select is((select about from public.profiles where id = pg_temp.uid('f0')), 'I drive to Remera every morning.',
  'nobody edits someone else''s profile');

-- 2. person_profile() ----------------------------------------------------------------------------------
select pg_temp.as_user('f1');
set local role authenticated;
select is((select (first_name, about, preferences)::text from public.person_profile(pg_temp.uid('f0'))),
  '(Pat,"I drive to Remera every morning.","{no_smoking,quiet}")', 'others see first name, about and preferences');
select is((select (rating, rating_count, trips_driven, trips_ridden)::text from public.person_profile(pg_temp.uid('f0'))),
  '(,0,0,0)', 'a new driver has no rating and no trips yet');
select ok((select member_since is not null from public.person_profile(pg_temp.uid('f0'))), 'and a "member since" date');
select is((select count(*)::integer from public.person_profile(pg_temp.uid('f2'))), 0,
  'suspended people are not shown');
select is((select count(*)::integer from public.person_profile('00000000-0000-0000-0000-0000000009ff')), 0,
  'an unknown person gives nothing');
reset role;

select ok(not exists (
  select 1 from pg_proc p where p.proname = 'person_profile'
    and (p.proargnames && array['phone', 'gender', 'is_admin', 'language'])),
  'the phone number, gender, admin flag and language are never returned');

set local role anon;
select throws_ok($$select * from public.person_profile('00000000-0000-0000-0000-0000000000f0')$$, '42501', null,
  'signed-out visitors can''t read profiles');
reset role;

-- 3. Trip counts ---------------------------------------------------------------------------------------
-- Pat posts a ride, Ria joins; then the trip is marked done (as the database would at the end).
select pg_temp.as_user('f0');
set local role authenticated;
insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                          departure_at, seats_offered, trip_fare_rwf)
select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
       st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
       st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography, 'Remera',
       now() + interval '1 day', 4, 0;
reset role;

-- Search from Ria's side returns the driver's id and preferences.
select pg_temp.as_user('f1');
set local role authenticated;
select is((select (driver_id, driver_preferences)::text from public.search_rides(
    30.1035, -1.9706, 30.1127, -1.9440, now() + interval '1 day')),
  format('(%s,"{no_smoking,quiet}")', pg_temp.uid('f0')), 'search results carry the driver''s id and preferences');
select public.book_ride((select id from public.rides where driver_id = pg_temp.uid('f0')));
reset role;

update public.bookings set boarded_at = now() where rider_id = pg_temp.uid('f1');
-- (Start trip / End trip are tested elsewhere; here the status is set directly.)
alter table public.rides disable trigger rides_guard_trip_status;
update public.rides set status = 'completed' where driver_id = pg_temp.uid('f0');
alter table public.rides enable trigger rides_guard_trip_status;

select pg_temp.as_user('f1');
set local role authenticated;
select is((select trips_driven from public.person_profile(pg_temp.uid('f0'))), 1, 'a completed ride counts as a trip driven');
select is((select trips_ridden from public.person_profile(pg_temp.uid('f1'))), 1, 'a boarded, completed ride counts as a trip taken');
reset role;

-- A booking that never boarded doesn't count.
update public.bookings set boarded_at = null where rider_id = pg_temp.uid('f1');
select pg_temp.as_user('f1');
set local role authenticated;
select is((select trips_ridden from public.person_profile(pg_temp.uid('f1'))), 0, 'a no-show is not a trip taken');
reset role;

-- 4. Defaults ------------------------------------------------------------------------------------------
select is((select preferences from public.profiles where id = pg_temp.uid('f1')), '{}'::text[],
  'people start with no preferences');

select * from finish();
rollback;
