-- Ride preferences and a person's profile page (ideas from MOTIS "profile features", rewritten).
--
--   1. profiles.about (a short "about me") and profiles.preferences (a few ride preferences
--      from a fixed list: no smoking, pets OK, quiet ride, music, children OK, room for luggage).
--      Each person edits their own; the list of allowed values is checked here.
--   2. person_profile(person): what any signed-in user may see about someone: first name,
--      photo, about, preferences, rating, member since, and how many trips they have made.
--      Never the phone number or gender. Suspended people are not shown.
--   3. search_rides() also returns the driver's id (to open their profile) and preferences.
--
-- Written comments in ratings stay private: others see only the average and count.

-- 1. About and preferences --------------------------------------------------------------------
alter table public.profiles
  add column about text check (about is null or char_length(about) <= 200),
  add column preferences text[] not null default '{}'
    check (preferences <@ array['no_smoking', 'pets_ok', 'quiet', 'music', 'children_ok', 'luggage']::text[]);

grant update (about, preferences) on public.profiles to authenticated;  -- own row only (RLS)

-- 2. A person's profile page -----------------------------------------------------------------
create function public.person_profile(person uuid)
returns table (
  id uuid, first_name text, photo_path text, about text, preferences text[],
  member_since timestamptz, rating numeric, rating_count integer,
  trips_driven integer, trips_ridden integer
)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.first_name, p.photo_path, p.about, p.preferences, p.created_at,
         rt.average, rt.count,
         (select count(*)::integer from public.rides r
           where r.driver_id = p.id and r.status = 'completed'),
         (select count(*)::integer from public.bookings b
           join public.rides r on r.id = b.ride_id
           where b.rider_id = p.id and b.boarded_at is not null and r.status = 'completed')
  from public.profiles p
  cross join lateral public.rating_of(p.id) rt
  where p.id = person
    and not p.is_suspended
    and auth.uid() is not null;
$$;
revoke execute on function public.person_profile(uuid) from public, anon;
grant execute on function public.person_profile(uuid) to authenticated;

-- 3. Search results: the driver's id and preferences -------------------------------------------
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
  driver_rating numeric, driver_rating_count integer,
  driver_id uuid, driver_preferences text[]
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
         rt.average, rt.count,
         c.driver_id, p.preferences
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
