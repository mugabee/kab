-- Ratings both ways, after a trip (Phase 3).
--
-- After a trip ends, the driver and each rider who boarded can rate each other once:
-- 1 to 5 stars and an optional short comment. Others see only a person's average and
-- the number of ratings, never who gave which rating. Comments are read by admins only
-- (for safety reviews); they are not shown to the person rated.

-- 1. The table ------------------------------------------------------------------------------------------
create table public.ratings (
  id uuid primary key default gen_random_uuid(),
  ride_id uuid not null references public.rides (id) on delete cascade,
  rater_id uuid not null references public.profiles (id) on delete cascade,
  ratee_id uuid not null references public.profiles (id) on delete cascade,
  stars smallint not null check (stars between 1 and 5),
  comment text check (comment is null or char_length(comment) <= 300),
  created_at timestamptz not null default now(),
  constraint ratings_once unique (ride_id, rater_id, ratee_id),
  constraint ratings_not_self check (rater_id <> ratee_id)
);
create index ratings_ratee_idx on public.ratings (ratee_id);

-- RLS: you read the ratings you gave; admins read all. Nobody writes directly:
-- ratings are added only by rate_trip(), which checks who was on the trip.
alter table public.ratings enable row level security;
grant select on public.ratings to authenticated;
create policy ratings_read_own on public.ratings for select to authenticated
  using (rater_id = auth.uid() or public.is_admin());

-- 2. A person's average (one decimal) and number of ratings -----------------------------------------------
create function public.rating_of(person uuid)
returns table (average numeric, count integer)
language sql
stable
security definer
set search_path = ''
as $$
  select round(avg(stars)::numeric, 1), count(*)::integer
  from public.ratings where ratee_id = person;
$$;
revoke execute on function public.rating_of(uuid) from public, anon;
grant execute on function public.rating_of(uuid) to authenticated;

-- 3. Rating someone after a trip ---------------------------------------------------------------------------
-- The ride must be completed. The driver may rate a rider who boarded; a rider who boarded
-- may rate the driver. Riders do not rate each other. Once per pair and ride.
create function public.rate_trip(ride uuid, person uuid, stars integer, comment text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.rides;
  me uuid := auth.uid();
  clean text := nullif(btrim(rate_trip.comment), '');
begin
  if me is null or not public.is_active_user() then
    raise exception 'You must be signed in and not suspended' using errcode = 'insufficient_privilege';
  end if;
  if rate_trip.stars is null or rate_trip.stars not between 1 and 5 then
    raise exception 'Stars must be from 1 to 5' using errcode = 'check_violation';
  end if;
  select * into r from public.rides where id = rate_trip.ride;
  if r.id is null or r.status <> 'completed' then
    raise exception 'You can rate only after the trip has ended' using errcode = 'check_violation';
  end if;
  if not (
       -- the driver rates a rider who boarded
       (r.driver_id = me and exists (
          select 1 from public.bookings b
          where b.ride_id = r.id and b.rider_id = rate_trip.person and b.boarded_at is not null))
       -- a rider who boarded rates the driver
    or (r.driver_id = rate_trip.person and exists (
          select 1 from public.bookings b
          where b.ride_id = r.id and b.rider_id = me and b.boarded_at is not null))
  ) then
    raise exception 'You can rate only people you travelled with' using errcode = 'insufficient_privilege';
  end if;
  insert into public.ratings (ride_id, rater_id, ratee_id, stars, comment)
  values (r.id, me, rate_trip.person, rate_trip.stars, clean);
exception
  when unique_violation then
    raise exception 'You have already rated this trip' using errcode = 'unique_violation';
end;
$$;
revoke execute on function public.rate_trip(uuid, uuid, integer, text) from public, anon;
grant execute on function public.rate_trip(uuid, uuid, integer, text) to authenticated;

-- 4. Ratings in search results, ride details and Your trips --------------------------------------------------
drop function public.search_rides(double precision, double precision, double precision, double precision, timestamptz);
create function public.search_rides(
  pickup_lng double precision, pickup_lat double precision,
  dropoff_lng double precision, dropoff_lat double precision,
  leave_at timestamptz
)
returns table (
  ride_id uuid, departure_at timestamptz, pickup_label text, dropoff_label text,
  pickup_lat double precision, pickup_lng double precision, dropoff_lat double precision, dropoff_lng double precision,
  seats_offered integer, seats_left integer, fuel_cost_rwf integer, share_if_join_rwf integer,
  women_only boolean, already_joined boolean, pickup_walk_m integer, dropoff_walk_m integer,
  driver_first_name text, driver_photo_path text, car_make_model text, car_colour text,
  driver_rating numeric, driver_rating_count integer
)
language sql
stable
security definer
set search_path = ''
as $$
  with me as (
    select auth.uid() as id,
           coalesce((select p.gender from public.profiles p where p.id = auth.uid()), '') = 'female' as female
  ), want as (
    select extensions.st_setsrid(extensions.st_makepoint(pickup_lng, pickup_lat), 4326) as a,
           extensions.st_setsrid(extensions.st_makepoint(dropoff_lng, dropoff_lat), 4326) as b,
           s.match_radius_m as radius,
           make_interval(mins => s.match_window_minutes) as window_
    from public.settings s
  ), candidates as (
    select r.*,
           -- The route: a straight line for now (see the note at the top).
           extensions.st_makeline(r.pickup::extensions.geometry, r.dropoff::extensions.geometry) as route
    from public.rides r, want
    where r.status = 'scheduled'
      and r.departure_at > now()
      and r.departure_at between leave_at - want.window_ and leave_at + want.window_
  )
  select c.id, c.departure_at, c.pickup_label, c.dropoff_label,
         extensions.st_y(c.pickup::extensions.geometry), extensions.st_x(c.pickup::extensions.geometry),
         extensions.st_y(c.dropoff::extensions.geometry), extensions.st_x(c.dropoff::extensions.geometry),
         c.seats_offered, c.seats_offered - c.seats_booked,
         c.fuel_cost_rwf, public.fuel_share(c.fuel_cost_rwf, c.seats_booked + 1),
         c.women_only,
         exists (select 1 from public.bookings b where b.ride_id = c.id and b.rider_id = me.id and b.status = 'booked'),
         round(extensions.st_distance(c.route::extensions.geography, want.a::extensions.geography))::integer,
         round(extensions.st_distance(c.route::extensions.geography, want.b::extensions.geography))::integer,
         p.first_name, p.photo_path, v.make_model, v.colour,
         rt.average, rt.count
  from candidates c
  cross join want
  cross join me
  join public.profiles p on p.id = c.driver_id and not p.is_suspended
  join public.vehicles v on v.id = c.vehicle_id
  cross join lateral public.rating_of(c.driver_id) rt
  where me.id is not null
    and c.driver_id <> me.id
    and (c.seats_booked < c.seats_offered
         or exists (select 1 from public.bookings b where b.ride_id = c.id and b.rider_id = me.id and b.status = 'booked'))
    and (not c.women_only or me.female)
    and extensions.st_dwithin(c.route::extensions.geography, want.a::extensions.geography, want.radius)
    and extensions.st_dwithin(c.route::extensions.geography, want.b::extensions.geography, want.radius)
    and extensions.st_linelocatepoint(c.route, want.a) < extensions.st_linelocatepoint(c.route, want.b)
  order by abs(extract(epoch from c.departure_at - leave_at)), c.departure_at
  limit 50;
$$;

revoke execute on function public.search_rides(double precision, double precision, double precision, double precision, timestamptz)
  from public, anon;
grant execute on function public.search_rides(double precision, double precision, double precision, double precision, timestamptz)
  to authenticated;

-- Your trips: the driver's rating, and whether you have rated this trip.
drop function public.my_bookings();
create function public.my_bookings()
returns table (
  booking_id uuid, status public.booking_status, pin text, share_rwf integer, quoted_share_rwf integer,
  ride_id uuid, ride_status public.ride_status, departure_at timestamptz,
  pickup_label text, dropoff_label text, women_only boolean,
  driver_first_name text, driver_photo_path text, car_make_model text, car_colour text, car_plate text,
  boarded boolean, final_share_rwf integer, paid_method text, collect_fuel_shares boolean,
  driver_id uuid, driver_rating numeric, driver_rating_count integer, my_stars smallint
)
language sql
stable
security definer
set search_path = ''
as $$
  select b.id, b.status, b.pin, coalesce(b.final_share_rwf, public.rider_share(b.id)), b.quoted_share_rwf,
         r.id, r.status, r.departure_at, r.pickup_label, r.dropoff_label, r.women_only,
         p.first_name, p.photo_path, v.make_model, v.colour, v.plate,
         b.boarded_at is not null, b.final_share_rwf, b.paid_method,
         (select s.collect_fuel_shares from public.settings s),
         r.driver_id, rt.average, rt.count,
         (select g.stars from public.ratings g
          where g.ride_id = r.id and g.rater_id = auth.uid() and g.ratee_id = r.driver_id)
  from public.bookings b
  join public.rides r on r.id = b.ride_id
  join public.profiles p on p.id = r.driver_id
  join public.vehicles v on v.id = r.vehicle_id
  cross join lateral public.rating_of(r.driver_id) rt
  where b.rider_id = auth.uid()
  order by r.departure_at desc, b.created_at desc;
$$;
revoke execute on function public.my_bookings() from public, anon;
grant execute on function public.my_bookings() to authenticated;

-- The driver's list of riders: each rider's rating, and the stars the driver gave on this ride.
drop function public.ride_riders(uuid);
create function public.ride_riders(ride uuid)
returns table (booking_id uuid, first_name text, photo_path text, share_rwf integer, joined_at timestamptz,
               boarded boolean, final_share_rwf integer, paid_method text, pin_locked boolean,
               rider_id uuid, rating numeric, rating_count integer, my_stars smallint)
language sql
stable
security definer
set search_path = ''
as $$
  select b.id, p.first_name, p.photo_path, coalesce(b.final_share_rwf, public.rider_share(b.id)), b.created_at,
         b.boarded_at is not null, b.final_share_rwf, b.paid_method, b.pin_attempts >= 10,
         b.rider_id, rt.average, rt.count,
         (select g.stars from public.ratings g
          where g.ride_id = r.id and g.rater_id = auth.uid() and g.ratee_id = b.rider_id)
  from public.bookings b
  join public.rides r on r.id = b.ride_id
  join public.profiles p on p.id = b.rider_id
  cross join lateral public.rating_of(b.rider_id) rt
  where b.ride_id = ride and b.status = 'booked'
    and (r.driver_id = auth.uid() or public.is_admin())
  order by b.created_at;
$$;
revoke execute on function public.ride_riders(uuid) from public, anon;
grant execute on function public.ride_riders(uuid) to authenticated;
