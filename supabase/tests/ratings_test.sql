-- KAB — ratings both ways after a trip (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(22);

-- Driver Tom; riders Ann (boards), Bob (never boards); outsider Oli.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000e0', '+250780000800'),
  ('00000000-0000-0000-0000-0000000000e1', '+250780000801'),
  ('00000000-0000-0000-0000-0000000000e2', '+250780000802'),
  ('00000000-0000-0000-0000-0000000000e4', '+250780000804');
update public.profiles set first_name = 'Tom' where id = '00000000-0000-0000-0000-0000000000e0';
update public.profiles set first_name = 'Ann' where id = '00000000-0000-0000-0000-0000000000e1';
update public.profiles set first_name = 'Bob' where id = '00000000-0000-0000-0000-0000000000e2';
update public.profiles set first_name = 'Oli' where id = '00000000-0000-0000-0000-0000000000e4';
insert into public.drivers (user_id, licence_number, status) values ('00000000-0000-0000-0000-0000000000e0', 'RW-E0', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000e0', 'RAE 800 E', 'Toyota Noah', 'Silver', 4);
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000e0';
update public.settings set min_notice_minutes = 0, trip_start_early_minutes = 15;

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

-- Tom posts a ride leaving in 10 minutes, and one for tomorrow (not travelled yet).
select pg_temp.as_user('e0');
set local role authenticated;
with r as (
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
         st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography, 'Remera',
         now() + x.wait, 4, 0
    from (values (interval '10 minutes'), (interval '1 day')) x(wait)
  returning id, departure_at
)
insert into ids select case row_number() over (order by departure_at) when 1 then 'trip' else 'later' end, id from r;

-- Ann and Bob join both rides.
select pg_temp.as_user('e1');
insert into ids select 'ann', booking_id from public.book_ride(pg_temp.id('trip'));
select public.book_ride(pg_temp.id('later'));
select pg_temp.as_user('e2');
insert into ids select 'bob', booking_id from public.book_ride(pg_temp.id('trip'));
reset role;

-- 1. Not before the trip has ended ----------------------------------------------------------------------
select pg_temp.as_user('e1');
set local role authenticated;
select throws_ok($$ select public.rate_trip(pg_temp.id('trip'), pg_temp.uid('e0'), 5) $$,
                 '23514', null, 'nobody can rate before the trip has ended');
reset role;

-- Tom starts, boards Ann only, and ends the trip. Bob is a no-show.
select pg_temp.as_user('e0');
set local role authenticated;
select public.start_ride(pg_temp.id('trip'));
reset role;
create temp table ann_pin as select pin from public.bookings where id = pg_temp.id('ann');
grant select on ann_pin to authenticated;
set local role authenticated;
select is(public.board_rider(pg_temp.id('ann'), (select pin from ann_pin)), 'boarded', 'Ann boards');
select public.end_ride(pg_temp.id('trip'));
reset role;

-- 2. Who may rate whom ------------------------------------------------------------------------------------
set local role authenticated;
select pg_temp.as_user('e1');
select throws_ok($$ select public.rate_trip(pg_temp.id('trip'), pg_temp.uid('e0'), 6) $$,
                 '23514', null, 'stars above 5 are refused');
select throws_ok($$ select public.rate_trip(pg_temp.id('trip'), pg_temp.uid('e0'), 0) $$,
                 '23514', null, 'stars below 1 are refused');
select throws_ok($$ select public.rate_trip(pg_temp.id('trip'), pg_temp.uid('e2'), 4) $$,
                 '42501', null, 'riders do not rate each other');
select lives_ok($$ select public.rate_trip(pg_temp.id('trip'), pg_temp.uid('e0'), 5, '  Calm driving  ') $$,
                'Ann, who boarded, rates the driver');
select throws_ok($$ select public.rate_trip(pg_temp.id('trip'), pg_temp.uid('e0'), 1) $$,
                 '23505', null, 'Ann can rate the driver only once per trip');
select throws_ok($$ select public.rate_trip(pg_temp.id('later'), pg_temp.uid('e0'), 5) $$,
                 '23514', null, 'a ride that has not happened cannot be rated');

select pg_temp.as_user('e2');
select throws_ok($$ select public.rate_trip(pg_temp.id('trip'), pg_temp.uid('e0'), 1) $$,
                 '42501', null, 'Bob never boarded, so he cannot rate the driver');
select pg_temp.as_user('e4');
select throws_ok($$ select public.rate_trip(pg_temp.id('trip'), pg_temp.uid('e0'), 1) $$,
                 '42501', null, 'an outsider cannot rate the driver');

select pg_temp.as_user('e0');
select throws_ok($$ select public.rate_trip(pg_temp.id('trip'), pg_temp.uid('e2'), 1) $$,
                 '42501', null, 'the driver cannot rate a no-show');
select throws_ok($$ select public.rate_trip(pg_temp.id('trip'), pg_temp.uid('e0'), 5) $$,
                 '42501', null, 'the driver cannot rate himself');
select lives_ok($$ select public.rate_trip(pg_temp.id('trip'), pg_temp.uid('e1'), 4) $$,
                'the driver rates Ann, who boarded');
select throws_ok($$ insert into public.ratings (ride_id, rater_id, ratee_id, stars)
                    values (pg_temp.id('trip'), auth.uid(), pg_temp.uid('e1'), 5) $$,
                 '42501', null, 'nobody can write a rating directly');
reset role;

select is((select comment from public.ratings where rater_id = pg_temp.uid('e1')), 'Calm driving',
          'the comment is saved without extra spaces');

-- 3. Who sees what ------------------------------------------------------------------------------------------
set local role authenticated;
select pg_temp.as_user('e0');
select is((select count(*)::integer from public.ratings), 1, 'the driver sees only the rating he gave');
select is((select stars::integer from public.ratings), 4, '... which is his rating of Ann');
select is((select (my_stars, rating, rating_count)::text from public.ride_riders(pg_temp.id('trip'))
           where booking_id = pg_temp.id('ann')), '(4,4.0,1)',
          'the riders list shows Ann''s rating and the stars Tom gave');

select pg_temp.as_user('e1');
select is((select (my_stars, driver_rating, driver_rating_count)::text from public.my_bookings()
           where ride_id = pg_temp.id('trip')), '(5,5.0,1)',
          'Your trips shows the driver''s rating and the stars Ann gave');
select is((select my_stars from public.my_bookings() where ride_id = pg_temp.id('later')), null,
          'a trip not rated yet has no stars');
select is((select (driver_rating, driver_rating_count)::text from public.search_rides(
             30.1035, -1.9706, 30.1127, -1.9440, now() + interval '1 day')
           where ride_id = pg_temp.id('later')), '(5.0,1)',
          'search results show the driver''s average rating');

select pg_temp.as_user('e4');
select is((select count(*)::integer from public.ratings), 0, 'an outsider sees no ratings');
reset role;

select * from finish();
rollback;
