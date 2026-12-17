-- Email sign-in (next to the phone).
--
-- People may now sign in with an email code instead of an SMS code, and add the other
-- one later in their profile (same account). Nothing in the database needed a phone,
-- except two places changed here:
--
-- 1. Drivers must have a phone number on their account before applying. Admins reach
--    drivers by phone (documents, commission), and MoMo works with phone numbers.
--    Checked here, so the app can't skip it.
-- 2. The admins' SOS list shows the email when the person has no phone.

-- Whether the signed-in user has a phone number on their account. GoTrue only sets
-- auth.users.phone once the SMS code was right (a number being added waits in
-- phone_change), so a number here is a confirmed one.
create function public.my_phone_confirmed()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select u.phone is not null and u.phone <> ''
     from auth.users u where u.id = auth.uid()),
    false);
$$;
revoke execute on function public.my_phone_confirmed() from public, anon;
grant execute on function public.my_phone_confirmed() to authenticated;

create function public.require_driver_phone()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Only when a user applies for themselves (admins and the server are not blocked).
  if auth.uid() is not null and new.user_id = auth.uid() and not public.my_phone_confirmed() then
    raise exception 'Add a phone number to your account before applying to drive'
      using errcode = 'KB002';
  end if;
  return new;
end;
$$;

create trigger drivers_require_phone
  before insert on public.drivers
  for each row execute function public.require_driver_phone();

-- Same as before, with the email for people who signed up by email only.
create or replace function public.open_sos_alerts()
returns table (alert_id uuid, created_at timestamptz, first_name text, phone text,
               ride_id uuid, ride_label text, lat double precision, lng double precision)
language sql
stable
security definer
set search_path = ''
as $$
  select a.id, a.created_at, p.first_name,
         coalesce(nullif(u.phone, ''), u.email),
         a.ride_id, r.pickup_label || ' → ' || r.dropoff_label, a.lat, a.lng
  from public.sos_alerts a
  join public.profiles p on p.id = a.user_id
  join auth.users u on u.id = a.user_id
  left join public.rides r on r.id = a.ride_id
  where a.resolved_at is null and public.is_admin()
  order by a.created_at desc;
$$;
