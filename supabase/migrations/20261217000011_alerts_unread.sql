-- Ride alerts, unread chat counts, and the ride's points for "Find this trip again".
--
-- 1. Ride alerts: when a search finds nothing suitable, a rider can ask to be told
--    when a driver posts a ride on that route around that time of day. The database
--    checks each new ride against active alerts, with the same rules as search_rides()
--    (within match_radius_m of both places, in the right direction, within
--    match_window_minutes of the time of day). Up to 5 active alerts per rider; each
--    lasts 30 days. At most one alert per driver per hour, so a repeating ride that
--    creates many dates at once sends one notification, not ten.
-- 2. Unread chat: chat_reads keeps when each person last opened each ride's chat.
-- 3. my_bookings() also returns the ride's pickup and drop-off points.

-- 1. Ride alerts ------------------------------------------------------------------

create table public.ride_alerts (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references public.profiles (id) on delete cascade,
  pickup_name   text not null check (char_length(pickup_name) between 1 and 120),
  pickup        extensions.geography(Point, 4326) not null,
  dropoff_name  text not null check (char_length(dropoff_name) between 1 and 120),
  dropoff       extensions.geography(Point, 4326) not null,
  leave_minute  smallint not null check (leave_minute between 0 and 1439), -- Kigali time of day
  created_at    timestamptz not null default now(),
  expires_at    timestamptz not null default now() + interval '30 days'
);
create index ride_alerts_user_idx on public.ride_alerts (user_id);
create index ride_alerts_active_idx on public.ride_alerts (expires_at);

alter table public.ride_alerts enable row level security;
revoke all on public.ride_alerts from anon, authenticated;
grant select, delete on public.ride_alerts to authenticated;
create policy ride_alerts_own_read on public.ride_alerts for select to authenticated
  using (user_id = auth.uid());
create policy ride_alerts_own_delete on public.ride_alerts for delete to authenticated
  using (user_id = auth.uid());

alter type public.notification_kind add value 'ride_alert';

-- Minutes after midnight, Kigali time.
create function public.kigali_minute(at timestamptz)
returns smallint
language sql
immutable
set search_path = ''
as $$
  select (extract(hour from at at time zone 'Africa/Kigali') * 60
        + extract(minute from at at time zone 'Africa/Kigali'))::smallint;
$$;

create function public.create_ride_alert(pickup_name text, pickup_lat double precision, pickup_lng double precision,
                                         dropoff_name text, dropoff_lat double precision, dropoff_lng double precision,
                                         leave_at timestamptz)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  new_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Sign in first' using errcode = 'insufficient_privilege';
  end if;
  if (select count(*) from public.ride_alerts a where a.user_id = auth.uid() and a.expires_at > now()) >= 5 then
    raise exception 'You can have up to 5 ride alerts' using errcode = 'check_violation';
  end if;
  insert into public.ride_alerts (user_id, pickup_name, pickup, dropoff_name, dropoff, leave_minute)
  values (auth.uid(), trim(create_ride_alert.pickup_name),
          extensions.st_setsrid(extensions.st_makepoint(pickup_lng, pickup_lat), 4326)::extensions.geography,
          trim(create_ride_alert.dropoff_name),
          extensions.st_setsrid(extensions.st_makepoint(dropoff_lng, dropoff_lat), 4326)::extensions.geography,
          public.kigali_minute(leave_at))
  returning id into new_id;
  return new_id;
end;
$$;

create function public.my_ride_alerts()
returns table (id uuid, pickup_name text, pickup_lat double precision, pickup_lng double precision,
               dropoff_name text, dropoff_lat double precision, dropoff_lng double precision,
               leave_minute smallint, expires_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select a.id, a.pickup_name,
         extensions.st_y(a.pickup::extensions.geometry), extensions.st_x(a.pickup::extensions.geometry),
         a.dropoff_name,
         extensions.st_y(a.dropoff::extensions.geometry), extensions.st_x(a.dropoff::extensions.geometry),
         a.leave_minute, a.expires_at
  from public.ride_alerts a
  where a.user_id = auth.uid() and a.expires_at > now()
  order by a.created_at;
$$;

-- Does this ride suit this alert? The same rules as search_rides().
create function public.ride_suits_alert(r public.rides, a public.ride_alerts)
returns boolean
language sql
stable
set search_path = ''
as $$
  with s as (select st.match_radius_m as radius, st.match_window_minutes as win from public.settings st),
       line as (select extensions.st_makeline(r.pickup::extensions.geometry, r.dropoff::extensions.geometry) as route)
  select r.status = 'scheduled'
     and r.departure_at > now()
     and r.driver_id <> a.user_id
     and a.expires_at > now()
     and r.seats_booked < r.seats_offered
     and (not r.women_only or coalesce((select p.gender from public.profiles p where p.id = a.user_id), '') = 'female')
     and least(abs(public.kigali_minute(r.departure_at) - a.leave_minute),
               1440 - abs(public.kigali_minute(r.departure_at) - a.leave_minute)) <= s.win
     and extensions.st_dwithin(line.route::extensions.geography, a.pickup, s.radius)
     and extensions.st_dwithin(line.route::extensions.geography, a.dropoff, s.radius)
     and extensions.st_linelocatepoint(line.route, a.pickup::extensions.geometry)
       < extensions.st_linelocatepoint(line.route, a.dropoff::extensions.geometry)
  from s, line;
$$;

create function public.notify_ride_alerts()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (select 1 from public.profiles p where p.id = new.driver_id and p.is_suspended) then
    return new;
  end if;
  insert into public.notifications (user_id, kind, ride_id, actor_name, amount_rwf)
  select distinct on (a.user_id)
         a.user_id, 'ride_alert', new.id, p.first_name, public.fuel_share(new.fuel_cost_rwf, new.seats_booked + 1)
  from public.ride_alerts a
  join public.profiles p on p.id = new.driver_id
  where public.ride_suits_alert(new, a)
    -- One per driver per hour: a repeating ride's many dates tell the rider once.
    and not exists (
      select 1 from public.notifications n
      join public.rides r2 on r2.id = n.ride_id
      where n.user_id = a.user_id and n.kind = 'ride_alert'
        and r2.driver_id = new.driver_id and n.created_at > now() - interval '1 hour')
  order by a.user_id;
  return new;
end;
$$;

create trigger rides_notify_alerts
  after insert on public.rides
  for each row execute function public.notify_ride_alerts();

-- What a "ride_alert" notification opens: the search for the alert's route, at the
-- ride's time, so the ride shows among the results.
create function public.alert_search_for_ride(ride uuid)
returns table (pickup_name text, pickup_lat double precision, pickup_lng double precision,
               dropoff_name text, dropoff_lat double precision, dropoff_lng double precision,
               leave_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select a.pickup_name,
         extensions.st_y(a.pickup::extensions.geometry), extensions.st_x(a.pickup::extensions.geometry),
         a.dropoff_name,
         extensions.st_y(a.dropoff::extensions.geometry), extensions.st_x(a.dropoff::extensions.geometry),
         r.departure_at
  from public.rides r
  join public.ride_alerts a on a.user_id = auth.uid()
  where r.id = alert_search_for_ride.ride
    and extensions.st_dwithin(
          extensions.st_makeline(r.pickup::extensions.geometry, r.dropoff::extensions.geometry)::extensions.geography,
          a.pickup, (select s.match_radius_m from public.settings s))
  order by a.created_at desc
  limit 1;
$$;

-- 2. Unread chat ------------------------------------------------------------------

create table public.chat_reads (
  user_id  uuid not null references public.profiles (id) on delete cascade,
  ride_id  uuid not null references public.rides (id) on delete cascade,
  read_at  timestamptz not null default now(),
  primary key (user_id, ride_id)
);
alter table public.chat_reads enable row level security;
revoke all on public.chat_reads from anon, authenticated;
grant select on public.chat_reads to authenticated;
create policy chat_reads_own_read on public.chat_reads for select to authenticated
  using (user_id = auth.uid());

-- Opening a ride's chat marks it read (members of the ride only).
create function public.mark_chat_read(ride uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_ride_member(mark_chat_read.ride) then
    raise exception 'Not on this ride' using errcode = 'insufficient_privilege';
  end if;
  insert into public.chat_reads (user_id, ride_id, read_at)
  values (auth.uid(), mark_chat_read.ride, clock_timestamp())
  on conflict (user_id, ride_id) do update set read_at = excluded.read_at;
end;
$$;

-- For each ride the person is on (driver or rider), messages from others not read yet.
create function public.my_unread_chats()
returns table (ride_id uuid, unread integer)
language sql
stable
security definer
set search_path = ''
as $$
  select m.ride_id, count(*)::integer
  from public.ride_messages m
  left join public.chat_reads cr on cr.ride_id = m.ride_id and cr.user_id = auth.uid()
  where m.sender_id <> auth.uid()
    and m.created_at > coalesce(cr.read_at, '-infinity')
    and public.is_ride_member(m.ride_id)
  group by m.ride_id;
$$;

-- 3. my_bookings() with the ride's points -------------------------------------------

drop function public.my_bookings();
create function public.my_bookings()
returns table (booking_id uuid, status public.booking_status, pin text, share_rwf integer,
               quoted_share_rwf integer, ride_id uuid, ride_status public.ride_status,
               departure_at timestamptz, pickup_label text, dropoff_label text, women_only boolean,
               driver_first_name text, driver_photo_path text, car_make_model text, car_colour text,
               car_plate text, boarded boolean, final_share_rwf integer, paid_method text,
               collect_fuel_shares boolean, driver_id uuid, driver_rating numeric,
               driver_rating_count integer, my_stars smallint, seats integer, rider_paid_method text,
               pickup_lat double precision, pickup_lng double precision,
               dropoff_lat double precision, dropoff_lng double precision)
language sql
stable
security definer
set search_path = ''
as $$
  select b.id, b.status, b.pin, coalesce(b.final_share_rwf, public.rider_share(b.id)), b.quoted_share_rwf * b.seats,
         r.id, r.status, r.departure_at, r.pickup_label, r.dropoff_label, r.women_only,
         p.first_name, p.photo_path, v.make_model, v.colour, v.plate,
         b.boarded_at is not null, b.final_share_rwf, b.paid_method,
         (select s.collect_fuel_shares from public.settings s),
         r.driver_id, rt.average, rt.count,
         (select g.stars from public.ratings g
          where g.ride_id = r.id and g.rater_id = auth.uid() and g.ratee_id = r.driver_id),
         b.seats::integer, b.rider_paid_method,
         extensions.st_y(r.pickup::extensions.geometry), extensions.st_x(r.pickup::extensions.geometry),
         extensions.st_y(r.dropoff::extensions.geometry), extensions.st_x(r.dropoff::extensions.geometry)
  from public.bookings b
  join public.rides r on r.id = b.ride_id
  join public.profiles p on p.id = r.driver_id
  join public.vehicles v on v.id = r.vehicle_id
  cross join lateral public.rating_of(r.driver_id) rt
  where b.rider_id = auth.uid()
  order by r.departure_at desc, b.created_at desc;
$$;

-- Grants --------------------------------------------------------------------------

revoke execute on function public.create_ride_alert(text, double precision, double precision, text, double precision, double precision, timestamptz) from public, anon;
revoke execute on function public.my_ride_alerts() from public, anon;
revoke execute on function public.ride_suits_alert(public.rides, public.ride_alerts) from public, anon, authenticated;
revoke execute on function public.notify_ride_alerts() from public, anon, authenticated;
revoke execute on function public.alert_search_for_ride(uuid) from public, anon;
revoke execute on function public.mark_chat_read(uuid) from public, anon;
revoke execute on function public.my_unread_chats() from public, anon;
revoke execute on function public.my_bookings() from public, anon;
grant execute on function public.create_ride_alert(text, double precision, double precision, text, double precision, double precision, timestamptz) to authenticated;
grant execute on function public.my_ride_alerts() to authenticated;
grant execute on function public.alert_search_for_ride(uuid) to authenticated;
grant execute on function public.mark_chat_read(uuid) to authenticated;
grant execute on function public.my_unread_chats() to authenticated;
grant execute on function public.my_bookings() to authenticated;
