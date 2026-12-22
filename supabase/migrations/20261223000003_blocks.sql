-- KAB — blocking people, the chat word filter, and suspended riders.
--   1. Block a person: neither sees or joins rides the other is on, no ride alerts between
--      them, and the one who blocked no longer sees the other's chat messages. The person
--      blocked is never told. Rides already shared go on; the app offers to leave them.
--   2. A chat message with an offensive word is refused. Admins manage the list.
--   3. Suspending someone also frees the seats they had booked (drivers are told).

-- 1. Blocks ---------------------------------------------------------------------------------
create table public.user_blocks (
  blocker_id uuid not null references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);
create index user_blocks_blocked on public.user_blocks (blocked_id);
alter table public.user_blocks enable row level security;
revoke all on public.user_blocks from anon, authenticated;
grant select on public.user_blocks to authenticated;
-- Only your own list: nobody can find out who blocked them. Written only by the functions below.
create policy user_blocks_read_own on public.user_blocks for select using (blocker_id = auth.uid());

-- Internal: whether either of two people blocked the other.
create function public.blocked_between(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.user_blocks x
                  where (x.blocker_id = a and x.blocked_id = b) or (x.blocker_id = b and x.blocked_id = a));
$$;
revoke execute on function public.blocked_between(uuid, uuid) from public, anon, authenticated;

-- Internal: whether someone on the ride (the driver or a rider) and this person are blocked.
create function public.ride_has_block(ride uuid, who uuid) returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.rides r where r.id = ride and public.blocked_between(r.driver_id, who))
      or exists (select 1 from public.bookings b
                  where b.ride_id = ride and b.status = 'booked' and public.blocked_between(b.rider_id, who));
$$;
revoke execute on function public.ride_has_block(uuid, uuid) from public, anon, authenticated;

-- Blocks someone, and returns the coming rides both are on, so the app can offer to leave
-- them. booking_id is null on your own rides (as the driver you can cancel the ride instead).
create function public.block_person(person uuid)
returns table (ride_id uuid, booking_id uuid, pickup_label text, dropoff_label text, departure_at timestamptz)
language plpgsql security definer set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'You must be signed in' using errcode = 'insufficient_privilege';
  end if;
  if person = me then
    raise exception 'You cannot block yourself' using errcode = 'check_violation';
  end if;
  if not exists (select 1 from public.profiles p where p.id = person and p.deleted_at is null) then
    raise exception 'Person not found' using errcode = 'no_data_found';
  end if;
  insert into public.user_blocks (blocker_id, blocked_id) values (me, person) on conflict do nothing;

  -- Requests between the two that nobody has answered yet: mine are withdrawn, theirs declined.
  update public.ride_requests q set status = 'withdrawn', decided_at = now()
    from public.rides r
   where r.id = q.ride_id and q.status = 'pending' and q.rider_id = me and r.driver_id = person;
  with declined as (
    update public.ride_requests q set status = 'declined', decided_at = now()
      from public.rides r
     where r.id = q.ride_id and q.status = 'pending' and q.rider_id = person and r.driver_id = me
    returning q.rider_id, q.ride_id)
  insert into public.notifications (user_id, kind, ride_id)
  select d.rider_id, 'request_declined', d.ride_id from declined d;

  return query
    select r.id, b.id, r.pickup_label, r.dropoff_label, r.departure_at
      from public.rides r
      left join public.bookings b on b.ride_id = r.id and b.rider_id = me and b.status = 'booked'
     where r.status = 'scheduled'
       and (r.driver_id = me or b.id is not null)
       and public.is_ride_member(r.id, person)
     order by r.departure_at;
end;
$$;

create function public.unblock_person(person uuid) returns void
language sql security definer set search_path = ''
as $$
  delete from public.user_blocks where blocker_id = auth.uid() and blocked_id = person;
$$;

create function public.my_blocked_people()
returns table (user_id uuid, first_name text)
language sql stable security definer set search_path = ''
as $$
  select p.id, p.first_name
    from public.user_blocks x join public.profiles p on p.id = x.blocked_id
   where x.blocker_id = auth.uid() and p.deleted_at is null
   order by p.first_name, p.id;
$$;
revoke execute on function public.block_person(uuid), public.unblock_person(uuid), public.my_blocked_people() from public, anon;
grant execute on function public.block_person(uuid), public.unblock_person(uuid), public.my_blocked_people() to authenticated;

-- Deleting an account removes its blocks, both ways.
create function public.forget_blocks() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  delete from public.user_blocks where blocker_id = new.id or blocked_id = new.id;
  return new;
end;
$$;
revoke execute on function public.forget_blocks() from public, anon, authenticated;
create trigger profiles_forget_blocks after update of deleted_at on public.profiles
  for each row when (old.deleted_at is null and new.deleted_at is not null)
  execute function public.forget_blocks();

-- Joining: the same words as for a ride that is gone, so nobody learns they were blocked.
CREATE OR REPLACE FUNCTION public.check_can_join(ride uuid, wanted integer)
 RETURNS rides
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := auth.uid();
  r public.rides;
begin
  if me is null or not public.is_active_user() then
    raise exception 'You must be signed in and not suspended' using errcode = 'insufficient_privilege';
  end if;
  if wanted < 1 or wanted > 7 then
    raise exception 'Choose 1 to 7 seats' using errcode = 'check_violation';
  end if;
  select * into r from public.rides where id = ride for update;
  if r.id is null or r.status <> 'scheduled' or r.departure_at <= now() then
    raise exception 'This ride is no longer available' using errcode = 'check_violation';
  end if;
  if r.driver_id = me then
    raise exception 'You cannot join your own ride' using errcode = 'check_violation';
  end if;
  if public.ride_has_block(r.id, me) then
    raise exception 'This ride is no longer available' using errcode = 'check_violation';
  end if;
  if r.women_only and coalesce((select p.gender from public.profiles p where p.id = me), '') <> 'female' then
    raise exception 'This ride is for women only' using errcode = 'check_violation';
  end if;
  if exists (select 1 from public.bookings b where b.ride_id = ride and b.rider_id = me and b.status = 'booked') then
    raise exception 'You have already joined this ride' using errcode = 'unique_violation';
  end if;
  if exists (select 1 from public.ride_requests q where q.ride_id = ride and q.rider_id = me and q.status = 'pending') then
    raise exception 'You have already asked to join this ride' using errcode = 'unique_violation';
  end if;
  if r.seats_booked >= r.seats_offered then
    raise exception 'This ride is full' using errcode = 'check_violation';
  end if;
  if r.seats_booked + wanted > r.seats_offered then
    raise exception 'Only % seats left on this ride', r.seats_offered - r.seats_booked
      using errcode = 'check_violation', detail = (r.seats_offered - r.seats_booked)::text;
  end if;
  return r;
end;
$function$;

-- Search: rides with a block are left out (one already joined stays visible).
CREATE OR REPLACE FUNCTION public.search_rides(pickup_lng double precision, pickup_lat double precision, dropoff_lng double precision, dropoff_lat double precision, leave_at timestamp with time zone)
 RETURNS TABLE(ride_id uuid, departure_at timestamp with time zone, pickup_label text, dropoff_label text, pickup_lat double precision, pickup_lng double precision, dropoff_lat double precision, dropoff_lng double precision, seats_offered integer, seats_left integer, fuel_cost_rwf integer, share_if_join_rwf integer, women_only boolean, already_joined boolean, pickup_walk_m integer, dropoff_walk_m integer, driver_first_name text, driver_photo_path text, car_make_model text, car_colour text, driver_rating numeric, driver_rating_count integer, driver_id uuid, driver_preferences text[], approve_riders boolean, already_requested boolean)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with me as (
    select auth.uid() as id,
           coalesce((select p.gender from public.profiles p where p.id = auth.uid()), '') = 'female' as female
  ), want as (
    select extensions.st_setsrid(extensions.st_makepoint(pickup_lng, pickup_lat), 4326) as a,
           extensions.st_setsrid(extensions.st_makepoint(dropoff_lng, dropoff_lat), 4326) as b,
           s.match_radius_m as radius,
           make_interval(mins => s.match_window_minutes) as window_
    from public.settings s
  ), candidates as (
    select r.*,
           -- The route: a straight line for now (see the note at the top).
           extensions.st_makeline(r.pickup::extensions.geometry, r.dropoff::extensions.geometry) as route
    from public.rides r, want
    where r.status = 'scheduled'
      and r.departure_at > now()
      and r.departure_at between leave_at - want.window_ and leave_at + want.window_
  )
  select c.id, c.departure_at, c.pickup_label, c.dropoff_label,
         extensions.st_y(c.pickup::extensions.geometry), extensions.st_x(c.pickup::extensions.geometry),
         extensions.st_y(c.dropoff::extensions.geometry), extensions.st_x(c.dropoff::extensions.geometry),
         c.seats_offered, c.seats_offered - c.seats_booked,
         c.fuel_cost_rwf, public.fuel_share(c.fuel_cost_rwf, c.seats_booked + 1),
         c.women_only,
         exists (select 1 from public.bookings b where b.ride_id = c.id and b.rider_id = me.id and b.status = 'booked'),
         round(extensions.st_distance(c.route::extensions.geography, want.a::extensions.geography))::integer,
         round(extensions.st_distance(c.route::extensions.geography, want.b::extensions.geography))::integer,
         p.first_name, p.photo_path, v.make_model, v.colour,
         rt.average, rt.count,
         c.driver_id, p.preferences,
         c.approve_riders,
         exists (select 1 from public.ride_requests q where q.ride_id = c.id and q.rider_id = me.id and q.status = 'pending')
  from candidates c
  cross join want
  cross join me
  join public.profiles p on p.id = c.driver_id and not p.is_suspended
  join public.vehicles v on v.id = c.vehicle_id
  cross join lateral public.rating_of(c.driver_id) rt
  where me.id is not null
    and c.driver_id <> me.id
    and (c.seats_booked < c.seats_offered
         or exists (select 1 from public.bookings b where b.ride_id = c.id and b.rider_id = me.id and b.status = 'booked'))
    and (not public.ride_has_block(c.id, me.id)
         or exists (select 1 from public.bookings b where b.ride_id = c.id and b.rider_id = me.id and b.status = 'booked'))
    and (not c.women_only or me.female)
    and extensions.st_dwithin(c.route::extensions.geography, want.a::extensions.geography, want.radius)
    and extensions.st_dwithin(c.route::extensions.geography, want.b::extensions.geography, want.radius)
    and extensions.st_linelocatepoint(c.route, want.a) < extensions.st_linelocatepoint(c.route, want.b)
  order by abs(extract(epoch from c.departure_at - leave_at)), c.departure_at
  limit 50;
$function$;

-- Ride alerts: none between people with a block.
CREATE OR REPLACE FUNCTION public.notify_ride_alerts()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if exists (select 1 from public.profiles p where p.id = new.driver_id and p.is_suspended) then
    return new;
  end if;
  insert into public.notifications (user_id, kind, ride_id, actor_name, amount_rwf)
  select distinct on (a.user_id)
         a.user_id, 'ride_alert', new.id, p.first_name, public.fuel_share(new.fuel_cost_rwf, new.seats_booked + 1)
  from public.ride_alerts a
  join public.profiles p on p.id = new.driver_id
  where public.ride_suits_alert(new, a)
    and not public.blocked_between(a.user_id, new.driver_id)
    -- One per driver per hour: a repeating ride's many dates tell the rider once.
    and not exists (
      select 1 from public.notifications n
      join public.rides r2 on r2.id = n.ride_id
      where n.user_id = a.user_id and n.kind = 'ride_alert'
        and r2.driver_id = new.driver_id and n.created_at > now() - interval '1 hour')
  order by a.user_id;
  return new;
end;
$function$;

-- Chat: messages from people I blocked are left out, uncounted and give no alert.
CREATE OR REPLACE FUNCTION public.ride_chat(ride uuid)
 RETURNS TABLE(message_id uuid, sender_id uuid, first_name text, is_driver boolean, mine boolean, body text, created_at timestamp with time zone)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select m.id, m.sender_id, p.first_name, m.sender_id = r.driver_id,
         m.sender_id = auth.uid(), m.body, m.created_at
  from public.ride_messages m
  join public.rides r on r.id = m.ride_id
  join public.profiles p on p.id = m.sender_id
  where m.ride_id = ride
    and (public.is_ride_member(ride) or public.is_admin())
    and not exists (select 1 from public.user_blocks x
                     where x.blocker_id = auth.uid() and x.blocked_id = m.sender_id)
  order by m.created_at, m.id
  limit 500;
$function$;
CREATE OR REPLACE FUNCTION public.my_unread_chats()
 RETURNS TABLE(ride_id uuid, unread integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select m.ride_id, count(*)::integer
  from public.ride_messages m
  left join public.chat_reads cr on cr.ride_id = m.ride_id and cr.user_id = auth.uid()
  where m.sender_id <> auth.uid()
    and m.created_at > coalesce(cr.read_at, '-infinity')
    and public.is_ride_member(m.ride_id)
    and not exists (select 1 from public.user_blocks x
                     where x.blocker_id = auth.uid() and x.blocked_id = m.sender_id)
  group by m.ride_id;
$function$;
CREATE OR REPLACE FUNCTION public.notify_chat_message()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
    continue when exists (select 1 from public.user_blocks x
                           where x.blocker_id = person and x.blocked_id = new.sender_id);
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
$function$;

-- 2. The word filter ------------------------------------------------------------------------
-- Whole words, lower case. A Kinyarwanda speaker still has to add Kinyarwanda words.
create table public.blocked_words (
  word text primary key check (word = lower(word) and word ~ '^[[:alnum:]'']{2,40}$')
);
alter table public.blocked_words enable row level security;
revoke all on public.blocked_words from anon, authenticated;
grant select, insert, delete on public.blocked_words to authenticated;
create policy blocked_words_admin on public.blocked_words for all
  using (public.is_admin()) with check (public.is_admin());

insert into public.blocked_words (word) values
  ('fuck'), ('fucking'), ('fucker'), ('motherfucker'), ('shit'), ('bullshit'), ('bitch'),
  ('cunt'), ('whore'), ('slut'), ('bastard'), ('asshole'), ('dickhead'), ('nigger'),
  ('nigga'), ('faggot');

create function public.has_blocked_word(body text) returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from public.blocked_words w
                  where w.word = any (regexp_split_to_array(lower(replace(body, '’', '''')), '[^[:alnum:]'']+')));
$$;
revoke execute on function public.has_blocked_word(text) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.send_ride_message(ride uuid, body text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
  if public.has_blocked_word(body) then
    raise exception 'This message has a word that is not allowed' using errcode = 'KB005';
  end if;
  insert into public.ride_messages (ride_id, sender_id, body)
  values (ride, auth.uid(), btrim(body))
  returning id into new_id;
  return new_id;
end;
$function$;

-- 3. Suspended riders -----------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.set_user_suspended(target uuid, suspended boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  b record;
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
    -- As a rider: the seats they booked are free again (drivers are told), requests are closed.
    for b in select bk.id, bk.ride_id, bk.seats from public.bookings bk join public.rides r on r.id = bk.ride_id
              where bk.rider_id = target and bk.status = 'booked' and r.status = 'scheduled'
              for update loop
      update public.bookings set status = 'cancelled', cancelled_at = now() where id = b.id;
      update public.rides set seats_booked = seats_booked - b.seats where id = b.ride_id;
    end loop;
    update public.ride_requests set status = 'withdrawn', decided_at = now()
     where rider_id = target and status = 'pending';
  end if;
end;
$function$;
