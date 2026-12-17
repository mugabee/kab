-- Drivers who approve each rider (idea from MOTIS, where riders request and drivers accept).
--
-- When posting, a driver may switch on "I approve each rider". Riders then send a request
-- instead of reserving at once; the driver accepts or declines it. Without the switch,
-- reserving stays instant.
--
-- A request is not a booking: it takes no seat and has no PIN. Seats, bookings and the
-- money rules stay exactly as before. Accepting a request creates the booking then.
--
--   1. rides.approve_riders and ride_series.approve_riders (copied to each repeating ride).
--   2. ride_requests: one pending request per rider and ride. The rider, the driver and
--      admins can read it; nobody writes it directly (only the functions below).
--   3. book_ride() refuses rides that need approval; request_ride() asks instead. It checks
--      the same things as book_ride() (ride open, not your own, women only, seats left) and
--      remembers the per-seat share the rider saw.
--   4. decide_request(): the driver accepts (the booking is made, with a PIN; the per-seat
--      share is never more than the rider saw when asking) or declines.
--      withdraw_request(): the rider changes their mind.
--   5. my_requests() for "Your trips", ride_requests_for(ride) for the driver.
--   6. Notifications: ride_requested (driver), request_accepted / request_declined (rider).
--      When a ride is cancelled, its pending requests close and their riders are told.
--   7. search_rides() says whether a ride needs approval and whether you already asked.

-- 1. The switch -----------------------------------------------------------------------------------
alter table public.rides add column approve_riders boolean not null default false;
alter table public.ride_series add column approve_riders boolean not null default false;
grant insert (approve_riders), update (approve_riders) on public.rides to authenticated;
-- (ride_series: drivers already update their own rows; RLS keeps it to their own.)

create or replace function public.generate_rides_for_series(series uuid, days_ahead integer default 7)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  created integer;
  notice integer;
  today date := (now() at time zone 'Africa/Kigali')::date;
begin
  select min_notice_minutes into notice from public.settings;
  insert into public.rides (driver_id, vehicle_id, series_id, pickup, pickup_label,
                            dropoff, dropoff_label, departure_at, seats_offered,
                            trip_fare_rwf, women_only, approve_riders)
  select rs.driver_id, rs.vehicle_id, rs.id, rs.pickup, rs.pickup_label,
         rs.dropoff, rs.dropoff_label, leaves.at,
         rs.seats_offered, rs.trip_fare_rwf, rs.women_only, rs.approve_riders
  from public.ride_series rs
  join public.drivers dr on dr.user_id = rs.driver_id and dr.status = 'approved'
  join public.profiles p on p.id = rs.driver_id and not p.is_suspended
  cross join generate_series(today, today + days_ahead, interval '1 day') d
  cross join lateral (select (d::date + rs.departure_time) at time zone 'Africa/Kigali' as at) leaves
  where rs.id = series
    and rs.is_active
    and extract(isodow from d)::smallint = any (rs.repeat_days)
    and leaves.at >= now() + make_interval(mins => notice)
  on conflict (series_id, departure_at) do nothing;
  get diagnostics created = row_count;
  return created;
end;
$$;

-- 2. Requests -----------------------------------------------------------------------------------
create table public.ride_requests (
  id               uuid primary key default gen_random_uuid(),
  ride_id          uuid not null references public.rides (id) on delete cascade,
  rider_id         uuid not null references public.profiles (id) on delete cascade,
  seats            smallint not null check (seats between 1 and 7),
  quoted_share_rwf integer not null check (quoted_share_rwf >= 0),  -- per seat, when asking
  status           text not null default 'pending'
                   check (status in ('pending', 'accepted', 'declined', 'withdrawn', 'closed')),
  booking_id       uuid references public.bookings (id) on delete set null,
  created_at       timestamptz not null default now(),
  decided_at       timestamptz
);
create unique index ride_requests_one_pending on public.ride_requests (ride_id, rider_id) where status = 'pending';
create index ride_requests_rider_idx on public.ride_requests (rider_id);

alter table public.ride_requests enable row level security;
create policy ride_requests_read on public.ride_requests for select to authenticated
  using (rider_id = auth.uid()
         or exists (select 1 from public.rides r where r.id = ride_id and r.driver_id = auth.uid())
         or public.is_admin());
revoke all on public.ride_requests from anon, authenticated;
grant select on public.ride_requests to authenticated;

alter type public.notification_kind add value 'ride_requested';
alter type public.notification_kind add value 'request_accepted';
alter type public.notification_kind add value 'request_declined';

-- Checks shared by reserving and requesting: the ride is open, not your own, women-only rules,
-- not already joined or asked, and enough seats left. Locks the ride row.
create function public.check_can_join(ride uuid, wanted integer)
returns public.rides
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.rides;
begin
  if me is null or not public.is_active_user() then
    raise exception 'You must be signed in and not suspended' using errcode = 'insufficient_privilege';
  end if;
  if wanted < 1 or wanted > 7 then
    raise exception 'Choose 1 to 7 seats' using errcode = 'check_violation';
  end if;
  select * into r from public.rides where id = ride for update;
  if r.id is null or r.status <> 'scheduled' or r.departure_at <= now() then
    raise exception 'This ride is no longer available' using errcode = 'check_violation';
  end if;
  if r.driver_id = me then
    raise exception 'You cannot join your own ride' using errcode = 'check_violation';
  end if;
  if r.women_only and coalesce((select p.gender from public.profiles p where p.id = me), '') <> 'female' then
    raise exception 'This ride is for women only' using errcode = 'check_violation';
  end if;
  if exists (select 1 from public.bookings b where b.ride_id = ride and b.rider_id = me and b.status = 'booked') then
    raise exception 'You have already joined this ride' using errcode = 'unique_violation';
  end if;
  if exists (select 1 from public.ride_requests q where q.ride_id = ride and q.rider_id = me and q.status = 'pending') then
    raise exception 'You have already asked to join this ride' using errcode = 'unique_violation';
  end if;
  if r.seats_booked >= r.seats_offered then
    raise exception 'This ride is full' using errcode = 'check_violation';
  end if;
  if r.seats_booked + wanted > r.seats_offered then
    raise exception 'Only % seats left on this ride', r.seats_offered - r.seats_booked
      using errcode = 'check_violation', detail = (r.seats_offered - r.seats_booked)::text;
  end if;
  return r;
end;
$$;
revoke execute on function public.check_can_join(uuid, integer) from public, anon, authenticated;

-- 3. Reserving (instant rides only) and requesting ---------------------------------------------------------
create or replace function public.book_ride(ride uuid, seats integer default 1,
                                            out booking_id uuid, out pin text, out quoted_share_rwf integer)
language plpgsql
security definer
set search_path = ''
as $$
declare
  wanted integer := coalesce(book_ride.seats, 1);
  r public.rides := public.check_can_join(ride, wanted);
begin
  if r.approve_riders then
    raise exception 'This driver approves each rider: send a request' using errcode = 'check_violation';
  end if;
  update public.rides set seats_booked = seats_booked + wanted where id = ride;
  quoted_share_rwf := public.fuel_share(r.fuel_cost_rwf, r.seats_booked + wanted);
  pin := lpad(floor(random() * 10000)::integer::text, 4, '0');
  insert into public.bookings (ride_id, rider_id, pin, quoted_share_rwf, seats)
  values (ride, auth.uid(), book_ride.pin, book_ride.quoted_share_rwf, wanted)
  returning id into booking_id;
end;
$$;

create function public.request_ride(ride uuid, seats integer default 1)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  wanted integer := coalesce(request_ride.seats, 1);
  r public.rides := public.check_can_join(ride, wanted);
  new_id uuid;
begin
  if not r.approve_riders then
    raise exception 'This ride needs no request: reserve a seat' using errcode = 'check_violation';
  end if;
  insert into public.ride_requests (ride_id, rider_id, seats, quoted_share_rwf)
  values (ride, auth.uid(), wanted, public.fuel_share(r.fuel_cost_rwf, r.seats_booked + wanted))
  returning id into new_id;

  insert into public.notifications (user_id, kind, ride_id, actor_name)
  select r.driver_id, 'ride_requested', r.id, p.first_name from public.profiles p where p.id = auth.uid();
  return new_id;
end;
$$;
revoke execute on function public.request_ride(uuid, integer) from public, anon;
grant execute on function public.request_ride(uuid, integer) to authenticated;

-- 4. Deciding and withdrawing ---------------------------------------------------------------------------
-- Returns the new booking's id when accepted, null when declined.
create function public.decide_request(request uuid, accept boolean)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  q public.ride_requests;
  r public.rides;
  per_seat integer;
  new_booking uuid;
begin
  select * into q from public.ride_requests where id = request for update;
  if q.id is null or q.status <> 'pending' then
    raise exception 'Request not found' using errcode = 'no_data_found';
  end if;
  select * into r from public.rides where id = q.ride_id for update;
  if r.driver_id is distinct from auth.uid() then
    raise exception 'Request not found' using errcode = 'no_data_found';
  end if;

  if not accept then
    update public.ride_requests set status = 'declined', decided_at = now() where id = q.id;
    insert into public.notifications (user_id, kind, ride_id) values (q.rider_id, 'request_declined', r.id);
    return null;
  end if;

  if r.status <> 'scheduled' or r.departure_at <= now() then
    raise exception 'This ride is no longer available' using errcode = 'check_violation';
  end if;
  if r.seats_booked + q.seats > r.seats_offered then
    raise exception 'Only % seats left on this ride', r.seats_offered - r.seats_booked
      using errcode = 'check_violation', detail = (r.seats_offered - r.seats_booked)::text;
  end if;

  -- Never more per seat than the rider saw when asking.
  per_seat := least(q.quoted_share_rwf, public.fuel_share(r.fuel_cost_rwf, r.seats_booked + q.seats));
  update public.rides set seats_booked = seats_booked + q.seats where id = r.id;
  insert into public.bookings (ride_id, rider_id, pin, quoted_share_rwf, seats)
  values (r.id, q.rider_id, lpad(floor(random() * 10000)::integer::text, 4, '0'), per_seat, q.seats)
  returning id into new_booking;
  update public.ride_requests set status = 'accepted', decided_at = now(), booking_id = new_booking where id = q.id;
  insert into public.notifications (user_id, kind, ride_id) values (q.rider_id, 'request_accepted', r.id);
  return new_booking;
end;
$$;
revoke execute on function public.decide_request(uuid, boolean) from public, anon;
grant execute on function public.decide_request(uuid, boolean) to authenticated;

create function public.withdraw_request(request uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.ride_requests set status = 'withdrawn', decided_at = now()
   where id = request and rider_id = auth.uid() and status = 'pending';
  if not found then
    raise exception 'Request not found' using errcode = 'no_data_found';
  end if;
end;
$$;
revoke execute on function public.withdraw_request(uuid) from public, anon;
grant execute on function public.withdraw_request(uuid) to authenticated;

-- 5. Lists for the app ----------------------------------------------------------------------------------
-- The rider's requests that are still waiting or were declined recently, with the ride.
create function public.my_requests()
returns table (request_id uuid, status text, seats integer, quoted_total_rwf integer,
               ride_id uuid, ride_status public.ride_status, departure_at timestamptz,
               pickup_label text, dropoff_label text, driver_first_name text, driver_photo_path text,
               driver_id uuid)
language sql
stable
security definer
set search_path = ''
as $$
  select q.id, q.status, q.seats::integer, q.quoted_share_rwf * q.seats,
         r.id, r.status, r.departure_at, r.pickup_label, r.dropoff_label,
         p.first_name, p.photo_path, r.driver_id
  from public.ride_requests q
  join public.rides r on r.id = q.ride_id
  join public.profiles p on p.id = r.driver_id
  where q.rider_id = auth.uid()
    and q.status in ('pending', 'declined', 'closed')
    and r.departure_at > now() - interval '1 day'
  order by r.departure_at, q.created_at;
$$;
revoke execute on function public.my_requests() from public, anon;
grant execute on function public.my_requests() to authenticated;

-- The pending requests for one of the driver's rides (first name, photo and rating only).
create function public.ride_requests_for(ride uuid)
returns table (request_id uuid, rider_id uuid, first_name text, photo_path text, seats integer,
               rating numeric, rating_count integer, asked_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select q.id, q.rider_id, p.first_name, p.photo_path, q.seats::integer, rt.average, rt.count, q.created_at
  from public.ride_requests q
  join public.rides r on r.id = q.ride_id
  join public.profiles p on p.id = q.rider_id
  cross join lateral public.rating_of(q.rider_id) rt
  where q.ride_id = ride and q.status = 'pending'
    and (r.driver_id = auth.uid() or public.is_admin())
  order by q.created_at;
$$;
revoke execute on function public.ride_requests_for(uuid) from public, anon;
grant execute on function public.ride_requests_for(uuid) to authenticated;

-- How many requests wait on each of the driver's upcoming rides (for "Your rides").
create function public.my_pending_requests()
returns table (ride_id uuid, waiting integer)
language sql
stable
security definer
set search_path = ''
as $$
  select q.ride_id, count(*)::integer
  from public.ride_requests q
  join public.rides r on r.id = q.ride_id
  where r.driver_id = auth.uid() and q.status = 'pending' and r.status = 'scheduled'
  group by q.ride_id;
$$;
revoke execute on function public.my_pending_requests() from public, anon;
grant execute on function public.my_pending_requests() to authenticated;

-- 6. A cancelled or started ride closes its pending requests --------------------------------------------------
create or replace function public.notify_ride_cancelled()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.status <> 'cancelled' and new.status = 'cancelled' then
    insert into public.notifications (user_id, kind, ride_id)
    select b.rider_id, 'ride_cancelled', new.id
      from public.bookings b
     where b.ride_id = new.id and b.status = 'booked';
    insert into public.notifications (user_id, kind, ride_id)
    select q.rider_id, 'ride_cancelled', new.id
      from public.ride_requests q
     where q.ride_id = new.id and q.status = 'pending';
  end if;
  if new.status <> 'scheduled' and old.status = 'scheduled' then
    update public.ride_requests set status = 'closed', decided_at = now()
     where ride_id = new.id and status = 'pending';
  end if;
  return new;
end;
$$;

-- 7. Search results ---------------------------------------------------------------------------------------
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
  driver_id uuid, driver_preferences text[],
  approve_riders boolean, already_requested boolean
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
         c.driver_id, p.preferences,
         c.approve_riders,
         exists (select 1 from public.ride_requests q where q.ride_id = c.id and q.rider_id = me.id and q.status = 'pending')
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
