-- "Delete my account" (required by Apple and Google for apps with sign-up).
--
-- The person's data is erased, but the account's row is kept as an anonymous record:
-- bookings, trips and the commission ledger point to it, and deleting it would delete
-- them too (on delete cascade), which would make drivers' totals and KAB's money
-- records wrong. So delete_my_account():
--   * refuses during a trip that has started (KB003: finish it first);
--   * cancels upcoming bookings, requests, rides and repeating rides (riders of
--     cancelled rides are told, as when a driver cancels);
--   * erases the profile (name, photo, about, preferences, gender), payment accounts,
--     driver document paths, car photos, saved places, searches, alerts, notifications,
--     chat messages, rating comments and trip links;
--   * removes the phone number, email and sign-in methods, and blocks the account, so
--     nobody can sign in to it; the same phone or email can sign up again as new.
-- Kept, without the name: past trips and amounts, commission owed/paid, star ratings,
-- reports and SOS alerts (safety records), as the privacy policy says.
-- Files (photo, ID, licence, car papers) are removed by the app through Storage before
-- calling this, because SQL may not delete storage objects; this migration lets a
-- driver delete their own documents for that.

alter table public.profiles add column deleted_at timestamptz;

create policy driver_docs_delete_own on storage.objects for delete to authenticated
  using (bucket_id = 'driver-documents' and (storage.foldername(name))[1] = (auth.uid())::text);

-- A change to a driver's licence or documents normally sends the application back to
-- review. Not when the account is being deleted (delete_my_account() sets this flag
-- for its own transaction only).
create or replace function public.driver_docs_changed()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if current_setting('kab.deleting_account', true) = 'on' then
    return new;
  end if;
  if not public.is_admin() then
    if not public.is_own_document_path(new.user_id, new.id_document_path)
       or not public.is_own_document_path(new.user_id, new.licence_doc_path) then
      raise exception 'Documents must be in your own folder' using errcode = 'check_violation';
    end if;
    if (new.licence_number, new.id_document_path, new.licence_doc_path)
       is distinct from (old.licence_number, old.id_document_path, old.licence_doc_path) then
      new.status := 'pending';
      new.rejection_reason := null;
      new.reviewed_at := null;
      new.reviewed_by := null;
    end if;
  end if;
  return new;
end;
$$;

create function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  b record;
begin
  if me is null then
    raise exception 'Sign in first' using errcode = 'insufficient_privilege';
  end if;
  if exists (select 1 from public.rides r where r.driver_id = me and r.status = 'in_progress')
     or exists (select 1 from public.bookings bk join public.rides r on r.id = bk.ride_id
                where bk.rider_id = me and bk.status = 'booked' and r.status = 'in_progress') then
    raise exception 'Finish your trip before deleting your account' using errcode = 'KB003';
  end if;

  -- As a rider: leave upcoming rides, withdraw requests.
  for b in select bk.id from public.bookings bk join public.rides r on r.id = bk.ride_id
           where bk.rider_id = me and bk.status = 'booked' and r.status = 'scheduled' and r.departure_at > now() loop
    perform public.cancel_booking(b.id);
  end loop;
  update public.ride_requests set status = 'withdrawn', decided_at = now()
   where rider_id = me and status = 'pending';

  -- As a driver: stop repeating rides and cancel upcoming ones (riders are told).
  perform set_config('kab.deleting_account', 'on', true);
  update public.ride_series set is_active = false where driver_id = me and is_active;
  update public.rides set status = 'cancelled'
   where driver_id = me and status = 'scheduled';
  update public.drivers
     set status = 'rejected', rejection_reason = 'Account deleted', licence_number = 'deleted',
         id_document_path = null, licence_doc_path = null, accepts_cash = false
   where user_id = me;
  update public.vehicles set is_active = false, registration_doc_path = null, photo_path = null
   where driver_id = me;
  delete from public.payout_accounts where driver_id = me;

  -- Personal things.
  delete from public.saved_places where user_id = me;
  delete from public.recent_searches where user_id = me;
  delete from public.ride_alerts where user_id = me;
  delete from public.chat_reads where user_id = me;
  delete from public.notifications where user_id = me;
  delete from public.trip_shares where created_by = me;
  delete from public.ride_messages where sender_id = me;
  update public.ratings set comment = null where rater_id = me or ratee_id = me;

  update public.profiles
     set first_name = null, photo_path = null, about = null, preferences = '{}', gender = null,
         is_suspended = true, deleted_at = now()
   where id = me;

  -- No more signing in: no phone, no email, no sign-in methods or sessions.
  delete from auth.identities where user_id = me;
  delete from auth.sessions where user_id = me;
  update auth.users
     set phone = null, phone_confirmed_at = null, phone_change = '', phone_change_token = '',
         email = null, email_confirmed_at = null, email_change = '', email_change_token_new = '',
         email_change_token_current = '', raw_user_meta_data = '{}'::jsonb,
         banned_until = 'infinity'
   where id = me;
end;
$$;
revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
