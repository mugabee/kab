-- Saved places (Home, Work, others) and recent searches.
--
-- Commuters choose the same places every day. A person can save up to 10 places
-- (one Home, one Work) and pick them with one tap; "Where to?" also shows their
-- last 5 searched routes. Both are private: only their owner reads them, and
-- they are written only through the functions below.

create table public.saved_places (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles (id) on delete cascade,
  kind        text not null check (kind in ('home', 'work', 'other')),
  label       text not null check (char_length(label) between 1 and 40),
  place_name  text not null check (char_length(place_name) between 1 and 120),
  point       extensions.geography(Point, 4326) not null,
  created_at  timestamptz not null default now()
);
create index saved_places_user_idx on public.saved_places (user_id);
-- One Home and one Work per person.
create unique index saved_places_one_home_work on public.saved_places (user_id, kind) where kind <> 'other';

create table public.recent_searches (
  id             uuid primary key default gen_random_uuid(),
  user_id        uuid not null references public.profiles (id) on delete cascade,
  pickup_name    text not null check (char_length(pickup_name) between 1 and 120),
  pickup         extensions.geography(Point, 4326) not null,
  dropoff_name   text not null check (char_length(dropoff_name) between 1 and 120),
  dropoff        extensions.geography(Point, 4326) not null,
  searched_at    timestamptz not null default now()
);
create index recent_searches_user_idx on public.recent_searches (user_id, searched_at desc);

alter table public.saved_places enable row level security;
alter table public.recent_searches enable row level security;
revoke all on public.saved_places, public.recent_searches from anon, authenticated;
grant select, delete on public.saved_places, public.recent_searches to authenticated;
create policy saved_places_own_read on public.saved_places for select to authenticated
  using (user_id = auth.uid());
create policy saved_places_own_delete on public.saved_places for delete to authenticated
  using (user_id = auth.uid());
create policy recent_searches_own_read on public.recent_searches for select to authenticated
  using (user_id = auth.uid());
create policy recent_searches_own_delete on public.recent_searches for delete to authenticated
  using (user_id = auth.uid());

create function public.my_saved_places()
returns table (id uuid, kind text, label text, place_name text, lat double precision, lng double precision)
language sql
stable
security definer
set search_path = ''
as $$
  select s.id, s.kind, s.label, s.place_name,
         extensions.st_y(s.point::extensions.geometry), extensions.st_x(s.point::extensions.geometry)
  from public.saved_places s
  where s.user_id = auth.uid()
  order by case s.kind when 'home' then 0 when 'work' then 1 else 2 end, s.created_at;
$$;

-- Saves a place. Saving Home or Work again replaces the old one.
create function public.save_place(kind text, label text, place_name text,
                                  lat double precision, lng double precision)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  new_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Sign in first' using errcode = 'insufficient_privilege';
  end if;
  if save_place.kind <> 'other' then
    delete from public.saved_places s where s.user_id = auth.uid() and s.kind = save_place.kind;
  elsif (select count(*) from public.saved_places s where s.user_id = auth.uid()) >= 10 then
    raise exception 'You can save up to 10 places' using errcode = 'check_violation';
  end if;
  insert into public.saved_places (user_id, kind, label, place_name, point)
  values (auth.uid(), save_place.kind, trim(save_place.label), trim(save_place.place_name),
          extensions.st_setsrid(extensions.st_makepoint(save_place.lng, save_place.lat), 4326)::extensions.geography)
  returning id into new_id;
  return new_id;
end;
$$;

create function public.my_recent_searches()
returns table (pickup_name text, pickup_lat double precision, pickup_lng double precision,
               dropoff_name text, dropoff_lat double precision, dropoff_lng double precision,
               searched_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select r.pickup_name, extensions.st_y(r.pickup::extensions.geometry), extensions.st_x(r.pickup::extensions.geometry),
         r.dropoff_name, extensions.st_y(r.dropoff::extensions.geometry), extensions.st_x(r.dropoff::extensions.geometry),
         r.searched_at
  from public.recent_searches r
  where r.user_id = auth.uid()
  order by r.searched_at desc
  limit 5;
$$;

-- Remembers a search: the same route again (both places within 100 m) only moves
-- it to the top. Only the last 5 are kept.
create function public.record_search(pickup_name text, pickup_lat double precision, pickup_lng double precision,
                                     dropoff_name text, dropoff_lat double precision, dropoff_lng double precision)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  p extensions.geography := extensions.st_setsrid(extensions.st_makepoint(pickup_lng, pickup_lat), 4326)::extensions.geography;
  d extensions.geography := extensions.st_setsrid(extensions.st_makepoint(dropoff_lng, dropoff_lat), 4326)::extensions.geography;
  same uuid;
begin
  if auth.uid() is null then
    raise exception 'Sign in first' using errcode = 'insufficient_privilege';
  end if;
  select r.id into same from public.recent_searches r
  where r.user_id = auth.uid()
    and extensions.st_dwithin(r.pickup, p, 100) and extensions.st_dwithin(r.dropoff, d, 100)
  limit 1;
  if same is not null then
    update public.recent_searches
       set searched_at = now(), pickup_name = trim(record_search.pickup_name),
           dropoff_name = trim(record_search.dropoff_name), pickup = p, dropoff = d
     where id = same;
  else
    insert into public.recent_searches (user_id, pickup_name, pickup, dropoff_name, dropoff)
    values (auth.uid(), trim(record_search.pickup_name), p, trim(record_search.dropoff_name), d);
  end if;
  delete from public.recent_searches r
  where r.user_id = auth.uid()
    and r.id not in (select r2.id from public.recent_searches r2
                     where r2.user_id = auth.uid() order by r2.searched_at desc limit 5);
end;
$$;

revoke execute on function public.my_saved_places() from public, anon;
revoke execute on function public.save_place(text, text, text, double precision, double precision) from public, anon;
revoke execute on function public.my_recent_searches() from public, anon;
revoke execute on function public.record_search(text, double precision, double precision, text, double precision, double precision) from public, anon;
grant execute on function public.my_saved_places() to authenticated;
grant execute on function public.save_place(text, text, text, double precision, double precision) to authenticated;
grant execute on function public.my_recent_searches() to authenticated;
grant execute on function public.record_search(text, double precision, double precision, text, double precision, double precision) to authenticated;
