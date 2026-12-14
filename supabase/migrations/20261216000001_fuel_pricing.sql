-- Fuel-cost pricing (project guide, "Business rules"): replaces the SRS trip fare.
--
--   1. settings: pump prices, default fuel use, and who shares the cost.
--   2. vehicles: each car's fuel type and fuel use (litres per 100 km).
--   3. fuel_cost(): distance × fuel use × pump price, worked out by the database only.
--   4. rides / ride_series: distance_m and fuel_cost_rwf, filled by a trigger. The old
--      trip_fare_rwf column stays (no data loss) and now always equals the fuel cost.
--   5. fuel_share(): each person's share, rounded DOWN to 50 RWF, so riders together
--      never pay more than the fuel cost and the driver never profits.
--   6. fuel_quote(): everything the "Post a ride" screen shows about money.
--   7. submit_driver_application() also saves the car's fuel type and fuel use.
--   0. The old fare rules (driver-chosen fare, minimum seat price, rounding up) are removed.
--      Their settings columns stay, unused, so no data is lost.

-- 0. The old fare rules go first (their check would refuse the new fuel costs) -----------------
drop trigger rides_check_fare on public.rides;
drop trigger ride_series_check_fare on public.ride_series;
drop function public.check_trip_fare();
drop function public.fare_quote(double precision, double precision, double precision, double precision, integer);
drop function public.trip_fare_limits(integer);
drop function public.price_per_seat(integer, integer);
drop function public.suggest_trip_fare(extensions.geography, extensions.geography);

-- 1. Settings --------------------------------------------------------------------------------
alter table public.settings
  add column petrol_price_rwf         integer not null default 2938 check (petrol_price_rwf > 0),
  add column diesel_price_rwf         integer not null default 2927 check (diesel_price_rwf > 0),
  add column default_litres_per_100km numeric(4,1) not null default 8.0
    check (default_litres_per_100km between 3 and 30),
  -- all_occupants: the driver is one of the people sharing; riders_only: only riders share.
  add column split_mode               text not null default 'all_occupants'
    check (split_mode in ('all_occupants', 'riders_only')),
  add column min_trip_m               integer not null default 500 check (min_trip_m >= 0);
grant update (petrol_price_rwf, diesel_price_rwf, default_litres_per_100km, split_mode, min_trip_m)
  on public.settings to authenticated;  -- the RLS policy keeps it admin-only

comment on column public.settings.base_fare_rwf is 'Unused since fuel pricing (20261216000001).';
comment on column public.settings.per_km_rwf is 'Unused since fuel pricing (20261216000001).';
comment on column public.settings.min_per_seat_rwf is 'Unused since fuel pricing (20261216000001).';
comment on column public.settings.driver_fare_min_pct is 'Unused since fuel pricing (20261216000001).';
comment on column public.settings.driver_fare_max_pct is 'Unused since fuel pricing (20261216000001).';
comment on column public.settings.commission_pct is 'Unused: KAB earns from driver subscriptions.';
comment on column public.settings.seat_price_rounding_rwf is 'Fuel shares are rounded DOWN to this step.';

-- 2. Vehicles ---------------------------------------------------------------------------------
alter table public.vehicles
  add column fuel_type        text not null default 'petrol' check (fuel_type in ('petrol', 'diesel')),
  add column litres_per_100km numeric(4,1) not null default 8.0 check (litres_per_100km between 3 and 30);
-- Drivers already have update rights on their own cars (vehicles_update policy). Changing fuel
-- details does not send the driver back to review: vehicle_changed() only watches the plate,
-- model, colour, seats and registration document.

-- 3. Fuel cost of a trip -----------------------------------------------------------------------
-- Distance: straight line × road factor (later: the real road distance when we have it).
-- Cost = distance (km) × litres per 100 km ÷ 100 × pump price, rounded down to whole francs.
-- With no car given (or a car the caller can't see), the default fuel use and petrol are used.
create function public.fuel_cost(
  pickup  extensions.geography,
  dropoff extensions.geography,
  vehicle uuid,
  out distance_m       integer,
  out fuel_type        text,
  out litres_per_100km numeric,
  out price_per_litre  integer,
  out fuel_cost_rwf    integer
)
language sql
stable
set search_path = ''
as $$
  with car as (
    select coalesce(v.fuel_type, 'petrol') as fuel_type,
           coalesce(v.litres_per_100km, s.default_litres_per_100km) as l100,
           s.*
    from public.settings s
    left join public.vehicles v on v.id = vehicle
  ), d as (
    select car.*,
           round(extensions.st_distance(pickup, dropoff) * car.road_factor)::integer as dist,
           case car.fuel_type when 'diesel' then car.diesel_price_rwf else car.petrol_price_rwf end as price
    from car
  )
  select dist, d.fuel_type, l100, price,
         floor(dist::numeric * l100 * price / 100000)::integer   -- m → km is ÷1000, L/100km is ÷100
  from d;
$$;

-- 4. Rides and repeating rides store their distance and fuel cost ------------------------------
alter table public.rides
  add column distance_m    integer check (distance_m >= 0),
  add column fuel_cost_rwf integer check (fuel_cost_rwf >= 0);
alter table public.ride_series
  add column distance_m    integer check (distance_m >= 0),
  add column fuel_cost_rwf integer check (fuel_cost_rwf >= 0);

-- Existing rides and series get their fuel cost now.
update public.rides r
   set (distance_m, fuel_cost_rwf, trip_fare_rwf) =
       (select f.distance_m, f.fuel_cost_rwf, greatest(f.fuel_cost_rwf, 1)
          from public.fuel_cost(r.pickup, r.dropoff, r.vehicle_id) f);
update public.ride_series r
   set (distance_m, fuel_cost_rwf, trip_fare_rwf) =
       (select f.distance_m, f.fuel_cost_rwf, greatest(f.fuel_cost_rwf, 1)
          from public.fuel_cost(r.pickup, r.dropoff, r.vehicle_id) f);

alter table public.rides       alter column distance_m set not null, alter column fuel_cost_rwf set not null;
alter table public.ride_series alter column distance_m set not null, alter column fuel_cost_rwf set not null;

-- Whatever the app sends, the database sets the distance and the fuel cost.
-- security definer so it can read the car's fuel use even when a series' rides are made
-- by the nightly job; it only reads the car named on the row, whose owner the
-- vehicle check (check_ride_vehicle) has already confirmed.
create function public.set_fuel_cost()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  f record;
  shortest integer;
begin
  select * into f from public.fuel_cost(new.pickup, new.dropoff, new.vehicle_id);
  select min_trip_m into shortest from public.settings;
  if f.distance_m < shortest then
    raise exception 'Pickup and destination are too close (at least % m apart)', shortest
      using errcode = 'check_violation';
  end if;
  new.distance_m    := f.distance_m;
  new.fuel_cost_rwf := f.fuel_cost_rwf;
  new.trip_fare_rwf := greatest(f.fuel_cost_rwf, 1);  -- old column, kept equal to the fuel cost
  return new;
end;
$$;
revoke execute on function public.set_fuel_cost() from public, anon, authenticated;

-- Runs after the vehicle check (triggers run in name order: rides_check_vehicle < rides_fuel_cost).
create trigger rides_fuel_cost
  before insert or update of pickup, dropoff, vehicle_id, trip_fare_rwf, distance_m, fuel_cost_rwf
  on public.rides
  for each row execute function public.set_fuel_cost();
create trigger ride_series_fuel_cost
  before insert or update of pickup, dropoff, vehicle_id, trip_fare_rwf, distance_m, fuel_cost_rwf
  on public.ride_series
  for each row execute function public.set_fuel_cost();

-- 5. Each person's share ------------------------------------------------------------------------
-- Fuel cost ÷ people sharing, rounded DOWN to settings.seat_price_rounding_rwf (50 RWF).
-- People sharing = riders + the driver (split_mode all_occupants) or riders only.
-- Rounding down means riders together never pay more than the fuel cost. Never change this.
create function public.fuel_share(fuel_cost_rwf integer, riders integer)
returns integer
language sql
stable
set search_path = ''
as $$
  select case when riders < 1 then null else
           (floor(fuel_cost_rwf::numeric
                  / (riders + case s.split_mode when 'all_occupants' then 1 else 0 end)
                  / s.seat_price_rounding_rwf) * s.seat_price_rounding_rwf)::integer
         end
  from public.settings s;
$$;

-- 6. The quote for "Post a ride" ----------------------------------------------------------------
-- For a pickup and destination (longitude/latitude) and the driver's car (their active car if
-- none is given), returns for example:
--   {"distance_m": 5200, "fuel_type": "petrol", "litres_per_100km": 8.0, "price_per_litre": 2938,
--    "fuel_cost": 1222, "driver_shares": true, "too_short": false,
--    "shares": [600, 400, 300, 200]}   -- each person's share with 1, 2, 3, 4 riders
create function public.fuel_quote(
  pickup_lng double precision, pickup_lat double precision,
  dropoff_lng double precision, dropoff_lat double precision,
  vehicle uuid default null
)
returns jsonb
language sql
stable
set search_path = ''
as $$
  with car as (
    select coalesce(vehicle, (select v.id from public.vehicles v
                               where v.driver_id = auth.uid() and v.is_active
                               order by v.created_at desc limit 1)) as id
  ), seats as (
    select coalesce((select v.passenger_seats from public.vehicles v, car where v.id = car.id), 4) as n
  ), f as (
    select * from car, public.fuel_cost(
      extensions.st_setsrid(extensions.st_makepoint(pickup_lng, pickup_lat), 4326)::extensions.geography,
      extensions.st_setsrid(extensions.st_makepoint(dropoff_lng, dropoff_lat), 4326)::extensions.geography,
      car.id)
  )
  select jsonb_build_object(
    'distance_m', f.distance_m,
    'fuel_type', f.fuel_type,
    'litres_per_100km', f.litres_per_100km,
    'price_per_litre', f.price_per_litre,
    'fuel_cost', f.fuel_cost_rwf,
    'driver_shares', s.split_mode = 'all_occupants',
    'too_short', f.distance_m < s.min_trip_m,
    'shares', (select jsonb_agg(public.fuel_share(f.fuel_cost_rwf, k.riders) order by k.riders)
                 from seats, generate_series(1, seats.n) k(riders)))
  from f, public.settings s;
$$;

revoke execute on function public.fuel_cost(extensions.geography, extensions.geography, uuid) from public, anon;
revoke execute on function public.fuel_share(integer, integer) from public, anon;
revoke execute on function public.fuel_quote(double precision, double precision, double precision, double precision, uuid)
  from public, anon;
grant execute on function public.fuel_cost(extensions.geography, extensions.geography, uuid) to authenticated;
grant execute on function public.fuel_share(integer, integer) to authenticated;
grant execute on function public.fuel_quote(double precision, double precision, double precision, double precision, uuid)
  to authenticated;

-- 7. The driver application also saves the car's fuel details --------------------------------------
drop function public.submit_driver_application(text, text, text, text, text, text, integer, text);
create function public.submit_driver_application(
  licence_number        text,
  id_document_path      text,
  licence_doc_path      text,
  plate                 text,
  make_model            text,
  colour                text,
  passenger_seats       integer,
  registration_doc_path text,
  fuel_type             text default 'petrol',
  litres_per_100km      numeric default null   -- null: the default from settings
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  car_id uuid;
  l100 numeric := coalesce(litres_per_100km, (select default_litres_per_100km from public.settings));
begin
  if me is null or not public.is_active_user() then
    raise exception 'You must be signed in and not suspended' using errcode = 'insufficient_privilege';
  end if;
  -- Every document is required, and must be the user's own.
  if id_document_path is null or licence_doc_path is null or registration_doc_path is null then
    raise exception 'All three document photos are required' using errcode = 'not_null_violation';
  end if;
  if not public.is_own_document_path(me, id_document_path)
     or not public.is_own_document_path(me, licence_doc_path)
     or not public.is_own_document_path(me, registration_doc_path) then
    raise exception 'Documents must be in your own folder' using errcode = 'check_violation';
  end if;

  insert into public.drivers as d (user_id, licence_number, id_document_path, licence_doc_path)
  values (me, trim(licence_number), id_document_path, licence_doc_path)
  on conflict (user_id) do update
     set licence_number   = excluded.licence_number,
         id_document_path = excluded.id_document_path,
         licence_doc_path = excluded.licence_doc_path,
         status           = 'pending',
         rejection_reason = null,
         reviewed_at      = null,
         reviewed_by      = null,
         submitted_at     = now();

  -- One car per driver for now: update it if there is one, otherwise add it.
  select id into car_id from public.vehicles
   where driver_id = me and is_active
   order by created_at desc
   limit 1;

  if car_id is null then
    insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats, registration_doc_path,
                                 fuel_type, litres_per_100km)
    values (me, plate, trim(make_model), trim(colour), passenger_seats, registration_doc_path,
            submit_driver_application.fuel_type, l100);
  else
    update public.vehicles v
       set plate = submit_driver_application.plate,
           make_model = trim(submit_driver_application.make_model),
           colour = trim(submit_driver_application.colour),
           passenger_seats = submit_driver_application.passenger_seats,
           registration_doc_path = submit_driver_application.registration_doc_path,
           fuel_type = submit_driver_application.fuel_type,
           litres_per_100km = l100
     where v.id = car_id;
  end if;
end;
$$;
revoke execute on function public.submit_driver_application(text, text, text, text, text, text, integer, text, text, numeric)
  from public, anon;
grant execute on function public.submit_driver_application(text, text, text, text, text, text, integer, text, text, numeric)
  to authenticated;
