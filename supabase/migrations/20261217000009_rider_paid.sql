-- "I've paid": a rider tells the driver they paid.
--
-- Riders pay drivers directly (MoMo, bank, cash). After paying, the rider taps
-- "I've paid" and the driver gets a notification. This records only what the rider
-- says: the payment counts as received only when the driver confirms it
-- (confirm_payment(), unchanged), so commission and wallets don't change.

alter table public.bookings
  add column rider_paid_method text check (rider_paid_method in ('momo', 'bank', 'cash')),
  add column rider_paid_at timestamptz,
  add constraint bookings_rider_paid_needs_method check ((rider_paid_at is null) = (rider_paid_method is null));

alter type public.notification_kind add value 'rider_paid';

create function public.rider_paid(booking uuid, method text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.bookings;
  r public.rides;
  first_time boolean;
begin
  if method not in ('momo', 'bank', 'cash') then
    raise exception 'Unknown payment method' using errcode = 'check_violation';
  end if;
  select * into b from public.bookings where id = rider_paid.booking for update;
  if b.id is null or b.rider_id is distinct from auth.uid() then
    raise exception 'Booking not found' using errcode = 'P0002';
  end if;
  select * into r from public.rides where id = b.ride_id;
  if r.status <> 'completed' or b.boarded_at is null or coalesce(b.final_share_rwf, 0) = 0 then
    raise exception 'Nothing to pay on this trip' using errcode = 'check_violation';
  end if;
  if b.paid_at is not null then
    return; -- the driver already confirmed it
  end if;

  first_time := b.rider_paid_at is null;
  update public.bookings set rider_paid_method = method, rider_paid_at = now() where id = b.id;

  -- Tell the driver once (saying it again only changes the method).
  if first_time then
    insert into public.notifications (user_id, kind, ride_id, actor_name, amount_rwf)
    select r.driver_id, 'rider_paid', r.id, p.first_name, b.final_share_rwf
    from public.profiles p where p.id = b.rider_id;
  end if;
end;
$$;
revoke execute on function public.rider_paid(uuid, text) from public, anon;
grant execute on function public.rider_paid(uuid, text) to authenticated;

-- my_bookings() and ride_riders() as before, plus what the rider said they paid.
drop function public.my_bookings();
create function public.my_bookings()
returns table (booking_id uuid, status public.booking_status, pin text, share_rwf integer,
               quoted_share_rwf integer, ride_id uuid, ride_status public.ride_status,
               departure_at timestamptz, pickup_label text, dropoff_label text, women_only boolean,
               driver_first_name text, driver_photo_path text, car_make_model text, car_colour text,
               car_plate text, boarded boolean, final_share_rwf integer, paid_method text,
               collect_fuel_shares boolean, driver_id uuid, driver_rating numeric,
               driver_rating_count integer, my_stars smallint, seats integer, rider_paid_method text)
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
         b.seats::integer, b.rider_paid_method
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
               seats integer, rider_paid_method text)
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
         b.seats::integer, b.rider_paid_method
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
