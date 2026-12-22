-- KAB — more alerts (the bell and phone notifications):
--   1. a driver is told when an admin approves or rejects their application;
--   2. admins are told about a new application and a new report;
--   3. people in a ride are told about a new chat message, once until they look;
--   4. the driver and the riders are reminded before departure.
--
-- Every alert is a row in notifications, so the phone notification follows by itself
-- (trigger notifications_push). RLS is unchanged: people read only their own rows, and
-- only these functions write them.

alter type public.notification_kind add value if not exists 'driver_approved';
alter type public.notification_kind add value if not exists 'driver_rejected';
alter type public.notification_kind add value if not exists 'new_application';
alter type public.notification_kind add value if not exists 'new_report';
alter type public.notification_kind add value if not exists 'chat_message';
alter type public.notification_kind add value if not exists 'driver_reminder';
alter type public.notification_kind add value if not exists 'rider_reminder';

-- Some alerts are not about a ride (an application, or an SOS pressed outside a trip,
-- which until now failed because this column was required).
alter table public.notifications alter column ride_id drop not null;

create or replace function public.my_notifications()
returns table (notification_id uuid, kind public.notification_kind, ride_id uuid, pickup_label text,
               dropoff_label text, departure_at timestamptz, actor_name text, amount_rwf integer,
               created_at timestamptz, is_read boolean)
language sql stable security definer set search_path = ''
as $$
  select n.id, n.kind, n.ride_id, r.pickup_label, r.dropoff_label, r.departure_at,
         n.actor_name, n.amount_rwf, n.created_at, n.read_at is not null
    from public.notifications n
    left join public.rides r on r.id = n.ride_id
   where n.user_id = auth.uid()
   order by n.created_at desc, n.id
   limit 100;
$$;

-- 1. Approved or rejected -----------------------------------------------------------------
-- Same function as before, plus the alert (only when the answer changed).
create or replace function public.approve_driver(driver uuid, approve boolean, reason text default null)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  before public.driver_status;
begin
  if not public.is_admin() then
    raise exception 'Only admins can review drivers' using errcode = 'insufficient_privilege';
  end if;
  if driver = auth.uid() then
    raise exception 'Admins cannot review their own driver application' using errcode = 'insufficient_privilege';
  end if;
  if not approve and coalesce(trim(reason), '') = '' then
    raise exception 'A reason is required when rejecting a driver' using errcode = 'check_violation';
  end if;
  if approve
     and not exists (select 1 from auth.users u where u.id = driver and coalesce(u.phone, '') <> '')
     and not exists (select 1 from public.drivers d where d.user_id = driver and d.phone_checked_at is not null)
     and exists (select 1 from public.drivers d where d.user_id = driver) then
    raise exception 'Call the driver to check their phone number before approving'
      using errcode = 'KB004';
  end if;
  select d.status into before from public.drivers d where d.user_id = driver for update;
  if not found then
    raise exception 'Driver application not found' using errcode = 'no_data_found';
  end if;
  update public.drivers
     set status = case when approve then 'approved'::public.driver_status
                       else 'rejected'::public.driver_status end,
         rejection_reason = case when approve then null else reason end,
         reviewed_at = now(),
         reviewed_by = auth.uid()
   where user_id = driver;
  if before::text <> (case when approve then 'approved' else 'rejected' end) then
    insert into public.notifications (user_id, kind)
    values (driver, (case when approve then 'driver_approved' else 'driver_rejected' end)::public.notification_kind);
  end if;
end;
$$;

-- 2. Admins: a new application, a new report ----------------------------------------------
create function public.notify_new_application() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.notifications (user_id, kind, actor_name)
  select a.id, 'new_application', (select p.first_name from public.profiles p where p.id = new.user_id)
    from public.profiles a
   where a.is_admin and not a.is_suspended and a.id <> new.user_id;
  return new;
end;
$$;
revoke execute on function public.notify_new_application() from public, anon, authenticated;

create trigger drivers_notify_application
  after insert on public.drivers
  for each row when (new.status = 'pending')
  execute function public.notify_new_application();
-- Sent again after a rejection, or new documents that need another look.
create trigger drivers_notify_application_again
  after update on public.drivers
  for each row when (new.status = 'pending' and old.status <> 'pending')
  execute function public.notify_new_application();

create function public.notify_new_report() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  -- No names: this can show on a locked phone. Never to the person reported.
  insert into public.notifications (user_id, kind, ride_id)
  select a.id, 'new_report', new.ride_id
    from public.profiles a
   where a.is_admin and not a.is_suspended and a.id <> new.reported_id;
  return new;
end;
$$;
revoke execute on function public.notify_new_report() from public, anon, authenticated;

create trigger reports_notify_admins
  after insert on public.reports
  for each row execute function public.notify_new_report();

-- 3. Chat: one alert per ride until the person looks ---------------------------------------
create function public.notify_chat_message() returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  sender text := (select p.first_name from public.profiles p where p.id = new.sender_id);
  person uuid;
begin
  for person in
    select r.driver_id from public.rides r where r.id = new.ride_id and r.driver_id <> new.sender_id
    union
    select b.rider_id from public.bookings b
     where b.ride_id = new.ride_id and b.status = 'booked' and b.rider_id <> new.sender_id
  loop
    -- Still unread: one alert is enough.
    continue when exists (select 1 from public.notifications n
                           where n.user_id = person and n.ride_id = new.ride_id
                             and n.kind = 'chat_message' and n.read_at is null);
    -- The new alert takes the place of the old one, so a chat never fills the bell.
    delete from public.notifications n
     where n.user_id = person and n.ride_id = new.ride_id and n.kind = 'chat_message';
    insert into public.notifications (user_id, kind, ride_id, actor_name)
    values (person, 'chat_message', new.ride_id, sender);
  end loop;
  return new;
end;
$$;
revoke execute on function public.notify_chat_message() from public, anon, authenticated;

create trigger ride_messages_notify
  after insert on public.ride_messages
  for each row execute function public.notify_chat_message();

-- Opening the chat also marks its alert read.
create or replace function public.mark_chat_read(ride uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not public.is_ride_member(mark_chat_read.ride) then
    raise exception 'Not on this ride' using errcode = 'insufficient_privilege';
  end if;
  insert into public.chat_reads (user_id, ride_id, read_at)
  values (auth.uid(), mark_chat_read.ride, clock_timestamp())
  on conflict (user_id, ride_id) do update set read_at = excluded.read_at;
  update public.notifications n set read_at = now()
   where n.user_id = auth.uid() and n.ride_id = mark_chat_read.ride
     and n.kind = 'chat_message' and n.read_at is null;
end;
$$;

-- 4. The reminder before departure ----------------------------------------------------------
alter table public.settings
  add column reminder_minutes integer not null default 30 check (reminder_minutes between 0 and 1440);  -- 0: none
grant update (reminder_minutes) on public.settings to authenticated;  -- admins only (RLS)

-- Reminds the driver and the riders of rides with at least one rider. A ride moved to a
-- later time is reminded again; a rider who joined after the reminder just saw the time.
create function public.send_ride_reminders() returns void
language plpgsql security definer set search_path = ''
as $$
declare
  early interval := (select make_interval(mins => s.reminder_minutes) from public.settings s);
begin
  insert into public.notifications (user_id, kind, ride_id)
  select x.person, x.kind::public.notification_kind, x.ride_id
    from (select r.driver_id as person, 'driver_reminder' as kind, r.id as ride_id, r.departure_at
            from public.rides r
           where r.status = 'scheduled' and r.seats_booked > 0
             and r.departure_at > now() and r.departure_at <= now() + early
          union all
          select b.rider_id, 'rider_reminder', r.id, r.departure_at
            from public.rides r
            join public.bookings b on b.ride_id = r.id and b.status = 'booked'
           where r.status = 'scheduled'
             and r.departure_at > now() and r.departure_at <= now() + early
             and b.created_at < r.departure_at - early) x
   where not exists (select 1 from public.notifications n
                      where n.user_id = x.person and n.ride_id = x.ride_id
                        and n.kind::text = x.kind
                        and n.created_at >= x.departure_at - early);
end;
$$;
revoke execute on function public.send_ride_reminders() from public, anon, authenticated;

select cron.schedule('ride-reminders', '*/5 * * * *', 'select public.send_ride_reminders()');
