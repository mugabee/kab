-- Drivers' phone numbers checked by an admin's call, while SMS codes can't reach real phones.
--
-- Until now a driver had to confirm a phone number on their account with an SMS code before
-- applying (KB002). The setting driver_phone_check chooses how a driver's phone is checked:
--   'sms'        : as before, a phone confirmed on the account by an SMS code;
--   'admin_call' : the driver types a number in the application (drivers.contact_phone);
--                  an admin calls it and marks it checked before approving.
-- It starts as 'admin_call' (free beta, SMS not live yet); admins switch it to 'sms' later.
--
-- Privacy: contact_phone is in public.drivers, which only the driver and admins can read
-- (policy drivers_read). Riders never see it.

-- 1. The setting ----------------------------------------------------------------------------------
alter table public.settings
  add column driver_phone_check text not null default 'admin_call'
    check (driver_phone_check in ('sms', 'admin_call'));
grant update (driver_phone_check) on public.settings to authenticated;  -- the RLS policy keeps it admin-only

-- 2. The number and who checked it ----------------------------------------------------------------
alter table public.drivers
  add column contact_phone    text check (contact_phone ~ '^\+2507[0-9]{8}$'),  -- +2507xxxxxxxx
  add column phone_checked_at timestamptz,
  add column phone_checked_by uuid references public.profiles (id);

-- The driver gives the number; only admins mark it checked (through the function below).
grant insert (contact_phone) on public.drivers to authenticated;
grant update (contact_phone) on public.drivers to authenticated;

-- 3. Applying needs a phone: confirmed by SMS, or typed in for an admin to call -------------------
create or replace function public.require_driver_phone()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  mode text := (select s.driver_phone_check from public.settings s);
begin
  -- Only when a user applies for themselves (admins and the server are not blocked).
  if auth.uid() is not null and new.user_id = auth.uid() then
    if mode = 'admin_call' then
      if new.contact_phone is null and not public.my_phone_confirmed() then
        raise exception 'Add a phone number for KAB to call before applying to drive'
          using errcode = 'KB002';
      end if;
    elsif not public.my_phone_confirmed() then
      raise exception 'Add a phone number to your account before applying to drive'
        using errcode = 'KB002';
    end if;
  end if;
  return new;
end;
$$;

-- 4. A changed number must be checked again -------------------------------------------------------
create function public.driver_phone_changed()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.contact_phone is distinct from old.contact_phone and not public.is_admin() then
    new.phone_checked_at := null;
    new.phone_checked_by := null;
    -- An approved driver who changes the number goes back to review, like changed documents.
    if old.status = 'approved' and current_setting('kab.deleting_account', true) is distinct from 'on' then
      new.status := 'pending';
      new.reviewed_at := null;
      new.reviewed_by := null;
    end if;
  end if;
  return new;
end;
$$;
create trigger drivers_phone_changed
  before update on public.drivers
  for each row execute function public.driver_phone_changed();

-- 5. An admin marks the number checked after calling it -------------------------------------------
create function public.mark_driver_phone_checked(driver uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'Only admins can check drivers'' phone numbers' using errcode = 'insufficient_privilege';
  end if;
  if driver = auth.uid() then
    raise exception 'Admins cannot check their own phone number' using errcode = 'insufficient_privilege';
  end if;
  update public.drivers
     set phone_checked_at = now(), phone_checked_by = auth.uid()
   where user_id = driver and contact_phone is not null;
  if not found then
    raise exception 'This application has no phone number to check' using errcode = 'no_data_found';
  end if;
end;
$$;
revoke execute on function public.mark_driver_phone_checked(uuid) from public, anon;
grant execute on function public.mark_driver_phone_checked(uuid) to authenticated;

-- 6. Approving needs a checked phone (by SMS on the account, or by an admin's call) --------------
create or replace function public.approve_driver(driver uuid, approve boolean, reason text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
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
  update public.drivers
     set status = case when approve then 'approved'::public.driver_status
                       else 'rejected'::public.driver_status end,
         rejection_reason = case when approve then null else reason end,
         reviewed_at = now(),
         reviewed_by = auth.uid()
   where user_id = driver;
  if not found then
    raise exception 'Driver application not found' using errcode = 'no_data_found';
  end if;
end;
$$;

-- 7. Deleting an account forgets the number -------------------------------------------------------
create function public.forget_driver_phone()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.drivers
     set contact_phone = null, phone_checked_at = null, phone_checked_by = null
   where user_id = new.id;
  return new;
end;
$$;
revoke execute on function public.forget_driver_phone() from public, anon, authenticated;
create trigger profiles_forget_driver_phone
  after update of deleted_at on public.profiles
  for each row when (old.deleted_at is null and new.deleted_at is not null)
  execute function public.forget_driver_phone();

-- 8. The application form sends the number ----------------------------------------------------------
-- Same as before (20261216000001_fuel_pricing.sql), with contact_phone. A changed number clears the
-- admin's check (trigger drivers_phone_changed); leaving it out keeps the number already given.
drop function public.submit_driver_application(text, text, text, text, text, text, integer, text, text, numeric);
create function public.submit_driver_application(
  licence_number        text,
  id_document_path      text,
  licence_doc_path      text,
  plate                 text,
  make_model            text,
  colour                text,
  passenger_seats       integer,
  registration_doc_path text,
  fuel_type             text default 'petrol',
  litres_per_100km      numeric default null,  -- null: the default from settings
  contact_phone         text default null      -- +2507xxxxxxxx, for an admin to call (driver_phone_check = 'admin_call')
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  car_id uuid;
  l100 numeric := coalesce(litres_per_100km, (select default_litres_per_100km from public.settings));
begin
  if me is null or not public.is_active_user() then
    raise exception 'You must be signed in and not suspended' using errcode = 'insufficient_privilege';
  end if;
  -- Every document is required, and must be the user's own.
  if id_document_path is null or licence_doc_path is null or registration_doc_path is null then
    raise exception 'All three document photos are required' using errcode = 'not_null_violation';
  end if;
  if not public.is_own_document_path(me, id_document_path)
     or not public.is_own_document_path(me, licence_doc_path)
     or not public.is_own_document_path(me, registration_doc_path) then
    raise exception 'Documents must be in your own folder' using errcode = 'check_violation';
  end if;

  if contact_phone is not null and contact_phone !~ '^\+2507[0-9]{8}$' then
    raise exception 'Enter a Rwandan mobile number (+2507xxxxxxxx)' using errcode = 'check_violation';
  end if;

  insert into public.drivers as d (user_id, licence_number, id_document_path, licence_doc_path, contact_phone)
  values (me, trim(licence_number), id_document_path, licence_doc_path, submit_driver_application.contact_phone)
  on conflict (user_id) do update
     set licence_number   = excluded.licence_number,
         contact_phone    = coalesce(excluded.contact_phone, d.contact_phone),
         id_document_path = excluded.id_document_path,
         licence_doc_path = excluded.licence_doc_path,
         status           = 'pending',
         rejection_reason = null,
         reviewed_at      = null,
         reviewed_by      = null,
         submitted_at     = now();

  -- One car per driver for now: update it if there is one, otherwise add it.
  select id into car_id from public.vehicles
   where driver_id = me and is_active
   order by created_at desc
   limit 1;

  if car_id is null then
    insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats, registration_doc_path,
                                 fuel_type, litres_per_100km)
    values (me, plate, trim(make_model), trim(colour), passenger_seats, registration_doc_path,
            submit_driver_application.fuel_type, l100);
  else
    update public.vehicles v
       set plate = submit_driver_application.plate,
           make_model = trim(submit_driver_application.make_model),
           colour = trim(submit_driver_application.colour),
           passenger_seats = submit_driver_application.passenger_seats,
           registration_doc_path = submit_driver_application.registration_doc_path,
           fuel_type = submit_driver_application.fuel_type,
           litres_per_100km = l100
     where v.id = car_id;
  end if;
end;
$$;
revoke execute on function public.submit_driver_application(text, text, text, text, text, text, integer, text, text, numeric, text)
  from public, anon;
grant execute on function public.submit_driver_application(text, text, text, text, text, text, integer, text, text, numeric, text)
  to authenticated;

-- 9. Admins: which waiting applicants already confirmed a phone by SMS (no call needed) -----------
-- Only the yes/no, never the number: sign-in details stay in auth.users.
create function public.drivers_with_sms_phone()
returns setof uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'Only admins can review drivers' using errcode = 'insufficient_privilege';
  end if;
  return query
    select d.user_id from public.drivers d
      join auth.users u on u.id = d.user_id
     where d.status = 'pending' and coalesce(u.phone, '') <> '';
end;
$$;
revoke execute on function public.drivers_with_sms_phone() from public, anon;
grant execute on function public.drivers_with_sms_phone() to authenticated;
