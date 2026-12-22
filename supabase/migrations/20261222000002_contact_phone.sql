-- Everyone has a phone number on their profile, even without SMS.
--
-- While SMS codes can't reach real phones (setting driver_phone_check = 'admin_call'),
-- people sign in by email and type their phone number once, after their first name.
-- The number is not checked by SMS: it lets the KAB team reach people (reports, SOS,
-- payments). Drivers' numbers are still checked by an admin's call before approval.
--
-- Privacy: profiles are read only by their owner and admins (profiles_read_own), and
-- public_profiles / person_profile() never include this column. Riders and drivers never
-- see each other's numbers.

-- 1. The number, in the international form +2507xxxxxxxx (MTN and Airtel mobiles).
alter table public.profiles
  add column contact_phone text check (contact_phone ~ '^\+2507[0-9]{8}$');

-- People change their own number (RLS: own row only).
grant update (contact_phone) on public.profiles to authenticated;

-- Existing accounts: take the SMS-confirmed phone, or the number typed in a driver
-- application, so nobody who already gave a number is asked again.
update public.profiles p
set contact_phone = '+' || u.phone
from auth.users u
where u.id = p.id and p.contact_phone is null and p.deleted_at is null
  and u.phone ~ '^2507[0-9]{8}$';

update public.profiles p
set contact_phone = d.contact_phone
from public.drivers d
where d.user_id = p.id and p.contact_phone is null and p.deleted_at is null
  and d.contact_phone is not null;

-- 2. Whether SMS codes are on. The sign-in screen asks before anyone is signed in
-- (settings are readable only when signed in), so it hides phone sign-in while SMS
-- can't reach real phones. Returns a yes/no only.
create function public.sms_codes_on()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select s.driver_phone_check = 'sms' from public.settings s), false);
$$;

revoke execute on function public.sms_codes_on() from public;
grant execute on function public.sms_codes_on() to anon, authenticated;

-- 3. Deleting an account erases the number with the rest of the personal data.
create function public.profile_forget_contact_phone()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.deleted_at is not null then
    new.contact_phone := null;
  end if;
  return new;
end;
$$;

create trigger profiles_forget_contact_phone
  before update of deleted_at on public.profiles
  for each row execute function public.profile_forget_contact_phone();

-- 4. Admins' SOS list: the confirmed phone, else the typed number, else the email.
create or replace function public.open_sos_alerts()
returns table (alert_id uuid, created_at timestamptz, first_name text, phone text,
               ride_id uuid, ride_label text, lat double precision, lng double precision)
language sql
stable
security definer
set search_path = ''
as $$
  select a.id, a.created_at, p.first_name,
         coalesce(nullif(u.phone, ''), p.contact_phone, u.email),
         a.ride_id, r.pickup_label || ' → ' || r.dropoff_label, a.lat, a.lng
  from public.sos_alerts a
  join public.profiles p on p.id = a.user_id
  join auth.users u on u.id = a.user_id
  left join public.rides r on r.id = a.ride_id
  where a.resolved_at is null and public.is_admin()
  order by a.created_at desc;
$$;

-- 5. Admins' open reports: the same as before, plus both people's numbers, so an
-- admin can call them. Adding columns changes the result type, so drop and recreate.
drop function public.open_reports();

create function public.open_reports()
returns table (report_id uuid, reason public.report_reason, details text, created_at timestamptz,
               reporter_id uuid, reporter_first_name text, reported_id uuid, reported_first_name text,
               reported_is_suspended boolean, ride_id uuid, ride_departure_at timestamptz,
               ride_pickup_label text, ride_dropoff_label text,
               reporter_phone text, reported_phone text)
language sql
stable
security definer
set search_path = ''
as $$
  select rp.id, rp.reason, rp.details, rp.created_at,
         a.id, a.first_name, b.id, b.first_name, b.is_suspended,
         r.id, r.departure_at, r.pickup_label, r.dropoff_label,
         a.contact_phone, b.contact_phone
  from public.reports rp
  join public.profiles a on a.id = rp.reporter_id
  join public.profiles b on b.id = rp.reported_id
  left join public.rides r on r.id = rp.ride_id
  where public.is_admin() and rp.status = 'open'
  order by rp.created_at;
$$;

revoke execute on function public.open_reports() from public, anon;
grant execute on function public.open_reports() to authenticated;
