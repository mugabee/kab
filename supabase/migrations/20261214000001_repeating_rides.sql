-- Repeating rides (Prompt 9):
--   1. generate_rides_for_series(): makes the rides of ONE series for the next days.
--   2. generate_series_rides(): does that for every series, one at a time, so a series that
--      fails its checks (car removed, fare no longer allowed) is skipped and the others still run.
--   3. When a driver saves a new series, its rides are made at once (trigger).
--   4. Every night at 03:00 Kigali time (01:00 UTC), pg_cron runs generate_series_rides().

-- 1. One series ---------------------------------------------------------------------------
-- Rides are made only on the series' weekdays, at its Kigali time, and only if they leave at
-- least settings.min_notice_minutes from now (same rule as a ride posted on its own).
-- Nothing is made for a paused series, or a driver who is not approved or is suspended.
-- Safe to run many times: a ride that already exists is skipped.
create function public.generate_rides_for_series(series uuid, days_ahead integer default 7)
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
                            trip_fare_rwf, women_only)
  select rs.driver_id, rs.vehicle_id, rs.id, rs.pickup, rs.pickup_label,
         rs.dropoff, rs.dropoff_label, leaves.at,
         rs.seats_offered, rs.trip_fare_rwf, rs.women_only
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

-- 2. Every series (replaces the version in 20261210000001_phase1_core.sql) ------------------
create or replace function public.generate_series_rides(days_ahead integer default 7)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  total integer := 0;
  s record;
begin
  for s in select id from public.ride_series where is_active loop
    begin
      total := total + public.generate_rides_for_series(s.id, days_ahead);
    exception when others then
      -- Skip this series only; the log says which one and why.
      raise warning 'Series % skipped: %', s.id, sqlerrm;
    end;
  end loop;
  return total;
end;
$$;

revoke execute on function public.generate_rides_for_series(uuid, integer) from public, anon, authenticated;
revoke execute on function public.generate_series_rides(integer) from public, anon, authenticated;

-- 3. A new series gets its rides straight away --------------------------------------------
-- The series itself has already passed the car and fare checks, so its rides will too.
create function public.ride_series_after_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.generate_rides_for_series(new.id);
  return null;
end;
$$;

revoke execute on function public.ride_series_after_insert() from public, anon, authenticated;

create trigger ride_series_make_rides
  after insert on public.ride_series
  for each row execute function public.ride_series_after_insert();

-- 4. Every night ---------------------------------------------------------------------------
create extension if not exists pg_cron with schema pg_catalog;

select cron.schedule(
  'generate-series-rides',
  '0 1 * * *',  -- 01:00 UTC = 03:00 in Kigali
  'select public.generate_series_rides()'
);
