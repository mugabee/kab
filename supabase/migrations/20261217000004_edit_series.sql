-- Editing a repeating ride: its days, time and seats (idea from MOTIS "edit recurring drive").
--
-- update_series(series, new_time, new_days, new_seats), for the driver of an active series:
--   1. saves the new schedule on the series (the table's checks still apply: days 1–7, seats
--      within the car's seats);
--   2. upcoming rides nobody has joined that no longer fit the new days or time are removed
--      (deleted if nobody ever booked them, otherwise marked cancelled), so the new schedule
--      replaces them without two rides on the same day;
--   3. upcoming rides that riders have joined keep their day and time (riders were promised
--      it); the driver can still cancel them one by one in "Your rides";
--   4. upcoming rides get the new seat count, never fewer than the seats already taken;
--   5. the missing rides of the new schedule are created at once.
-- Returns how many joined rides kept their old day or time, so the app can say so.
--
-- A driver who owes KAB the collect amount can't create the new rides (error KB001), like
-- posting; the whole edit is then undone.

create function public.update_series(series uuid, new_time time, new_days smallint[], new_seats integer)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  kept integer;
  unused uuid[];       -- nobody ever booked them: deleted
  left_by_all uuid[];  -- booked once, everyone left: cancelled, kept for their history
begin
  perform 1 from public.ride_series s
    where s.id = series and s.driver_id = auth.uid() and s.is_active
    for update;
  if not found then
    raise exception 'Repeating ride not found' using errcode = 'P0002';
  end if;

  update public.ride_series
     set departure_time = new_time,
         repeat_days    = (select array_agg(distinct d order by d) from unnest(new_days) d),
         seats_offered  = new_seats
   where id = series;

  -- Upcoming rides of this series that no longer fit the new days or time.
  select coalesce(array_agg(r.id) filter (where r.seats_booked = 0 and not r.ever_booked), '{}'),
         coalesce(array_agg(r.id) filter (where r.seats_booked = 0 and r.ever_booked), '{}'),
         count(*) filter (where r.seats_booked > 0)
    into unused, left_by_all, kept
  from (
    select x.id, x.seats_booked,
           exists (select 1 from public.bookings b where b.ride_id = x.id) as ever_booked
    from public.rides x
    where x.series_id = series
      and x.status = 'scheduled'
      and x.departure_at > now()
      and ((x.departure_at at time zone 'Africa/Kigali')::time <> new_time
           or extract(isodow from (x.departure_at at time zone 'Africa/Kigali'))::smallint <> all (new_days))
  ) r;

  delete from public.rides where id = any (unused);
  update public.rides set status = 'cancelled' where id = any (left_by_all);

  -- The new seat count on upcoming rides, never below the seats already taken.
  update public.rides r
     set seats_offered = greatest(new_seats, r.seats_booked)
   where r.series_id = series
     and r.status = 'scheduled'
     and r.departure_at > now()
     and r.seats_offered <> greatest(new_seats, r.seats_booked);

  perform public.generate_rides_for_series(series);
  return kept;
end;
$$;

revoke execute on function public.update_series(uuid, time, smallint[], integer) from public, anon;
grant execute on function public.update_series(uuid, time, smallint[], integer) to authenticated;
