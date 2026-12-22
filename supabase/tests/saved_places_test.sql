-- KAB — saved places and recent searches (pgTAP). Run with: supabase test db
-- Each person reads and changes only their own; at most one Home and one Work,
-- 10 places and 5 recent searches.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(16);

insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000d1', '250780000401'),
  ('00000000-0000-0000-0000-0000000000d2', '250780000402');

create or replace function pg_temp.as_user(who text) returns void language sql as $$
  select set_config('request.jwt.claims',
    json_build_object('sub', '00000000-0000-0000-0000-0000000000' || who, 'role', 'authenticated')::text, true);
$$;

select pg_temp.as_user('d1');
set local role authenticated;

-- Saved places
select lives_ok($$ select public.save_place('home', 'Home', 'Kimironko', -1.95, 30.12) $$, 'Lia saves Home');
select lives_ok($$ select public.save_place('work', 'Work', 'Kigali Heights', -1.953, 30.093) $$, '...and Work');
select lives_ok($$ select public.save_place('home', 'Home', 'Remera', -1.958, 30.11) $$, 'saving Home again');
select is((select count(*)::int from public.my_saved_places() where kind = 'home'), 1, '...replaces the old Home');
select is((select place_name from public.my_saved_places() where kind = 'home'), 'Remera', '...with the new place');
select is((select round(lat::numeric, 3) from public.my_saved_places() where kind = 'home'), -1.958, 'the point comes back');
select is((select kind from public.my_saved_places() limit 1), 'home', 'Home is listed first');
select lives_ok($$ select public.save_place('other', 'School', 'Green Hills', -1.94, 30.1)
                   from generate_series(1, 8) $$, 'up to 10 places');
select throws_ok($$ select public.save_place('other', 'Gym', 'Nyarutarama', -1.93, 30.1) $$, '23514', null,
  'an 11th place is refused');
select throws_ok($$ insert into public.saved_places (user_id, kind, label, place_name, point)
                   values (auth.uid(), 'other', 'x', 'x', 'POINT(30 -1.9)') $$, '42501', null,
  'places are written only through save_place()');

-- Recent searches
select public.record_search('Kimironko', -1.95, 30.12, 'Town', -1.944, 30.06);
select public.record_search('Remera', -1.958, 30.11, 'Kacyiru', -1.94, 30.09);
-- Within one transaction every search gets the same time: make the first two older.
reset role;
update public.recent_searches set searched_at = searched_at
  - case trim(pickup_name) when 'Kimironko' then interval '2 minutes' else interval '1 minute' end;
set local role authenticated;
select public.record_search('Kimironko ', -1.9501, 30.1201, 'Town', -1.944, 30.06); -- same route again
select is((select count(*)::int from public.my_recent_searches()), 2, 'the same route is kept once');
select is((select pickup_name from public.my_recent_searches() limit 1), 'Kimironko', '...and moves to the top');
select public.record_search('P' || g, -1.9 - g / 100.0, 30.0, 'D', -1.8, 30.2) from generate_series(1, 6) g;
select is((select count(*)::int from public.my_recent_searches()), 5, 'only the last 5 are kept');
select is((select count(*)::int from public.recent_searches), 5, '...also in the table');

-- Someone else sees none of it, and can't delete it.
select pg_temp.as_user('d2');
select is((select count(*)::int from public.my_saved_places()), 0, 'Max sees none of Lia''s places');
select is((select count(*)::int from public.saved_places) + (select count(*)::int from public.recent_searches), 0,
  '...nor her searches, even reading the tables');
reset role;

select * from finish();
rollback;
