-- KAB — posting a ride: the fare quote and the minimum notice (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(14);

-- Kicukiro -> Kacyiru, about 4 km
create temp table q as select public.fare_quote(30.1035, -1.9706, 30.0937, -1.9355) as j;
create temp table pts as
  select st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography as a,
         st_setsrid(st_makepoint(30.0937, -1.9355), 4326)::geography as b;

-- The quote --------------------------------------------------------------------------
select is((select (j->>'suggested')::int from q), (select public.suggest_trip_fare(a, b) from pts),
          'the quote''s suggested fare is the same as suggest_trip_fare()');
select is((select (j->>'min')::int from q), (select ceil((j->>'suggested')::int * 0.8)::int from q),
          'the lowest allowed fare is 80% of the suggested fare');
select is((select (j->>'max')::int from q), (select floor((j->>'suggested')::int * 1.2)::int from q),
          'the highest allowed fare is 120% of the suggested fare');
select is((select (j->>'fare')::int from q), (select (j->>'suggested')::int from q),
          'with no fare given, the quote uses the suggested fare');
select is((select j->'per_seat' from q),
          (select jsonb_build_array(price_per_seat(f, 1), price_per_seat(f, 2), price_per_seat(f, 3), price_per_seat(f, 4))
             from (select (j->>'fare')::int as f from q) x),
          'per-seat prices for 1 to 4 riders come from price_per_seat()');
select ok((select bool_and(p::int % 50 = 0) from q, jsonb_array_elements_text(j->'per_seat') p),
          'every per-seat price is rounded to 50 RWF');
select is((public.fare_quote(30.1035, -1.9706, 30.0937, -1.9355, 999999)->>'fare')::int,
          (select (j->>'max')::int from q), 'a fare above the range is brought down to the highest allowed');
select is((public.fare_quote(30.1035, -1.9706, 30.0937, -1.9355, 1)->>'fare')::int,
          (select (j->>'min')::int from q), 'a fare below the range is brought up to the lowest allowed');
select is((public.fare_quote(30.1, -1.95, 30.1, -1.95)->'per_seat'->>3)::int, 500,
          'a very short trip still costs at least the minimum per seat');

-- The quote and the database check agree -----------------------------------------------
-- A driver ready to post (as postgres, so set up directly).
insert into auth.users (id, phone) values ('00000000-0000-0000-0000-0000000000d8', '+250780000301');
update public.profiles set first_name = 'Dan' where id = '00000000-0000-0000-0000-0000000000d8';
insert into public.drivers (user_id, licence_number, status) values ('00000000-0000-0000-0000-0000000000d8', 'RW-D8', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000d8', 'RAZ 801 D', 'Toyota Vitz', 'Grey', 4);
-- Approve after adding the car: adding a car sends a driver back to review.
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000d8';
create temp table ride_ids (n int);
grant select on q, pts, ride_ids to authenticated;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d8","role":"authenticated"}', true);
set local role authenticated;

create or replace function pg_temp.post(fare int, leaves interval) returns void language sql as $$
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         a, 'Kicukiro', b, 'Kacyiru', now() + leaves, 3, fare from pts;
$$;

select lives_ok(format('select pg_temp.post(%s, interval ''1 day'')', (select j->>'min' from q)),
                'the lowest fare in the quote is accepted');
select lives_ok(format('select pg_temp.post(%s, interval ''1 day'')', (select j->>'max' from q)),
                'the highest fare in the quote is accepted');
select throws_ok(format('select pg_temp.post(%s, interval ''1 day'')', (select (j->>'max')::int + 1 from q)),
                 '23514', null, 'one franc above the quote''s highest fare is refused');

-- Minimum notice (30 minutes by default) ------------------------------------------------
select throws_ok(format('select pg_temp.post(%s, interval ''10 minutes'')', (select j->>'fare' from q)),
                 '23514', 'Departure must be at least 30 minutes from now',
                 'a ride leaving in 10 minutes is refused');
select lives_ok(format('select pg_temp.post(%s, interval ''31 minutes'')', (select j->>'fare' from q)),
                'a ride leaving in 31 minutes is accepted');
reset role;

select * from finish();
rollback;
