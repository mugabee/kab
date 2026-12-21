-- Phone notifications (push through Firebase Cloud Messaging).
--
--   1. device_tokens: the phones each person gets notifications on. The app registers
--      a phone after sign-in and removes it at sign-out. Each person reads only their
--      own rows; nobody writes directly, only through register_device / unregister_device.
--   2. Every new row in notifications (the bell) is also sent to the person's phones:
--      a trigger asks the send-push Edge Function to send it (pg_net, in the background,
--      so a slow or failed push never stops the notification itself).
--      The function's address and its shared secret are kept in Supabase Vault:
--        kab_push_url     e.g. https://<project>.supabase.co/functions/v1/send-push
--        kab_push_secret  the same value as the function's PUSH_SECRET
--      When they are missing (local tests, a fresh database), nothing is sent.
--   3. Deleting an account removes its phones, so it gets no more notifications.

create extension if not exists pg_net with schema extensions;

-- 1. Phones ---------------------------------------------------------------------------------------
create table public.device_tokens (
  token       text primary key check (char_length(token) between 20 and 4096),
  user_id     uuid not null references public.profiles (id) on delete cascade,
  platform    text not null check (platform in ('android', 'ios')),
  updated_at  timestamptz not null default now()
);
create index on public.device_tokens (user_id);

alter table public.device_tokens enable row level security;
revoke all on public.device_tokens from anon, authenticated;
grant select on public.device_tokens to authenticated;
create policy device_tokens_read_own on public.device_tokens for select to authenticated
  using (user_id = auth.uid());

-- Registers this phone for the signed-in person. A phone belongs to one person at a time:
-- if someone else used it before, it moves to the new person.
create function public.register_device(p_token text, p_platform text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  if p_platform not in ('android', 'ios') then
    raise exception 'unknown platform' using errcode = '22023';
  end if;
  insert into public.device_tokens (token, user_id, platform, updated_at)
  values (p_token, auth.uid(), p_platform, now())
  on conflict (token) do update
    set user_id = excluded.user_id, platform = excluded.platform, updated_at = now();
end;
$$;

-- Removes this phone (at sign-out). Only the person it belongs to can remove it.
create function public.unregister_device(p_token text)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.device_tokens where token = p_token and user_id = auth.uid();
$$;

revoke all on function public.register_device(text, text) from public, anon;
revoke all on function public.unregister_device(text) from public, anon;
grant execute on function public.register_device(text, text) to authenticated;
grant execute on function public.unregister_device(text) to authenticated;

-- 2. Sending each new notification to the phones --------------------------------------------------
create function public.push_notification()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  push_url text;
  push_secret text;
begin
  -- Nobody to send to: skip the call.
  if not exists (select 1 from public.device_tokens where user_id = new.user_id) then
    return new;
  end if;

  select decrypted_secret into push_url
    from vault.decrypted_secrets where name = 'kab_push_url';
  select decrypted_secret into push_secret
    from vault.decrypted_secrets where name = 'kab_push_secret';
  if push_url is null or push_secret is null then
    return new; -- push isn't set up here
  end if;

  perform net.http_post(
    url := push_url,
    body := jsonb_build_object('notification_id', new.id),
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', push_secret),
    timeout_milliseconds := 10000
  );
  return new;
exception when others then
  -- A push problem must never stop the notification (or the booking that made it).
  raise warning 'push_notification: %', sqlerrm;
  return new;
end;
$$;

revoke all on function public.push_notification() from public, anon, authenticated;

create trigger notifications_push
  after insert on public.notifications
  for each row execute function public.push_notification();

-- 3. A deleted account gets no more notifications ---------------------------------------------------
create function public.forget_devices_of_deleted()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.device_tokens where user_id = new.id;
  return new;
end;
$$;

revoke all on function public.forget_devices_of_deleted() from public, anon, authenticated;

create trigger profiles_forget_devices
  after update of deleted_at on public.profiles
  for each row when (old.deleted_at is null and new.deleted_at is not null)
  execute function public.forget_devices_of_deleted();
