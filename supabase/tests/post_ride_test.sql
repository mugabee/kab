-- KAB — posting a ride: the fuel quote and the minimum notice (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(14);

-- A driver ready to post (as postgres, so set up directly): a diesel car using 10 L/100 km.
insert into auth.users (id, phone) values ('00000000-0000-0000-0000-0000000000d8', '+250780000301');
update public.profiles set first_name = 'Dan' where id = '00000000-0000-0000-0000-0000000000d8';
insert into public.drivers (user_id, licence_number, status) values ('00000000-0000-0000-0000-0000000000d8', 'RW-D8', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats, fuel_type, litres_per_100km)
  values ('00000000-0000-0000-0000-0000000000d8', 'RAZ 801 D', 'Toyota Vitz', 'Grey', 4, 'diesel', 10.0);
-- Approve after adding the car: adding a car sends a driver back to review.
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000d8';

-- Kicukiro -> Kacyiru, about 4 km in a straight line
create temp table pts as
  select st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography as a,
         st_setsrid(st_makepoint(30.0937, -1.9355), 4326)::geography as b;
create temp table q (j jsonb);
grant select on pts to authenticated;
grant select, insert on q to authenticated;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d8","role":"authenticated"}', true);
set local role authenticated;
insert into q select public.fuel_quote(30.1035, -1.9706, 30.0937, -1.9355);

-- The quote ----------------------------------------------------------------------------------
select is((select j->>'fuel_type' from q), 'diesel', 'the quote uses the driver''s own car (diesel)');
select is((select (j->>'price_per_litre')::int from q), 2927, 'diesel is priced at the diesel pump price');
select is((select (j->>'distance_m')::int from q),
          (select round(st_distance(a, b) * 1.3)::int from pts),
          'distance is the straight line × road factor 1.3');
select is((select (j->>'fuel_cost')::int from q),
          (select floor((j->>'distance_m')::numeric * 10.0 * 2927 / 100000)::int from q),
          'fuel cost = km × litres per 100 km ÷ 100 × pump price, rounded down');
select is((select jsonb_array_length(j->'shares') from q), 4, 'one share for each possible number of riders (1 to 4)');
select ok((select bool_and(s::int % 50 = 0) from q, jsonb_array_elements_text(j->'shares') s),
          'every share is a multiple of 50 RWF');
-- The rule that makes KAB carpooling: riders together never pay more than the fuel cost.
select ok((select bool_and((s.value)::int * s.n <= (j->>'fuel_cost')::int)
             from q, jsonb_array_elements_text(j->'shares') with ordinality s(value, n)),
          'with any number of riders, the riders together never pay more than the fuel cost');
select ok((public.fuel_quote(30.1, -1.95, 30.1, -1.95)->>'too_short')::boolean, 'a 0 m trip is marked too short');

-- Posting: the database sets the fuel cost, whatever the app sends ------------------------------
create or replace function pg_temp.post(leaves interval, fare int default 999999) returns void language sql as $$
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         a, 'Kicukiro', b, 'Kacyiru', now() + leaves, 3, fare from pts;
$$;
select lives_ok($$ select pg_temp.post(interval '1 day') $$, 'a driver can post a ride');
select is((select fuel_cost_rwf from public.rides where driver_id = auth.uid()),
          (select (j->>'fuel_cost')::int from q), 'the ride''s fuel cost is the quoted one, not what the app sent');
select is((select trip_fare_rwf from public.rides where driver_id = auth.uid()),
          (select (j->>'fuel_cost')::int from q), 'the old fare column follows the fuel cost');
select throws_ok($$ update public.rides set fuel_cost_rwf = 99999 where driver_id = auth.uid() $$,
                 '42501', null, 'a driver cannot change the fuel cost');

-- Minimum notice (30 minutes by default) ---------------------------------------------------------
select throws_ok($$ select pg_temp.post(interval '10 minutes') $$,
                 '23514', 'Departure must be at least 30 minutes from now',
                 'a ride leaving in 10 minutes is refused');
select lives_ok($$ select pg_temp.post(interval '31 minutes') $$, 'a ride leaving in 31 minutes is accepted');
reset role;

select * from finish();
rollback;
