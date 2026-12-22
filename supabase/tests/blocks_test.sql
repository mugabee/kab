-- KAB — blocking, the word filter, suspended riders (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(40);

-- Driver Tom; riders Ann, Bob and Cy; admin Ada.
create or replace function pg_temp.uid(who text) returns uuid language sql as $$
  select format('00000000-0000-0000-0000-0000000000%s', who)::uuid;
$$;
insert into auth.users (id, phone)
select pg_temp.uid(w), '+25078000093' || right(w, 1) from unnest(array['a0', 'a1', 'a2', 'a3', 'a4']) w;
update public.profiles set first_name = x.n, is_admin = x.n = 'Ada'
  from (values ('a0', 'Tom'), ('a1', 'Ann'), ('a2', 'Bob'), ('a3', 'Ada'), ('a4', 'Cy')) x(w, n) where id = pg_temp.uid(x.w);
insert into public.drivers (user_id, licence_number) values (pg_temp.uid('a0'), 'RW-A0');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values (pg_temp.uid('a0'), 'RAF 940 A', 'Toyota Noah', 'Silver', 4);
update public.drivers set status = 'approved' where user_id = pg_temp.uid('a0');
update public.settings set min_notice_minutes = 0;

create temp table ids (name text primary key, id uuid);
grant select, insert on ids to authenticated;
create or replace function pg_temp.id(name text) returns uuid language sql as $$
  select id from ids where ids.name = id.name;
$$;
create or replace function pg_temp.as_user(who text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', who), true);
$$;
create or replace function pg_temp.post(nm text, wait interval, ask boolean default false) returns void language plpgsql as $$
begin
  perform pg_temp.as_user('a0');
  with r as (
    insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                              departure_at, seats_offered, trip_fare_rwf, approve_riders)
    select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
           st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
           st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography, 'Remera', now() + wait, 4, 0, ask
    returning id)
  insert into ids select nm, id from r;
end;
$$;
-- How many of the test's rides the current person finds around a time.
create or replace function pg_temp.found(wait interval) returns int language sql as $$
  select count(*)::int from public.search_rides(30.1040, -1.9690, 30.1120, -1.9460, now() + wait)
   where ride_id in (select id from ids);
$$;

set local role authenticated;
select pg_temp.post('one', interval '5 hours');
select pg_temp.post('two', interval '10 hours');
select pg_temp.post('ask', interval '15 hours', true);
select pg_temp.as_user('a1');
select public.book_ride(pg_temp.id('one'));
select pg_temp.as_user('a2');
select public.book_ride(pg_temp.id('one'));
select is(pg_temp.found(interval '10 hours'), 1, 'before any block, Bob finds Tom''s ride');
select public.request_ride(pg_temp.id('ask'));

-- 1. A rider blocks the driver --------------------------------------------------------------------
select results_eq($$ select pickup_label, booking_id is not null from public.block_person(pg_temp.uid('a0')) $$,
                  $$ values ('Kicukiro', true) $$, 'blocking returns the coming ride both are on, to leave it');
select is(pg_temp.found(interval '10 hours'), 0, 'Bob no longer finds Tom''s other rides');
select is(pg_temp.found(interval '5 hours'), 1, 'the ride Bob already joined stays visible');
select throws_ok($$ select public.book_ride(pg_temp.id('two')) $$, '23514', 'This ride is no longer available',
                 'nor can Bob join them, and the message doesn''t mention a block');
select is((select status::text from public.ride_requests where rider_id = auth.uid()), 'withdrawn',
          'Bob''s open request to Tom is withdrawn');
select is((select string_agg(first_name, ',') from public.my_blocked_people()), 'Tom', 'Bob sees who he blocked');
select lives_ok($$ select public.block_person(pg_temp.uid('a0')) $$, 'blocking twice is fine');
select throws_ok($$ select public.block_person(pg_temp.uid('a2')) $$, '23514', null, 'nobody blocks themselves');
select throws_ok($$ select public.block_person(gen_random_uuid()) $$, 'P0002', null, 'the person must exist');
select throws_ok($$ insert into public.user_blocks values (auth.uid(), pg_temp.uid('a1')) $$, '42501', null, 'the table is written only by the functions');

-- 2. The person blocked is not told -------------------------------------------------------------------
select pg_temp.as_user('a0');
select is((select count(*)::int from public.user_blocks), 0, 'Tom cannot see he was blocked');
select is((select count(*)::int from public.my_blocked_people()), 0, '...in his own list either');
reset role;
select is((select count(*)::int from public.notifications where user_id = pg_temp.uid('a0')
            and kind::text not in ('rider_joined', 'ride_requested')), 0, '...and gets no alert about it');
select is((select seats_booked from public.rides where id = pg_temp.id('one')), 2, 'the shared ride goes on until Bob leaves');

-- 3. Chat ---------------------------------------------------------------------------------------------------
delete from public.notifications;
set local role authenticated;
select public.send_ride_message(pg_temp.id('one'), 'Message from Tom');
select pg_temp.as_user('a1');
select public.send_ride_message(pg_temp.id('one'), 'Message from Ann');
select pg_temp.as_user('a2');
select is((select string_agg(first_name, ',') from public.ride_chat(pg_temp.id('one'))), 'Ann', 'Bob doesn''t see Tom''s messages');
select is((select unread from public.my_unread_chats()), 1, '...nor counts them as unread');
select pg_temp.as_user('a1');
select is((select count(*)::int from public.ride_chat(pg_temp.id('one'))), 2, 'the others see every message');
reset role;
select is((select string_agg(actor_name, ',') from public.notifications where user_id = pg_temp.uid('a2') and kind = 'chat_message'),
          'Ann', 'Bob gets no alert for Tom''s message');

-- 4. Riders who blocked each other don't share a car ----------------------------------------------------------
set local role authenticated;
select pg_temp.as_user('a4');
select public.block_person(pg_temp.uid('a1'));
select is(pg_temp.found(interval '5 hours'), 0, 'Cy doesn''t find a ride Ann is on');
select throws_ok($$ select public.book_ride(pg_temp.id('one')) $$, '23514', null, '...nor join it');
select is(pg_temp.found(interval '10 hours'), 1, 'but finds Tom''s ride without Ann');
select public.request_ride(pg_temp.id('ask'));

-- 5. A driver blocks a rider --------------------------------------------------------------------------------------
select pg_temp.as_user('a0');
select is((select count(*)::int from public.block_person(pg_temp.uid('a4'))), 0, 'no coming ride shared with Cy');
select results_eq($$ select booking_id from public.block_person(pg_temp.uid('a1')) $$, $$ values (null::uuid) $$,
                  'as the driver, the shared ride has no booking to leave');
reset role;
select is((select status::text from public.ride_requests where rider_id = pg_temp.uid('a4')), 'declined', 'Cy''s request is declined');
select is((select count(*)::int from public.notifications where user_id = pg_temp.uid('a4') and kind = 'request_declined'), 1,
          '...with the usual alert');
set local role authenticated;
select pg_temp.as_user('a4');
select is(pg_temp.found(interval '10 hours'), 0, 'a rider the driver blocked doesn''t find his rides');

-- Ride alerts: Bob (who blocked Tom) and Ann (whom Tom blocked) get none for Tom's new ride; Ada does.
select pg_temp.as_user(w), public.create_ride_alert('Kicukiro', -1.9690, 30.1040, 'Remera', -1.9460, 30.1120, now() + interval '20 hours')
  from unnest(array['a1', 'a2', 'a3']) w;
select pg_temp.post('new', interval '20 hours');
reset role;
select is((select string_agg(p.first_name, ',') from public.notifications n join public.profiles p on p.id = n.user_id
            where n.kind = 'ride_alert' and n.ride_id = pg_temp.id('new')), 'Ada', 'no ride alerts between people with a block');

-- 6. Unblocking, and deleting an account -----------------------------------------------------------------------------
set local role authenticated;
select pg_temp.as_user('a2');
select public.unblock_person(pg_temp.uid('a0'));
select is(pg_temp.found(interval '10 hours'), 1, 'after unblocking, Bob finds Tom''s rides again');
select pg_temp.as_user('a4');
select public.unblock_person(pg_temp.uid('a4'));
select is((select count(*)::int from public.my_blocked_people()), 1, 'nobody can lift a block someone else made');
reset role;
update public.profiles set deleted_at = now() where id = pg_temp.uid('a4');
select is((select count(*)::int from public.user_blocks where pg_temp.uid('a4') in (blocker_id, blocked_id)), 0,
          'deleting an account removes its blocks, both ways');

-- 7. The word filter -----------------------------------------------------------------------------------------------------
insert into public.blocked_words (word) values ('zzbad') on conflict do nothing;
set local role authenticated;
select pg_temp.as_user('a1');
select throws_ok($$ select public.send_ride_message(pg_temp.id('one'), 'You are ZZbad!') $$, 'KB005', null,
                 'a message with an offensive word is refused, whatever the capitals');
select lives_ok($$ select public.send_ride_message(pg_temp.id('one'), 'The zzbadger road') $$, 'words that only contain one are fine');
select is((select count(*)::int from public.blocked_words), 0, 'people cannot read the list');
select throws_ok($$ insert into public.blocked_words values ('hello') $$, '42501', null, '...nor change it');
select pg_temp.as_user('a3');
select lives_ok($$ insert into public.blocked_words values ('zzworse') $$, 'admins add words');
select lives_ok($$ delete from public.blocked_words where word = 'zzworse' $$, '...and remove them');

-- 8. A suspended rider --------------------------------------------------------------------------------------------------------
select public.set_user_suspended(pg_temp.uid('a2'), true);
reset role;
select is((select status::text from public.bookings where rider_id = pg_temp.uid('a2')), 'cancelled', 'a suspended rider loses the booked seat');
select is((select seats_booked from public.rides where id = pg_temp.id('one')), 1, '...which is free again');
select is((select count(*)::int from public.notifications where user_id = pg_temp.uid('a0') and kind = 'rider_left'), 1, 'the driver is told');

select * from finish();
rollback;
