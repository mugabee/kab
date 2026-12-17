-- Reserving more than one seat (idea from MOTIS, where a rider books several seats).
--
-- A rider may reserve 1 to 7 seats on one ride, for a child or a friend without the app.
-- Money rules stay the same, counted per seat:
--   * each seat counts as one person sharing the trip cost;
--   * the share per person = fuel_share(fuel cost, seats taken), rounded down as before;
--   * a booking owes that share × its seats, and never more per seat than it was quoted;
--   * riders together never pay more than the fuel cost (sum of shares ≤ fuel cost).
-- One booking keeps one PIN; boarding it boards all its seats.
--
--   1. bookings.seats (1–7, default 1).
--   2. book_ride(ride, seats default 1): checks there are enough seats left; quotes per seat.
--   3. join_quote(ride, seats): what joining with that many seats would cost (per seat and
--      in total), for the ride details screen. The app never calculates it.
--   4. cancel_booking() gives back all the booking's seats.
--   5. rider_share(booking) is now the booking's total (per-seat share × seats); my_bookings()
--      and ride_riders() return totals and the number of seats.
--   6. end_ride() counts boarded seats, not boarded bookings.
--   7. "share dropped" notifications use the booking's total.
-- The commission is unchanged: 10 % of what each booking owes (its final total).

-- 1. Seats per booking ---------------------------------------------------------------------------
alter table public.bookings
  add column seats smallint not null default 1 check (seats between 1 and 7);

-- 2. Joining with several seats -------------------------------------------------------------------
drop function public.book_ride(uuid);
create function public.book_ride(ride uuid, seats integer default 1,
                                 out booking_id uuid, out pin text, out quoted_share_rwf integer)
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  r public.rides;
  wanted integer := coalesce(book_ride.seats, 1);
begin
  if me is null or not public.is_active_user() then
    raise exception 'You must be signed in and not suspended' using errcode = 'insufficient_privilege';
  end if;
  if wanted < 1 or wanted > 7 then
    raise exception 'Choose 1 to 7 seats' using errcode = 'check_violation';
  end if;

  -- Lock the ride: a second rider joining at the same moment waits here, then sees the seats taken.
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
  if r.seats_booked + wanted > r.seats_offered then
    raise exception 'Only % seats left on this ride', r.seats_offered - r.seats_booked
      using errcode = 'check_violation', detail = (r.seats_offered - r.seats_booked)::text;
  end if;

  update public.rides set seats_booked = seats_booked + wanted where id = ride;
  -- Per seat: everyone sharing, with these seats counted.
  quoted_share_rwf := public.fuel_share(r.fuel_cost_rwf, r.seats_booked + wanted);
  pin := lpad(floor(random() * 10000)::integer::text, 4, '0');
  insert into public.bookings (ride_id, rider_id, pin, quoted_share_rwf, seats)
  values (ride, me, book_ride.pin, book_ride.quoted_share_rwf, wanted)
  returning id into booking_id;
end;
$$;
revoke execute on function public.book_ride(uuid, integer) from public, anon;
grant execute on function public.book_ride(uuid, integer) to authenticated;

-- 3. What joining would cost ------------------------------------------------------------------------
create function public.join_quote(ride uuid, seats integer)
returns table (per_seat_rwf integer, total_rwf integer, seats_left integer)
language sql
stable
security definer
set search_path = ''
as $$
  select public.fuel_share(r.fuel_cost_rwf, r.seats_booked + join_quote.seats),
         public.fuel_share(r.fuel_cost_rwf, r.seats_booked + join_quote.seats) * join_quote.seats,
         r.seats_offered - r.seats_booked
  from public.rides r
  where r.id = ride
    and r.status = 'scheduled'
    and join_quote.seats between 1 and 7
    and auth.uid() is not null;
$$;
revoke execute on function public.join_quote(uuid, integer) from public, anon;
grant execute on function public.join_quote(uuid, integer) to authenticated;

-- 4. Leaving gives back all the seats ---------------------------------------------------------------
create or replace function public.cancel_booking(booking uuid)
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
  update public.rides set seats_booked = seats_booked - b.seats where id = b.ride_id;
end;
$$;

-- 5. Totals per booking -------------------------------------------------------------------------------
-- What a booking would pay now: never more per seat than quoted, times its seats.
create or replace function public.rider_share(booking uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select least(b.quoted_share_rwf, public.share_now(b.ride_id)) * b.seats
  from public.bookings b where b.id = booking;
$$;

drop function public.my_bookings();
create function public.my_bookings()
returns table (
  booking_id uuid, status public.booking_status, pin text, share_rwf integer, quoted_share_rwf integer,
  ride_id uuid, ride_status public.ride_status, departure_at timestamptz,
  pickup_label text, dropoff_label text, women_only boolean,
  driver_first_name text, driver_photo_path text, car_make_model text, car_colour text, car_plate text,
  boarded boolean, final_share_rwf integer, paid_method text, collect_fuel_shares boolean,
  driver_id uuid, driver_rating numeric, driver_rating_count integer, my_stars smallint,
  seats integer
)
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
         b.seats::integer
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

drop function public.ride_riders(uuid);
create function public.ride_riders(ride uuid)
returns table (booking_id uuid, first_name text, photo_path text, share_rwf integer, joined_at timestamptz,
               boarded boolean, final_share_rwf integer, paid_method text, pin_locked boolean,
               rider_id uuid, rating numeric, rating_count integer, my_stars smallint,
               seats integer)
language sql
stable
security definer
set search_path = ''
as $$
  select b.id, p.first_name, p.photo_path, coalesce(b.final_share_rwf, public.rider_share(b.id)), b.created_at,
         b.boarded_at is not null, b.final_share_rwf, b.paid_method, b.pin_attempts >= 10,
         b.rider_id, rt.average, rt.count,
         (select g.stars from public.ratings g
          where g.ride_id = r.id and g.rater_id = auth.uid() and g.ratee_id = b.rider_id),
         b.seats::integer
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

-- 6. End of the trip: count boarded seats -----------------------------------------------------------
create or replace function public.end_ride(ride uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.rides := public.my_ride_for_update(ride);
  collect boolean := (select collect_fuel_shares from public.settings);
  seats_on_board integer;
begin
  if r.status <> 'in_progress' then
    raise exception 'Start the trip first' using errcode = 'check_violation';
  end if;
  select coalesce(sum(seats), 0) into seats_on_board from public.bookings
   where ride_id = r.id and status = 'booked' and boarded_at is not null;

  -- Each boarded booking owes the per-person share for the seats on board (never more than
  -- quoted), times its seats. No-shows owe nothing.
  update public.bookings
     set final_share_rwf = case when collect
                                then least(quoted_share_rwf, public.fuel_share(r.fuel_cost_rwf, seats_on_board)) * seats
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

-- 7. "Your travel cost dropped": the booking's total ---------------------------------------------------
create or replace function public.notify_booking_made()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.rides;
  joiner text;
begin
  select * into r from public.rides where id = new.ride_id;
  select first_name into joiner from public.profiles where id = new.rider_id;

  insert into public.notifications (user_id, kind, ride_id, actor_name)
  values (r.driver_id, 'rider_joined', r.id, joiner);

  -- Each booking pays least(quoted, share now) per seat; notify only if that really went down
  -- (rounding to 50 RWF can leave it the same). Before this booking, new.seats fewer were taken.
  insert into public.notifications (user_id, kind, ride_id, amount_rwf)
  select b.rider_id, 'share_dropped', r.id,
         least(b.quoted_share_rwf, public.fuel_share(r.fuel_cost_rwf, r.seats_booked)) * b.seats
    from public.bookings b
   where b.ride_id = r.id and b.status = 'booked' and b.id <> new.id
     and least(b.quoted_share_rwf, public.fuel_share(r.fuel_cost_rwf, r.seats_booked))
       < least(b.quoted_share_rwf, public.fuel_share(r.fuel_cost_rwf, greatest(r.seats_booked - new.seats, 1)));
  return new;
end;
$$;
