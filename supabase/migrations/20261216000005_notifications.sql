-- In-app notifications (Phase 2).
--
--   1. notifications: one row per person per event. Each person reads only their own;
--      nobody writes directly. Rows are made by the triggers below, so every way of
--      joining, leaving or cancelling a ride sends them.
--   2. Events:
--      rider_joined   → the driver ("Aline joined your ride")
--      rider_left     → the driver
--      share_dropped  → the other riders, with their new share, when a new rider makes it lower
--      ride_cancelled → every rider still booked, when the driver cancels the ride
--   3. my_notifications() and mark_notifications_read() for the app.
-- The app writes the sentence in the user's language from kind, names and amounts.
-- Phone push (Firebase) comes later and will send these same rows.

create type public.notification_kind as enum ('rider_joined', 'rider_left', 'share_dropped', 'ride_cancelled');

-- 1. The table ---------------------------------------------------------------------------------
create table public.notifications (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles (id) on delete cascade,
  kind        public.notification_kind not null,
  ride_id     uuid not null references public.rides (id) on delete cascade,
  actor_name  text,                                   -- first name of who joined or left
  amount_rwf  integer check (amount_rwf >= 0),        -- the new share, for share_dropped
  created_at  timestamptz not null default clock_timestamp(),
  read_at     timestamptz
);
create index on public.notifications (user_id, created_at desc);

alter table public.notifications enable row level security;
revoke all on public.notifications from anon, authenticated;
grant select on public.notifications to authenticated;
create policy notifications_read_own on public.notifications for select to authenticated
  using (user_id = auth.uid());

-- Live badge on Home: Realtime sends each person only the rows they may read.
alter publication supabase_realtime add table public.notifications;

-- 2. Making notifications ------------------------------------------------------------------------
-- After a booking is made: tell the driver, and tell each other rider whose share went down.
-- book_ride() has already counted the new rider in rides.seats_booked.
create function public.notify_booking_made()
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

  -- Each rider pays least(quoted, share now); notify only if that really went down
  -- (rounding to 50 RWF can leave it the same).
  insert into public.notifications (user_id, kind, ride_id, amount_rwf)
  select b.rider_id, 'share_dropped', r.id,
         least(b.quoted_share_rwf, public.fuel_share(r.fuel_cost_rwf, r.seats_booked))
    from public.bookings b
   where b.ride_id = r.id and b.status = 'booked' and b.id <> new.id
     and least(b.quoted_share_rwf, public.fuel_share(r.fuel_cost_rwf, r.seats_booked))
       < least(b.quoted_share_rwf, public.fuel_share(r.fuel_cost_rwf, greatest(r.seats_booked - 1, 1)));
  return new;
end;
$$;

create trigger bookings_notify_made
  after insert on public.bookings
  for each row execute function public.notify_booking_made();

-- After a rider leaves: tell the driver. (Nobody else's share goes up: see rider_share().)
create function public.notify_booking_cancelled()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.status = 'booked' and new.status = 'cancelled' then
    insert into public.notifications (user_id, kind, ride_id, actor_name)
    select r.driver_id, 'rider_left', r.id, (select first_name from public.profiles where id = new.rider_id)
      from public.rides r
     where r.id = new.ride_id and r.status <> 'cancelled';
  end if;
  return new;
end;
$$;

create trigger bookings_notify_cancelled
  after update of status on public.bookings
  for each row execute function public.notify_booking_cancelled();

-- After a ride is cancelled (by the driver, or by stopping a repeating ride): tell its riders.
create function public.notify_ride_cancelled()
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
  end if;
  return new;
end;
$$;

create trigger rides_notify_cancelled
  after update of status on public.rides
  for each row execute function public.notify_ride_cancelled();

revoke execute on function public.notify_booking_made() from public, anon, authenticated;
revoke execute on function public.notify_booking_cancelled() from public, anon, authenticated;
revoke execute on function public.notify_ride_cancelled() from public, anon, authenticated;

-- 3. For the app ------------------------------------------------------------------------------------
-- The signed-in user's latest notifications, with the ride's places and time.
create function public.my_notifications()
returns table (notification_id uuid, kind public.notification_kind, ride_id uuid,
               pickup_label text, dropoff_label text, departure_at timestamptz,
               actor_name text, amount_rwf integer, created_at timestamptz, is_read boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select n.id, n.kind, n.ride_id, r.pickup_label, r.dropoff_label, r.departure_at,
         n.actor_name, n.amount_rwf, n.created_at, n.read_at is not null
    from public.notifications n
    join public.rides r on r.id = n.ride_id
   where n.user_id = auth.uid()
   order by n.created_at desc, n.id
   limit 100;
$$;

-- Marks all of the signed-in user's notifications as read.
create function public.mark_notifications_read()
returns void
language sql
security definer
set search_path = ''
as $$
  update public.notifications set read_at = now()
   where user_id = auth.uid() and read_at is null;
$$;

revoke execute on function public.my_notifications() from public, anon;
revoke execute on function public.mark_notifications_read() from public, anon;
grant execute on function public.my_notifications() to authenticated;
grant execute on function public.mark_notifications_read() to authenticated;
