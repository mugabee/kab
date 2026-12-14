-- Joining a ride (Phase 2): bookings, boarding PINs and live fuel shares.
--
--   1. rides.seats_booked: how many riders have joined (kept by book_ride / cancel_booking).
--   2. bookings: one row per rider per ride, with a 4-digit boarding PIN and the share
--      quoted when the rider joined. Riders read only their own; nobody writes directly.
--   3. book_ride(): joins a ride, checking seats, the rider and women-only rules,
--      with the ride row locked so two riders can't take the last seat.
--   4. cancel_booking(): a rider leaves a ride before it departs.
--   5. What each rider pays: the share now, but never more than the share quoted at joining.
--   6. my_bookings() for riders; ride_riders() for the driver (no PINs, no phone numbers).
--   7. Women-only rides: only users whose profile says female may post or join them.

create type public.booking_status as enum ('booked', 'cancelled');

-- 1. Seats taken -----------------------------------------------------------------------------
alter table public.rides
  add column seats_booked integer not null default 0 check (seats_booked >= 0),
  -- A driver can't offer fewer seats than riders have already taken.
  add constraint rides_seats_booked_fit check (seats_booked <= seats_offered);

-- 2. Bookings ---------------------------------------------------------------------------------
create table public.bookings (
  id               uuid primary key default gen_random_uuid(),
  ride_id          uuid not null references public.rides (id) on delete cascade,
  rider_id         uuid not null references public.profiles (id) on delete cascade,
  status           public.booking_status not null default 'booked',
  pin              text not null check (pin ~ '^[0-9]{4}$'),  -- shown to the rider; the driver asks for it at boarding
  quoted_share_rwf integer not null check (quoted_share_rwf >= 0),
  created_at       timestamptz not null default now(),
  cancelled_at     timestamptz
);
-- One active booking per rider per ride (a rider who cancelled may join again).
create unique index bookings_one_per_rider on public.bookings (ride_id, rider_id) where status = 'booked';
create index on public.bookings (rider_id);

alter table public.bookings enable row level security;
revoke all on public.bookings from anon, authenticated;
-- Riders read their own bookings (with their PIN); admins read all. Nobody inserts, updates
-- or deletes directly: book_ride() and cancel_booking() do that. Drivers use ride_riders(),
-- which leaves out the PINs.
grant select on public.bookings to authenticated;
create policy bookings_read_own on public.bookings for select to authenticated
  using (rider_id = auth.uid() or public.is_admin());

-- A rider can still see a ride they joined after it is cancelled or has left.
create policy rides_read_booked on public.rides for select to authenticated
  using (exists (select 1 from public.bookings b where b.ride_id = rides.id and b.rider_id = auth.uid()));

-- 3. Joining ----------------------------------------------------------------------------------
-- Returns the new booking's id, PIN and the share quoted (what the rider will pay at most).
create function public.book_ride(ride uuid, out booking_id uuid, out pin text, out quoted_share_rwf integer)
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

  -- Lock the ride: a second rider joining at the same moment waits here, then sees the seat taken.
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
  if r.seats_booked >= r.seats_offered then
    raise exception 'This ride is full' using errcode = 'check_violation';
  end if;

  update public.rides set seats_booked = seats_booked + 1 where id = ride;
  quoted_share_rwf := public.fuel_share(r.fuel_cost_rwf, r.seats_booked + 1);
  pin := lpad(floor(random() * 10000)::integer::text, 4, '0');
  insert into public.bookings (ride_id, rider_id, pin, quoted_share_rwf)
  values (ride, me, book_ride.pin, book_ride.quoted_share_rwf)
  returning id into booking_id;
end;
$$;

-- 4. Leaving ----------------------------------------------------------------------------------
create function public.cancel_booking(booking uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.bookings;
begin
  select * into b from public.bookings where id = booking and rider_id = auth.uid() for update;
  if b.id is null or b.status <> 'booked' then
    raise exception 'Booking not found' using errcode = 'no_data_found';
  end if;
  if (select departure_at from public.rides where id = b.ride_id) <= now() then
    raise exception 'The ride has already left' using errcode = 'check_violation';
  end if;
  update public.bookings set status = 'cancelled', cancelled_at = now() where id = booking;
  update public.rides set seats_booked = seats_booked - 1 where id = b.ride_id;
end;
$$;

-- 5. What a rider pays -------------------------------------------------------------------------
-- The share with the riders booked now, but never more than the share quoted at joining:
-- if others cancel, nobody pays more. Riders together still never pay more than the fuel cost,
-- because each pays at most cost ÷ people sharing (rounded down).
create function public.share_now(ride uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select public.fuel_share(r.fuel_cost_rwf, greatest(r.seats_booked, 1)) from public.rides r where r.id = ride;
$$;

create function public.rider_share(booking uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select least(b.quoted_share_rwf, public.share_now(b.ride_id)) from public.bookings b where b.id = booking;
$$;

-- 6. What riders and drivers see ----------------------------------------------------------------
-- The signed-in rider's bookings, newest ride first, with what they need on the day:
-- the PIN, the driver's first name and photo, the car (and its plate, to find it).
create function public.my_bookings()
returns table (
  booking_id uuid, status public.booking_status, pin text, share_rwf integer, quoted_share_rwf integer,
  ride_id uuid, ride_status public.ride_status, departure_at timestamptz,
  pickup_label text, dropoff_label text, women_only boolean,
  driver_first_name text, driver_photo_path text, car_make_model text, car_colour text, car_plate text
)
language sql
stable
security definer
set search_path = ''
as $$
  select b.id, b.status, b.pin, public.rider_share(b.id), b.quoted_share_rwf,
         r.id, r.status, r.departure_at, r.pickup_label, r.dropoff_label, r.women_only,
         p.first_name, p.photo_path, v.make_model, v.colour, v.plate
  from public.bookings b
  join public.rides r on r.id = b.ride_id
  join public.profiles p on p.id = r.driver_id
  join public.vehicles v on v.id = r.vehicle_id
  where b.rider_id = auth.uid()
  order by r.departure_at desc, b.created_at desc;
$$;

-- The riders who joined one of the caller's rides: first name, photo and share. No PINs.
create function public.ride_riders(ride uuid)
returns table (booking_id uuid, first_name text, photo_path text, share_rwf integer, joined_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select b.id, p.first_name, p.photo_path, public.rider_share(b.id), b.created_at
  from public.bookings b
  join public.rides r on r.id = b.ride_id
  join public.profiles p on p.id = b.rider_id
  where b.ride_id = ride and b.status = 'booked'
    and (r.driver_id = auth.uid() or public.is_admin())
  order by b.created_at;
$$;

revoke execute on function public.book_ride(uuid) from public, anon;
revoke execute on function public.cancel_booking(uuid) from public, anon;
revoke execute on function public.share_now(uuid) from public, anon;
revoke execute on function public.rider_share(uuid) from public, anon;
revoke execute on function public.my_bookings() from public, anon;
revoke execute on function public.ride_riders(uuid) from public, anon;
grant execute on function public.book_ride(uuid) to authenticated;
grant execute on function public.cancel_booking(uuid) to authenticated;
grant execute on function public.share_now(uuid) to authenticated;
grant execute on function public.rider_share(uuid) to authenticated;
grant execute on function public.my_bookings() to authenticated;
grant execute on function public.ride_riders(uuid) to authenticated;

-- 7. Women-only rides ---------------------------------------------------------------------------
-- Only a driver whose profile says female may offer a women-only ride (book_ride checks riders).
-- The gender is what the user chose in their profile; checking it is for later.
create function public.check_women_only()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.women_only
     and (tg_op = 'INSERT' or not old.women_only)
     and coalesce((select p.gender from public.profiles p where p.id = new.driver_id), '') <> 'female' then
    raise exception 'Only women can offer women-only rides' using errcode = 'check_violation';
  end if;
  return new;
end;
$$;
revoke execute on function public.check_women_only() from public, anon, authenticated;

create trigger rides_check_women_only
  before insert or update of women_only on public.rides
  for each row execute function public.check_women_only();
create trigger ride_series_check_women_only
  before insert or update of women_only on public.ride_series
  for each row execute function public.check_women_only();
