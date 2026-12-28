-- KAB — admins change settings and the word list (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(33);

-- Admin Ada, driver Tom, suspended admin Sue.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000b1', '+250780000951'),
  ('00000000-0000-0000-0000-0000000000b2', '+250780000952'),
  ('00000000-0000-0000-0000-0000000000b3', '+250780000953');
update public.profiles set first_name = 'Ada', is_admin = true where id = '00000000-0000-0000-0000-0000000000b1';
update public.profiles set first_name = 'Tom' where id = '00000000-0000-0000-0000-0000000000b2';
update public.profiles set first_name = 'Sue', is_admin = true, is_suspended = true where id = '00000000-0000-0000-0000-0000000000b3';
insert into public.drivers (user_id, licence_number) values ('00000000-0000-0000-0000-0000000000b2', 'RW-B2');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats, fuel_type, litres_per_100km)
  values ('00000000-0000-0000-0000-0000000000b2', 'RAF 951 B', 'Toyota Noah', 'Silver', 4, 'petrol', 8);
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000b2';
update public.settings set min_notice_minutes = 0, petrol_price_rwf = 2000, diesel_price_rwf = 1900,
  commission_pct = 10, commission_collect_at_rwf = 25000;
delete from public.setting_changes;

create function pg_temp.as_user(who text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', who), true);
$$;
create function pg_temp.post(wait interval) returns integer language sql as $$
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
         st_setsrid(st_makepoint(30.1127, -1.9240), 4326)::geography, 'Remera', now() + wait, 4, 0
  returning fuel_cost_rwf;
$$;
create temp table costs (name text, cost integer);
grant all on costs to authenticated;

-- 1. Who may change things --------------------------------------------------------------------
set local role authenticated;
select pg_temp.as_user('b2');
select throws_ok($$ select public.change_setting('petrol_price_rwf', 2000, 2500) $$, '42501', null, 'a non-admin cannot change a price');
select throws_ok($$ select public.add_blocked_word('zzone') $$, '42501', null, '...nor add a word');
select throws_ok($$ select public.remove_blocked_word('shit') $$, '42501', null, '...nor remove one');
select is((select count(*)::int from public.setting_changes), 0, '...nor read the history');
insert into costs select 'before', pg_temp.post('2 hours');
select pg_temp.as_user('b3');
select throws_ok($$ select public.change_setting('petrol_price_rwf', 2000, 2500) $$, '42501', null, 'a suspended admin cannot either');
reset role;
select ok(not has_function_privilege('anon', 'public.change_setting(text,integer,integer)', 'execute')
      and not has_function_privilege('anon', 'public.add_blocked_word(text)', 'execute')
      and not has_function_privilege('anon', 'public.remove_blocked_word(text)', 'execute'), 'signed-out visitors cannot call the functions');
select ok(not has_table_privilege('anon', 'public.setting_changes', 'select'), '...nor read the history');

-- 2. Changing a price ---------------------------------------------------------------------------
set local role authenticated;
select pg_temp.as_user('b1');
select throws_ok($$ update public.settings set petrol_price_rwf = 1 $$, '42501', null, 'even an admin cannot write to the table directly');
select throws_ok($$ update public.settings set collect_fuel_shares = true $$, '42501', null, '...nor turn paid rides on');
select throws_ok($$ select public.change_setting('collect_fuel_shares', 0, 1) $$, '23514', null, '...nor through the function');
select throws_ok($$ select public.change_setting('petrol_price_rwf', 2000, 250) $$, '23514', null, 'a price with a digit missing is refused');
select throws_ok($$ select public.change_setting('petrol_price_rwf', 2000, 25000) $$, '23514', null, 'a price with a digit too many is refused');
select throws_ok($$ select public.change_setting('petrol_price_rwf', 2000, null) $$, '23514', null, 'an empty price is refused');
select throws_ok($$ select public.change_setting('petrol_price_rwf', 1999, 2500) $$, 'KB006', null, 'a price somebody else changed meanwhile is not overwritten');
select lives_ok($$ select public.change_setting('petrol_price_rwf', 2000, 4000) $$, 'an admin changes the petrol price');
select is((select petrol_price_rwf from public.settings), 4000, '...and it is saved');
select is((select diesel_price_rwf from public.settings), 1900, '...and nothing else changes');
select lives_ok($$ select public.change_setting('petrol_price_rwf', 4000, 4000) $$, 'saving the same price is fine');
select results_eq($$ select item, old_value, new_value, changed_by from public.setting_changes $$,
  $$ values ('petrol_price_rwf', '2000', '4000', '00000000-0000-0000-0000-0000000000b1'::uuid) $$,
  'the history says what changed and who did it, once');
select throws_ok($$ delete from public.setting_changes $$, '42501', null, 'nobody can erase the history');
select throws_ok($$ insert into public.setting_changes (item) values ('x') $$, '42501', null, '...nor add to it');

-- The API runs with "safeupdate", which these tests can't load: it refuses an UPDATE without WHERE.
select ok((select prosrc ~ 'update public\.settings[^;]* where ' from pg_proc where proname = 'change_setting'),
          'the update has a WHERE, or it would fail in the app');

-- 3. Rides ----------------------------------------------------------------------------------------
select pg_temp.as_user('b2');
insert into costs select 'after', pg_temp.post('5 hours');
reset role;
select is((select fuel_cost_rwf from public.rides where driver_id = '00000000-0000-0000-0000-0000000000b2' order by departure_at limit 1),
          (select cost from costs where name = 'before'), 'a ride already posted keeps its cost');
select ok((select a.cost between 2 * b.cost - 2 and 2 * b.cost + 2 from costs a, costs b where a.name = 'after' and b.name = 'before'),
          'a new ride uses the new price');

-- 4. The commission ----------------------------------------------------------------------------------
set local role authenticated;
select pg_temp.as_user('b1');
select lives_ok($$ select public.change_setting('commission_pct', 10, 12) $$, 'an admin changes the commission');
select throws_ok($$ select public.change_setting('commission_pct', 12, 31) $$, '23514', null, 'more than 30% is refused');
select throws_ok($$ select public.change_setting('commission_collect_at_rwf', 25000, 0) $$, '23514', null, 'a collect amount of 0 is refused');

-- 5. The word list -------------------------------------------------------------------------------------
select is(public.add_blocked_word('  ZZWorse '), true, 'an admin adds a word; spaces and capitals are tidied');
select is(public.add_blocked_word('zzworse'), false, 'a word already there is not added twice');
select throws_ok($$ select public.add_blocked_word('two words') $$, '23514', null, 'only single words are accepted');
select public.remove_blocked_word('zzworse');
select is((select count(*)::int from public.blocked_words where word = 'zzworse'), 0, 'an admin removes a word');
select results_eq($$ select old_value, new_value from public.setting_changes where item = 'blocked_word' order by id $$,
  $$ values (null, 'zzworse'), ('zzworse', null) $$, 'both are in the history');

-- 6. Changes made outside the app ---------------------------------------------------------------------------
reset role;
select set_config('request.jwt.claims', '', true);
update public.settings set driver_phone_check = case driver_phone_check when 'sms' then 'admin_call' else 'sms' end;
select is((select count(*)::int from public.setting_changes where item = 'driver_phone_check' and changed_by is null), 1,
          'a change made outside the app is recorded too, without a name');

select * from finish();
rollback;
