-- Group chat per ride, and reporting a user (Phase 2).
--
--   1. is_ride_member(): the driver of a ride, or a rider with a seat on it.
--   2. ride_messages: the ride's group chat. Members read it (also live, through Realtime);
--      messages are sent with send_ride_message(). Senders are shown by first name only.
--   3. reports: a member reports another member of the same ride; admins review them.
--
-- Data model inspired by MOTIS ridesharing-flutter (MIT; messages, reports); policies are ours
-- and stricter: only the people in the car can read a ride's chat, and nobody writes directly.

-- 1. Who is in a ride ---------------------------------------------------------------------------
create function public.is_ride_member(ride uuid, who uuid default auth.uid())
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.rides r where r.id = ride and r.driver_id = who)
      or exists (select 1 from public.bookings b
                  where b.ride_id = ride and b.rider_id = who and b.status = 'booked');
$$;

revoke execute on function public.is_ride_member(uuid, uuid) from public, anon;
grant execute on function public.is_ride_member(uuid, uuid) to authenticated;

-- 2. Group chat ---------------------------------------------------------------------------------
create table public.ride_messages (
  id          uuid primary key default gen_random_uuid(),
  ride_id     uuid not null references public.rides (id) on delete cascade,
  sender_id   uuid not null references public.profiles (id) on delete cascade,
  body        text not null check (char_length(btrim(body)) between 1 and 500),
  -- The real clock (not the transaction's start time), so messages keep their exact order.
  created_at  timestamptz not null default clock_timestamp()
);
create index ride_messages_ride_idx on public.ride_messages (ride_id, created_at);

alter table public.ride_messages enable row level security;

-- Read: the people in the car (and admins, to review reports). Also what Realtime checks
-- before sending a new message to a phone.
create policy ride_messages_read on public.ride_messages
  for select to authenticated
  using (public.is_ride_member(ride_id) or public.is_admin());

-- No insert/update/delete policies or grants: messages go through send_ride_message().
revoke all on public.ride_messages from anon, authenticated;
grant select on public.ride_messages to authenticated;

-- Live updates for the chat screen.
alter publication supabase_realtime add table public.ride_messages;

create function public.send_ride_message(ride uuid, body text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  ride_row public.rides;
  new_id uuid;
begin
  if not public.is_active_user() then
    raise exception 'Your account is suspended' using errcode = '42501';
  end if;
  if not public.is_ride_member(ride) then
    raise exception 'Only people in this ride can write in its chat' using errcode = '42501';
  end if;
  select * into ride_row from public.rides r where r.id = ride;
  if ride_row.status = 'cancelled' then
    raise exception 'This ride was cancelled';
  end if;
  if char_length(btrim(coalesce(body, ''))) not between 1 and 500 then
    raise exception 'A message must be 1 to 500 characters' using errcode = '23514';
  end if;
  insert into public.ride_messages (ride_id, sender_id, body)
  values (ride, auth.uid(), btrim(body))
  returning id into new_id;
  return new_id;
end;
$$;

revoke execute on function public.send_ride_message(uuid, text) from public, anon;
grant execute on function public.send_ride_message(uuid, text) to authenticated;

-- The chat as members see it: first names only (no phone numbers), oldest first.
create function public.ride_chat(ride uuid)
returns table (message_id uuid, sender_id uuid, first_name text, is_driver boolean,
               mine boolean, body text, created_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select m.id, m.sender_id, p.first_name, m.sender_id = r.driver_id,
         m.sender_id = auth.uid(), m.body, m.created_at
  from public.ride_messages m
  join public.rides r on r.id = m.ride_id
  join public.profiles p on p.id = m.sender_id
  where m.ride_id = ride
    and (public.is_ride_member(ride) or public.is_admin())
  order by m.created_at, m.id
  limit 500;
$$;

revoke execute on function public.ride_chat(uuid) from public, anon;
grant execute on function public.ride_chat(uuid) to authenticated;

-- The people in a ride, for the chat header and "report": first name and photo only.
create function public.ride_members(ride uuid)
returns table (user_id uuid, first_name text, photo_path text, is_driver boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select p.id, p.first_name, p.photo_path, true
    from public.rides r join public.profiles p on p.id = r.driver_id
   where r.id = ride and public.is_ride_member(ride)
  union all
  select p.id, p.first_name, p.photo_path, false
    from public.bookings b join public.profiles p on p.id = b.rider_id
   where b.ride_id = ride and b.status = 'booked' and public.is_ride_member(ride)
  order by 4 desc, 2;
$$;

revoke execute on function public.ride_members(uuid) from public, anon;
grant execute on function public.ride_members(uuid) to authenticated;

-- 3. Reports ------------------------------------------------------------------------------------
create type public.report_reason as enum
  ('unsafe_driving', 'harassment', 'inappropriate_messages', 'no_show', 'other');
create type public.report_status as enum ('open', 'resolved');

create table public.reports (
  id           uuid primary key default gen_random_uuid(),
  reporter_id  uuid not null references public.profiles (id) on delete cascade,
  reported_id  uuid not null references public.profiles (id) on delete cascade,
  ride_id      uuid references public.rides (id) on delete set null,
  reason       public.report_reason not null,
  details      text check (char_length(details) <= 1000),
  status       public.report_status not null default 'open',
  created_at   timestamptz not null default now(),
  resolved_at  timestamptz,
  resolved_by  uuid references public.profiles (id),
  admin_note   text check (char_length(admin_note) <= 1000),
  check (reporter_id <> reported_id)
);
create index reports_open_idx on public.reports (status, created_at);

alter table public.reports enable row level security;

-- Read: your own reports, or admins. The reported person cannot see who reported them.
create policy reports_read on public.reports
  for select to authenticated
  using (reporter_id = auth.uid() or public.is_admin());

-- No insert/update/delete policies or grants: reports go through report_user() and resolve_report().
revoke all on public.reports from anon, authenticated;
grant select on public.reports to authenticated;

-- A member of a ride reports another member of the same ride.
create function public.report_user(reported uuid, ride uuid, reason public.report_reason, details text default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  new_id uuid;
begin
  if not public.is_active_user() then
    raise exception 'Your account is suspended' using errcode = '42501';
  end if;
  if reported = auth.uid() then
    raise exception 'You cannot report yourself';
  end if;
  -- Both people must be (or have been) in this ride: the driver, or a rider who booked it.
  if not (public.is_ride_member(ride)
          or exists (select 1 from public.bookings b where b.ride_id = ride and b.rider_id = auth.uid())) then
    raise exception 'You can only report people from your rides' using errcode = '42501';
  end if;
  if not (public.is_ride_member(ride, reported)
          or exists (select 1 from public.bookings b where b.ride_id = ride and b.rider_id = reported)) then
    raise exception 'You can only report people from your rides' using errcode = '42501';
  end if;
  insert into public.reports (reporter_id, reported_id, ride_id, reason, details)
  values (auth.uid(), reported, ride, reason, nullif(btrim(coalesce(details, '')), ''))
  returning id into new_id;
  return new_id;
end;
$$;

revoke execute on function public.report_user(uuid, uuid, public.report_reason, text) from public, anon;
grant execute on function public.report_user(uuid, uuid, public.report_reason, text) to authenticated;

-- Admins: open reports, oldest first, with first names and the ride.
create function public.open_reports()
returns table (report_id uuid, reason public.report_reason, details text, created_at timestamptz,
               reporter_id uuid, reporter_first_name text, reported_id uuid, reported_first_name text,
               reported_is_suspended boolean, ride_id uuid, ride_departure_at timestamptz,
               ride_pickup_label text, ride_dropoff_label text)
language sql
stable
security definer
set search_path = ''
as $$
  select rp.id, rp.reason, rp.details, rp.created_at,
         a.id, a.first_name, b.id, b.first_name, b.is_suspended,
         r.id, r.departure_at, r.pickup_label, r.dropoff_label
  from public.reports rp
  join public.profiles a on a.id = rp.reporter_id
  join public.profiles b on b.id = rp.reported_id
  left join public.rides r on r.id = rp.ride_id
  where public.is_admin() and rp.status = 'open'
  order by rp.created_at;
$$;

revoke execute on function public.open_reports() from public, anon;
grant execute on function public.open_reports() to authenticated;

-- Admins close a report, with an optional note. Suspending the user is a separate action
-- (set_user_suspended), so an admin decides it on purpose.
create function public.resolve_report(report uuid, note text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'Only admins can do this' using errcode = '42501';
  end if;
  update public.reports
     set status = 'resolved', resolved_at = now(), resolved_by = auth.uid(),
         admin_note = nullif(btrim(coalesce(note, '')), '')
   where id = report and status = 'open';
  if not found then
    raise exception 'Report not found or already resolved' using errcode = 'P0002';
  end if;
end;
$$;

revoke execute on function public.resolve_report(uuid, text) from public, anon;
grant execute on function public.resolve_report(uuid, text) to authenticated;
