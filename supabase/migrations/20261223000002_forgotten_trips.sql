-- KAB — forgotten trips and suspensions:
--   1. a ride the driver never starts is cancelled, and the riders are told;
--   2. a trip the driver never ends: a reminder, then KAB ends it;
--   3. suspending a driver cancels their rides, and a trip under way can still be ended;
--   4. admins see who is suspended and can lift it;
--   5. a rider can leave a ride whose driver hasn't started, even after the departure time.
-- No new table. The times are settings, changed only by admins (RLS on settings).

alter type public.notification_kind add value if not exists 'ride_not_started';     -- to the riders
alter type public.notification_kind add value if not exists 'my_ride_not_started';  -- to the driver
alter type public.notification_kind add value if not exists 'trip_not_ended';       -- to the driver
alter type public.notification_kind add value if not exists 'trip_auto_ended';      -- to the driver

alter table public.settings
  add column cancel_unstarted_minutes integer not null default 120 check (cancel_unstarted_minutes >= 15),
  add column remind_to_end_minutes integer not null default 180 check (remind_to_end_minutes >= 30),
  add column auto_end_minutes integer not null default 720,
  add constraint settings_auto_end_after_reminder check (auto_end_minutes > remind_to_end_minutes);
grant update (cancel_unstarted_minutes, remind_to_end_minutes, auto_end_minutes)
  on public.settings to authenticated;

-- 1. The riders' alert says why the ride was cancelled ----------------------------------------
create or replace function public.notify_ride_cancelled() returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  -- 'ride_not_started' while cancel_unstarted_rides() runs; otherwise someone cancelled it.
  why public.notification_kind := (case when coalesce(current_setting('kab.not_started', true), '') = 'on'
                                        then 'ride_not_started' else 'ride_cancelled' end)::public.notification_kind;
begin
  if old.status <> 'cancelled' and new.status = 'cancelled' then
    insert into public.notifications (user_id, kind, ride_id)
    select b.rider_id, why, new.id
      from public.bookings b
     where b.ride_id = new.id and b.status = 'booked';
    insert into public.notifications (user_id, kind, ride_id)
    select q.rider_id, why, new.id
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

-- 2. Ending a trip: the same rules for the driver's button and for KAB ----------------------------
create function public.finish_trip(r public.rides) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  collect boolean := (select collect_fuel_shares from public.settings);
  seats_on_board integer;
begin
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
revoke execute on function public.finish_trip(public.rides) from public, anon, authenticated;

create or replace function public.end_ride(ride uuid) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  r public.rides;
begin
  -- Not my_ride_for_update(): a driver suspended during a trip must still be able to end it.
  if auth.uid() is null then
    raise exception 'You must be signed in' using errcode = 'insufficient_privilege';
  end if;
  select * into r from public.rides where id = ride and driver_id = auth.uid() for update;
  if r.id is null then
    raise exception 'Ride not found' using errcode = 'no_data_found';
  end if;
  if r.status <> 'in_progress' then
    raise exception 'Start the trip first' using errcode = 'check_violation';
  end if;
  perform public.finish_trip(r);
end;
$$;

-- 3. The check that runs every 5 minutes -----------------------------------------------------------
create function public.check_forgotten_trips() returns void
language plpgsql security definer set search_path = ''
as $$
declare
  s public.settings;
  r public.rides;
begin
  select * into s from public.settings;

  -- Never started: cancelled. The driver is told only if someone was counting on the ride.
  for r in select * from public.rides x
            where x.status = 'scheduled'
              and x.departure_at < now() - make_interval(mins => s.cancel_unstarted_minutes)
            for update skip locked loop
    begin
      perform set_config('kab.not_started', 'on', true);
      update public.rides set status = 'cancelled' where id = r.id;
      if r.seats_booked > 0 then
        insert into public.notifications (user_id, kind, ride_id) values (r.driver_id, 'my_ride_not_started', r.id);
      end if;
    exception when others then
      raise warning 'check_forgotten_trips, ride %: %', r.id, sqlerrm;  -- the others still go on
    end;
    perform set_config('kab.not_started', 'off', true);
  end loop;

  -- Never ended: KAB ends it, with the same rules as the driver's button.
  for r in select * from public.rides x
            where x.status = 'in_progress'
              and x.started_at < now() - make_interval(mins => s.auto_end_minutes)
            for update skip locked loop
    begin
      perform public.finish_trip(r);
      insert into public.notifications (user_id, kind, ride_id) values (r.driver_id, 'trip_auto_ended', r.id);
    exception when others then
      raise warning 'check_forgotten_trips, ride %: %', r.id, sqlerrm;
    end;
  end loop;

  -- Still under way after a few hours: one reminder to end it.
  insert into public.notifications (user_id, kind, ride_id)
  select x.driver_id, 'trip_not_ended', x.id
    from public.rides x
   where x.status = 'in_progress'
     and x.started_at < now() - make_interval(mins => s.remind_to_end_minutes)
     and not exists (select 1 from public.notifications n
                      where n.user_id = x.driver_id and n.ride_id = x.id and n.kind = 'trip_not_ended');
end;
$$;
revoke execute on function public.check_forgotten_trips() from public, anon, authenticated;

select cron.schedule('forgotten-trips', '*/5 * * * *', 'select public.check_forgotten_trips()');

-- 4. Suspending, and lifting it -----------------------------------------------------------------------
create or replace function public.set_user_suspended(target uuid, suspended boolean) returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'Only admins can suspend users' using errcode = 'insufficient_privilege';
  end if;
  -- A deleted account stays closed.
  update public.profiles set is_suspended = suspended where id = target and deleted_at is null;
  if suspended then
    -- Their rides can't go ahead: repeating rides stop, and riders are told. A trip under
    -- way is left alone, so the people in the car can still end it.
    update public.ride_series set is_active = false where driver_id = target and is_active;
    update public.rides set status = 'cancelled' where driver_id = target and status = 'scheduled';
  end if;
end;
$$;

create function public.suspended_people()
returns table (user_id uuid, first_name text, contact_phone text)
language sql stable security definer set search_path = ''
as $$
  select p.id, p.first_name, p.contact_phone
    from public.profiles p
   where public.is_admin() and p.is_suspended and p.deleted_at is null
   order by p.first_name, p.id;
$$;
revoke execute on function public.suspended_people() from public, anon;
grant execute on function public.suspended_people() to authenticated;

-- 5. Leaving a ride whose driver hasn't started ----------------------------------------------------------
create or replace function public.cancel_booking(booking uuid) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  b public.bookings;
begin
  select * into b from public.bookings where id = booking and rider_id = auth.uid() for update;
  if b.id is null or b.status <> 'booked' then
    raise exception 'Booking not found' using errcode = 'no_data_found';
  end if;
  if (select status from public.rides where id = b.ride_id for update) <> 'scheduled' then
    raise exception 'The ride has already left' using errcode = 'check_violation';
  end if;
  update public.bookings set status = 'cancelled', cancelled_at = now() where id = booking;
  update public.rides set seats_booked = seats_booked - b.seats where id = b.ride_id;
end;
$$;
