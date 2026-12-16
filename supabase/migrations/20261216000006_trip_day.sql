-- The trip day (Phase 3): start, board riders with their PIN, end, and confirm payments.
--
--   1. Settings: how early a driver may start (trip_start_early_minutes) and whether riders
--      pay their fuel share (collect_fuel_shares). The beta is free, so it starts off.
--   2. New columns: when a ride started and ended; for each booking when the rider boarded,
--      their final share, and how and when the driver confirmed the payment.
--   3. Guard: a ride becomes "in progress" or "completed" only through start_ride() and
--      end_ride(), and a started ride can't be edited, cancelled or left.
--   4. start_ride(), board_rider(), end_ride(), confirm_payment(): drivers only.
--   5. What riders and drivers see: my_bookings() and ride_riders() gain the trip details;
--      drive_trip() gives the driver one ride's trip screen.
--   6. Notifications: "your trip has started" and "you have arrived" for riders.
--
-- Money rule: riders who boarded owe
--   least(the share quoted when they joined, fuel cost shared among those who boarded),
-- rounded down by fuel_share(). Riders who never boarded are no-shows and owe nothing.
-- Riders together still never pay more than the fuel cost.

-- 1. Settings -----------------------------------------------------------------------------------
alter table public.settings
  add column trip_start_early_minutes integer not null default 15 check (trip_start_early_minutes between 0 and 120),
  add column collect_fuel_shares boolean not null default false;  -- false during the free beta

-- 2. Columns ------------------------------------------------------------------------------------
alter table public.rides
  add column started_at timestamptz,
  add column ended_at   timestamptz;

alter table public.bookings
  add column boarded_at      timestamptz,
  add column pin_attempts    integer not null default 0,   -- wrong PINs typed by the driver
  add column final_share_rwf integer check (final_share_rwf >= 0),  -- set when the trip ends
  add column paid_method     text check (paid_method in ('momo', 'cash')),
  add column paid_at         timestamptz,
  add constraint bookings_paid_needs_method check ((paid_at is null) = (paid_method is null));

-- 3. Guard ----------------------------------------------------------------------------------------
-- The trip functions below set kab.trip_step for their own transaction; nothing else may
-- start or end a ride, or change one that has started.
create function public.guard_trip_status()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if coalesce(current_setting('kab.trip_step', true), '') = 'on' then
    return new;
  end if;
  if old.status in ('in_progress', 'completed') then
    raise exception 'This trip has already started' using errcode = 'check_violation';
  end if;
  if new.status in ('in_progress', 'completed') and new.status is distinct from old.status then
    raise exception 'Use Start trip and End trip' using errcode = 'insufficient_privilege';
  end if;
  return new;
end;
$$;
revoke execute on function public.guard_trip_status() from public, anon, authenticated;

create trigger rides_guard_trip_status
  before update on public.rides
  for each row execute function public.guard_trip_status();

-- 4. Trip steps ---------------------------------------------------------------------------------------
-- Locks and returns the caller's own ride, or raises.
create function public.my_ride_for_update(ride uuid)
returns public.rides
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.rides;
begin
  if auth.uid() is null or not public.is_active_user() then
    raise exception 'You must be signed in and not suspended' using errcode = 'insufficient_privilege';
  end if;
  select * into r from public.rides where id = ride and driver_id = auth.uid() for update;
  if r.id is null then
    raise exception 'Ride not found' using errcode = 'no_data_found';
  end if;
  return r;
end;
$$;
revoke execute on function public.my_ride_for_update(uuid) from public, anon, authenticated;

-- The driver starts the trip, from trip_start_early_minutes before departure.
create function public.start_ride(ride uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.rides := public.my_ride_for_update(ride);
  early integer := (select trip_start_early_minutes from public.settings);
begin
  if r.status <> 'scheduled' then
    raise exception 'This ride cannot be started' using errcode = 'check_violation';
  end if;
  if now() < r.departure_at - make_interval(mins => early) then
    raise exception 'You can start the trip % minutes before departure', early using errcode = 'check_violation';
  end if;
  perform set_config('kab.trip_step', 'on', true);
  update public.rides set status = 'in_progress', started_at = now() where id = r.id;
  perform set_config('kab.trip_step', 'off', true);

  insert into public.notifications (user_id, kind, ride_id)
  select b.rider_id, 'trip_started', r.id
    from public.bookings b where b.ride_id = r.id and b.status = 'booked';
end;
$$;

-- The driver types the rider's PIN. Returns 'boarded', 'wrong_pin' or 'locked' (10 wrong tries),
-- instead of raising, so the count of wrong tries is kept.
create function public.board_rider(booking uuid, pin text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.bookings;
  r public.rides;
begin
  select * into b from public.bookings where id = booking and status = 'booked' for update;
  if b.id is null then
    raise exception 'Booking not found' using errcode = 'no_data_found';
  end if;
  r := public.my_ride_for_update(b.ride_id);
  if r.status <> 'in_progress' then
    raise exception 'Start the trip first' using errcode = 'check_violation';
  end if;
  if b.boarded_at is not null then
    return 'boarded';
  end if;
  if b.pin_attempts >= 10 then
    return 'locked';
  end if;
  -- "is distinct from": a missing PIN counts as wrong (a plain <> would let it through).
  if board_rider.pin is null or b.pin is distinct from board_rider.pin then
    update public.bookings set pin_attempts = pin_attempts + 1 where id = b.id;
    return case when b.pin_attempts + 1 >= 10 then 'locked' else 'wrong_pin' end;
  end if;
  update public.bookings set boarded_at = now() where id = b.id;
  return 'boarded';
end;
$$;

-- The driver ends the trip. Riders on board get their final share; the others owe nothing.
create function public.end_ride(ride uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.rides := public.my_ride_for_update(ride);
  collect boolean := (select collect_fuel_shares from public.settings);
  on_board integer;
begin
  if r.status <> 'in_progress' then
    raise exception 'Start the trip first' using errcode = 'check_violation';
  end if;
  select count(*) into on_board from public.bookings
   where ride_id = r.id and status = 'booked' and boarded_at is not null;

  update public.bookings
     set final_share_rwf = case when collect
                                then least(quoted_share_rwf, public.fuel_share(r.fuel_cost_rwf, on_board))
                                else 0 end
   where ride_id = r.id and status = 'booked' and boarded_at is not null;

  perform set_config('kab.trip_step', 'on', true);
  update public.rides set status = 'completed', ended_at = now() where id = r.id;
  perform set_config('kab.trip_step', 'off', true);

  insert into public.notifications (user_id, kind, ride_id, amount_rwf)
  select b.rider_id, 'trip_ended', r.id, b.final_share_rwf
    from public.bookings b
   where b.ride_id = r.id and b.status = 'booked' and b.boarded_at is not null;
end;
$$;

-- The driver confirms a rider paid their share, by MoMo or cash.
create function public.confirm_payment(booking uuid, method text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.bookings;
  r public.rides;
begin
  select * into b from public.bookings where id = booking for update;
  if b.id is null then
    raise exception 'Booking not found' using errcode = 'no_data_found';
  end if;
  r := public.my_ride_for_update(b.ride_id);
  if r.status <> 'completed' or b.boarded_at is null or coalesce(b.final_share_rwf, 0) = 0 then
    raise exception 'Nothing to pay for this booking' using errcode = 'check_violation';
  end if;
  if method not in ('momo', 'cash') then
    raise exception 'Payment must be momo or cash' using errcode = 'check_violation';
  end if;
  update public.bookings set paid_method = method, paid_at = now() where id = b.id;
end;
$$;

-- 5. What riders and drivers see --------------------------------------------------------------------
-- Same as before, plus the trip: boarded, final share, payment, and whether shares are collected.
drop function public.my_bookings();
create function public.my_bookings()
returns table (
  booking_id uuid, status public.booking_status, pin text, share_rwf integer, quoted_share_rwf integer,
  ride_id uuid, ride_status public.ride_status, departure_at timestamptz,
  pickup_label text, dropoff_label text, women_only boolean,
  driver_first_name text, driver_photo_path text, car_make_model text, car_colour text, car_plate text,
  boarded boolean, final_share_rwf integer, paid_method text, collect_fuel_shares boolean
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
         (select s.collect_fuel_shares from public.settings s)
  from public.bookings b
  join public.rides r on r.id = b.ride_id
  join public.profiles p on p.id = r.driver_id
  join public.vehicles v on v.id = r.vehicle_id
  where b.rider_id = auth.uid()
  order by r.departure_at desc, b.created_at desc;
$$;

drop function public.ride_riders(uuid);
create function public.ride_riders(ride uuid)
returns table (booking_id uuid, first_name text, photo_path text, share_rwf integer, joined_at timestamptz,
               boarded boolean, final_share_rwf integer, paid_method text, pin_locked boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select b.id, p.first_name, p.photo_path, coalesce(b.final_share_rwf, public.rider_share(b.id)), b.created_at,
         b.boarded_at is not null, b.final_share_rwf, b.paid_method, b.pin_attempts >= 10
  from public.bookings b
  join public.rides r on r.id = b.ride_id
  join public.profiles p on p.id = b.rider_id
  where b.ride_id = ride and b.status = 'booked'
    and (r.driver_id = auth.uid() or public.is_admin())
  order by b.created_at;
$$;

-- One of the driver's rides, for the trip screen.
create function public.drive_trip(ride uuid)
returns table (ride_id uuid, status public.ride_status, departure_at timestamptz,
               pickup_label text, dropoff_label text, fuel_cost_rwf integer,
               can_start_at timestamptz, collect_fuel_shares boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select r.id, r.status, r.departure_at, r.pickup_label, r.dropoff_label, r.fuel_cost_rwf,
         r.departure_at - make_interval(mins => s.trip_start_early_minutes), s.collect_fuel_shares
  from public.rides r, public.settings s
  where r.id = ride and r.driver_id = auth.uid();
$$;

revoke execute on function public.start_ride(uuid) from public, anon;
revoke execute on function public.board_rider(uuid, text) from public, anon;
revoke execute on function public.end_ride(uuid) from public, anon;
revoke execute on function public.confirm_payment(uuid, text) from public, anon;
revoke execute on function public.my_bookings() from public, anon;
revoke execute on function public.ride_riders(uuid) from public, anon;
revoke execute on function public.drive_trip(uuid) from public, anon;
grant execute on function public.start_ride(uuid) to authenticated;
grant execute on function public.board_rider(uuid, text) to authenticated;
grant execute on function public.end_ride(uuid) to authenticated;
grant execute on function public.confirm_payment(uuid, text) to authenticated;
grant execute on function public.my_bookings() to authenticated;
grant execute on function public.ride_riders(uuid) to authenticated;
grant execute on function public.drive_trip(uuid) to authenticated;

-- 6. Notifications --------------------------------------------------------------------------------------
-- New kinds. (Used only inside plpgsql functions above, which read them when they run.)
alter type public.notification_kind add value 'trip_started';
alter type public.notification_kind add value 'trip_ended';
