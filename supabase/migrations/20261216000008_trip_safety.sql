-- Trip safety (Phase 3): live car location, SOS and trip-sharing links.
--
-- 1. Live location: during a trip the driver's phone sends its position. Only the latest
--    position is kept, only the trip's riders (and admins) can read it, and it is deleted
--    when the trip ends or is cancelled.
-- 2. SOS: a rider or the driver presses SOS. The app calls 112 and every admin gets an
--    alert with the last known position. It works even for a suspended account.
-- 3. Trip sharing: a rider (or the driver) gets a private link to send to family. The page
--    behind it (Edge Function trip-share) shows the driver's first name, the car, the plate,
--    the route and the car's latest position, and stops working when the trip ends.

-- 1. Live car location -------------------------------------------------------------------------------------
create table public.ride_locations (
  ride_id uuid primary key references public.rides (id) on delete cascade,
  lat double precision not null check (lat between -90 and 90),
  lng double precision not null check (lng between -180 and 180),
  updated_at timestamptz not null default now()
);

-- True if the signed-in user may follow this ride's car: its driver, a rider booked on it, or
-- an admin, and only while the trip is under way.
create function public.can_follow_ride(ride uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_admin() or exists (
    select 1 from public.rides r
    where r.id = can_follow_ride.ride and r.status = 'in_progress'
      and (r.driver_id = auth.uid()
           or exists (select 1 from public.bookings b
                      where b.ride_id = r.id and b.rider_id = auth.uid() and b.status = 'booked'))
  );
$$;
revoke execute on function public.can_follow_ride(uuid) from public, anon;
grant execute on function public.can_follow_ride(uuid) to authenticated;

-- RLS: read while you may follow the ride; nobody writes directly (update_ride_location does).
alter table public.ride_locations enable row level security;
grant select on public.ride_locations to authenticated;
create policy ride_locations_read on public.ride_locations for select to authenticated
  using (public.can_follow_ride(ride_id));

-- Riders see the car move without reloading.
alter publication supabase_realtime add table public.ride_locations;

-- The driver's phone sends its position during the trip.
create function public.update_ride_location(ride uuid, lat double precision, lng double precision)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_active_user() then
    raise exception 'You must be signed in and not suspended' using errcode = 'insufficient_privilege';
  end if;
  if not exists (select 1 from public.rides r
                 where r.id = update_ride_location.ride and r.driver_id = auth.uid() and r.status = 'in_progress') then
    raise exception 'Only the driver can share the car''s position, during the trip' using errcode = 'insufficient_privilege';
  end if;
  insert into public.ride_locations (ride_id, lat, lng, updated_at)
  values (update_ride_location.ride, update_ride_location.lat, update_ride_location.lng, now())
  on conflict (ride_id) do update set lat = excluded.lat, lng = excluded.lng, updated_at = excluded.updated_at;
end;
$$;
revoke execute on function public.update_ride_location(uuid, double precision, double precision) from public, anon;
grant execute on function public.update_ride_location(uuid, double precision, double precision) to authenticated;

-- When a trip ends or is cancelled, its position is forgotten.
create function public.forget_ride_location()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.ride_locations where ride_id = new.id;
  return null;
end;
$$;
revoke execute on function public.forget_ride_location() from public, anon, authenticated;
create trigger rides_forget_location
  after update of status on public.rides
  for each row when (new.status in ('completed', 'cancelled'))
  execute function public.forget_ride_location();

-- 2. SOS -----------------------------------------------------------------------------------------------------
alter type public.notification_kind add value 'sos';

create table public.sos_alerts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  ride_id uuid references public.rides (id) on delete set null,
  lat double precision check (lat between -90 and 90),
  lng double precision check (lng between -180 and 180),
  created_at timestamptz not null default now(),
  resolved_at timestamptz,
  resolved_by uuid references public.profiles (id) on delete set null
);
create index sos_alerts_open_idx on public.sos_alerts (created_at) where resolved_at is null;

-- RLS: you read your own alerts; admins read all. Writes go through raise_sos / resolve_sos.
alter table public.sos_alerts enable row level security;
grant select on public.sos_alerts to authenticated;
create policy sos_alerts_read on public.sos_alerts for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

-- Pressing SOS. The position is the phone's if it has one, otherwise the car's last position.
-- Pressing again within a minute does not alert the admins twice.
create function public.raise_sos(ride uuid default null, lat double precision default null,
                                 lng double precision default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  alert_id uuid;
  car public.ride_locations;
begin
  -- Suspended users can still ask for help: only being signed in is required.
  if me is null then
    raise exception 'You must be signed in' using errcode = 'insufficient_privilege';
  end if;
  if raise_sos.ride is not null and not exists (
       select 1 from public.rides r
       where r.id = raise_sos.ride
         and (r.driver_id = me
              or exists (select 1 from public.bookings b
                         where b.ride_id = r.id and b.rider_id = me and b.status = 'booked'))) then
    raise exception 'Not your ride' using errcode = 'insufficient_privilege';
  end if;

  select a.id into alert_id from public.sos_alerts a
  where a.user_id = me and a.resolved_at is null and a.created_at > now() - interval '1 minute'
  order by a.created_at desc limit 1;
  if alert_id is not null then
    return alert_id;
  end if;

  if raise_sos.lat is null or raise_sos.lng is null then
    select * into car from public.ride_locations where ride_id = raise_sos.ride;
  end if;
  insert into public.sos_alerts (user_id, ride_id, lat, lng)
  values (me, raise_sos.ride,
          coalesce(raise_sos.lat, car.lat), coalesce(raise_sos.lng, car.lng))
  returning id into alert_id;

  -- Every admin is told at once (a phone push will follow when push is set up).
  insert into public.notifications (user_id, kind, ride_id, actor_name)
  select p.id, 'sos'::text::public.notification_kind, raise_sos.ride,
         (select first_name from public.profiles where id = me)
  from public.profiles p
  where p.is_admin and not p.is_suspended;
  return alert_id;
end;
$$;
revoke execute on function public.raise_sos(uuid, double precision, double precision) from public, anon;
grant execute on function public.raise_sos(uuid, double precision, double precision) to authenticated;

-- Open alerts, for admins. The phone number is included so an admin can call back:
-- KAB staff, not other users (the guide keeps phone numbers from other users).
create function public.open_sos_alerts()
returns table (alert_id uuid, created_at timestamptz, first_name text, phone text,
               ride_id uuid, ride_label text, lat double precision, lng double precision)
language sql
stable
security definer
set search_path = ''
as $$
  select a.id, a.created_at, p.first_name, u.phone, a.ride_id,
         r.pickup_label || ' → ' || r.dropoff_label, a.lat, a.lng
  from public.sos_alerts a
  join public.profiles p on p.id = a.user_id
  join auth.users u on u.id = a.user_id
  left join public.rides r on r.id = a.ride_id
  where a.resolved_at is null and public.is_admin()
  order by a.created_at desc;
$$;
revoke execute on function public.open_sos_alerts() from public, anon;
grant execute on function public.open_sos_alerts() to authenticated;

create function public.resolve_sos(alert uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'Admins only' using errcode = 'insufficient_privilege';
  end if;
  update public.sos_alerts set resolved_at = now(), resolved_by = auth.uid()
  where id = resolve_sos.alert and resolved_at is null;
end;
$$;
revoke execute on function public.resolve_sos(uuid) from public, anon;
grant execute on function public.resolve_sos(uuid) to authenticated;

-- 3. Trip-sharing links -----------------------------------------------------------------------------------
create table public.trip_shares (
  token text primary key check (token ~ '^[0-9a-f]{32}$'),
  ride_id uuid not null references public.rides (id) on delete cascade,
  created_by uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint trip_shares_once unique (ride_id, created_by)
);
-- RLS on, no policies: nobody reads tokens directly. share_trip() gives you your own link.
alter table public.trip_shares enable row level security;

-- Your private link for a ride you are on (the same link if you ask again).
create function public.share_trip(ride uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  t text;
begin
  if me is null or not public.is_active_user() then
    raise exception 'You must be signed in and not suspended' using errcode = 'insufficient_privilege';
  end if;
  if not exists (
       select 1 from public.rides r
       where r.id = share_trip.ride and r.status in ('scheduled', 'in_progress')
         and (r.driver_id = me
              or exists (select 1 from public.bookings b
                         where b.ride_id = r.id and b.rider_id = me and b.status = 'booked'))) then
    raise exception 'You can share only an upcoming trip you are on' using errcode = 'insufficient_privilege';
  end if;
  select s.token into t from public.trip_shares s where s.ride_id = share_trip.ride and s.created_by = me;
  if t is null then
    t := encode(extensions.gen_random_bytes(16), 'hex');
    insert into public.trip_shares (token, ride_id, created_by) values (t, share_trip.ride, me);
  end if;
  return t;
end;
$$;
revoke execute on function public.share_trip(uuid) from public, anon;
grant execute on function public.share_trip(uuid) to authenticated;

-- What the shared page shows. Only the Edge Function (service role) can call this; nothing
-- is returned once the trip has ended or was cancelled.
create function public.shared_trip(token text)
returns table (driver_first_name text, car_make_model text, car_colour text, car_plate text,
               pickup_label text, dropoff_label text, departure_at timestamptz, status public.ride_status,
               lat double precision, lng double precision, location_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select p.first_name, v.make_model, v.colour, v.plate, r.pickup_label, r.dropoff_label,
         r.departure_at, r.status, l.lat, l.lng, l.updated_at
  from public.trip_shares s
  join public.rides r on r.id = s.ride_id
  join public.profiles p on p.id = r.driver_id
  join public.vehicles v on v.id = r.vehicle_id
  left join public.ride_locations l on l.ride_id = r.id
  where s.token = shared_trip.token and r.status in ('scheduled', 'in_progress');
$$;
revoke execute on function public.shared_trip(text) from public, anon, authenticated;
grant execute on function public.shared_trip(text) to service_role;
