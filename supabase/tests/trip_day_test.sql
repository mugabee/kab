-- KAB — the trip day: start, board with PIN, end, payments (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(36);

-- Driver Tom; riders Ann, Bob, Cat; outsider Oli.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000f0', '+250780000900'),
  ('00000000-0000-0000-0000-0000000000f1', '+250780000901'),
  ('00000000-0000-0000-0000-0000000000f2', '+250780000902'),
  ('00000000-0000-0000-0000-0000000000f3', '+250780000903'),
  ('00000000-0000-0000-0000-0000000000f4', '+250780000904');
update public.profiles set first_name = 'Tom' where id = '00000000-0000-0000-0000-0000000000f0';
update public.profiles set first_name = 'Ann' where id = '00000000-0000-0000-0000-0000000000f1';
update public.profiles set first_name = 'Bob' where id = '00000000-0000-0000-0000-0000000000f2';
update public.profiles set first_name = 'Cat' where id = '00000000-0000-0000-0000-0000000000f3';
update public.profiles set first_name = 'Oli' where id = '00000000-0000-0000-0000-0000000000f4';
insert into public.drivers (user_id, licence_number, status) values ('00000000-0000-0000-0000-0000000000f0', 'RW-F0', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000f0', 'RAF 900 F', 'Toyota Noah', 'Silver', 4);
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000f0';

-- Rides leaving in 10 minutes are allowed here (the usual minimum notice is 30).
update public.settings set min_notice_minutes = 0, collect_fuel_shares = false, trip_start_early_minutes = 15;

create temp table ids (name text primary key, id uuid);
grant select, insert, update on ids to authenticated;

create or replace function pg_temp.as_user(who text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', who), true);
$$;
create or replace function pg_temp.id(name text) returns uuid language sql as $$
  select id from ids where ids.name = id.name;
$$;
create or replace function pg_temp.uid(who text) returns uuid language sql as $$
  select format('00000000-0000-0000-0000-0000000000%s', who)::uuid;
$$;
-- Riders' PINs, copied here before acting as the driver (who can't read them, rightly).
create temp table pins (booking text primary key, pin text);
grant select on pins to authenticated;
create or replace function pg_temp.pin(booking text) returns text language sql as $$
  select pin from pins where pins.booking = pin.booking;
$$;
create or replace function pg_temp.wrong(booking text) returns text language sql as $$
  select lpad(((pin::integer + 1) % 10000)::text, 4, '0') from pins where pins.booking = wrong.booking;
$$;

-- Tom posts three rides Kicukiro -> Remera: two leaving in 10 minutes, one tomorrow.
select pg_temp.as_user('f0');
set local role authenticated;
with r as (
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
         st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography, 'Remera',
         now() + x.wait, 4, 0
    from (values (interval '10 minutes'), (interval '11 minutes'), (interval '1 day')) x(wait)
  returning id, departure_at
)
insert into ids
select case row_number() over (order by departure_at) when 1 then 'soon' when 2 then 'paid' else 'later' end, id
  from r;
reset role;

-- Ann, Bob and Cat join both rides leaving soon.
create or replace function pg_temp.join(who text, ride text) returns void language plpgsql as $$
begin
  perform pg_temp.as_user(who);
  insert into ids select who || '@' || ride, booking_id from public.book_ride(pg_temp.id(ride));
end;
$$;
set local role authenticated;
select pg_temp.join(w, r) from (values ('f1'), ('f2'), ('f3')) a(w), (values ('soon'), ('paid')) b(r);
reset role;
insert into pins select i.name, b.pin from ids i join public.bookings b on b.id = i.id;

-- 1. Starting ---------------------------------------------------------------------------------------
select pg_temp.as_user('f0');
set local role authenticated;
select throws_ok($$ update public.rides set status = 'in_progress' where id = pg_temp.id('soon') $$,
                 '42501', null, 'a driver cannot set "in progress" directly');
select throws_ok($$ select public.start_ride(pg_temp.id('later')) $$,
                 '23514', null, 'a trip cannot start long before departure');
select lives_ok($$ select public.start_ride(pg_temp.id('soon')) $$, 'the driver starts the trip 10 minutes early');
reset role;
select is((select status::text from public.rides where id = pg_temp.id('soon')), 'in_progress', 'the ride is in progress');
select is((select count(*)::integer from public.notifications where ride_id = pg_temp.id('soon') and kind = 'trip_started'),
          3, 'every booked rider is told the trip has started');

select pg_temp.as_user('f1');
set local role authenticated;
select throws_ok($$ select public.start_ride(pg_temp.id('paid')) $$, 'P0002', null, 'a rider cannot start the driver''s ride');
select throws_ok($$ select public.cancel_booking(pg_temp.id('f1@soon')) $$, null, null,
                 'a rider cannot leave once the trip has started');
reset role;

select pg_temp.as_user('f0');
set local role authenticated;
select throws_ok($$ update public.rides set status = 'cancelled' where id = pg_temp.id('soon') $$,
                 '23514', null, 'a started trip cannot be cancelled');
select throws_ok($$ update public.rides set seats_offered = 2 where id = pg_temp.id('soon') $$,
                 '23514', null, 'a started trip cannot be edited');

-- 2. Boarding -----------------------------------------------------------------------------------------
select is(public.board_rider(pg_temp.id('f1@soon'), pg_temp.wrong('f1@soon')), 'wrong_pin', 'a wrong PIN does not board');
select is(public.board_rider(pg_temp.id('f1@soon'), null), 'wrong_pin', 'no PIN does not board either');
select is(public.board_rider(pg_temp.id('f1@soon'), pg_temp.pin('f1@soon')), 'boarded', 'the right PIN boards the rider');
select is(public.board_rider(pg_temp.id('f2@soon'), pg_temp.pin('f2@soon')), 'boarded', 'a second rider boards');
select throws_ok($$ select public.board_rider(pg_temp.id('f1@paid'), pg_temp.pin('f1@paid')) $$,
                 '23514', null, 'nobody boards before the trip starts');
reset role;
select is((select pin_attempts from public.bookings where id = pg_temp.id('f1@soon')), 2, 'the wrong tries are counted');

select pg_temp.as_user('f4');
set local role authenticated;
select throws_ok($$ select public.board_rider(pg_temp.id('f3@soon'), '0000') $$, 'P0002', null,
                 'someone else cannot board riders');
reset role;

-- Ten wrong tries lock that rider's PIN.
select pg_temp.as_user('f0');
set local role authenticated;
select public.board_rider(pg_temp.id('f3@soon'), pg_temp.wrong('f3@soon')) from generate_series(1, 9);
select is(public.board_rider(pg_temp.id('f3@soon'), pg_temp.wrong('f3@soon')), 'locked', 'the 10th wrong try locks the PIN');
select is(public.board_rider(pg_temp.id('f3@soon'), pg_temp.pin('f3@soon')), 'locked', 'then even the right PIN is refused');
select ok((select pin_locked from public.ride_riders(pg_temp.id('soon')) where first_name = 'Cat'), 'the driver sees it is locked');

-- 3. Ending (free beta: nothing to pay) ------------------------------------------------------------------
select throws_ok($$ select public.confirm_payment(pg_temp.id('f1@soon'), 'cash') $$, '23514', null,
                 'no payment before the trip ends');
select lives_ok($$ select public.end_ride(pg_temp.id('soon')) $$, 'the driver ends the trip');
reset role;
select is((select status::text from public.rides where id = pg_temp.id('soon')), 'completed', 'the ride is completed');
select is((select final_share_rwf from public.bookings where id = pg_temp.id('f1@soon')), 0,
          'during the free beta a rider on board owes nothing');
select is((select count(*)::integer from public.notifications where ride_id = pg_temp.id('soon') and kind = 'trip_ended'),
          2, 'only the riders on board are told they arrived');
select pg_temp.as_user('f0');
set local role authenticated;
select throws_ok($$ select public.confirm_payment(pg_temp.id('f1@soon'), 'cash') $$, '23514', null,
                 'nothing to confirm when nothing is owed');
select throws_ok($$ select public.start_ride(pg_temp.id('soon')) $$, '23514', null, 'a finished ride cannot start again');
reset role;

-- 4. Ending with shares collected: Ann and Bob board, Cat does not ------------------------------------------
update public.settings set collect_fuel_shares = true;
select pg_temp.as_user('f0');
set local role authenticated;
select public.start_ride(pg_temp.id('paid'));
select public.board_rider(pg_temp.id('f1@paid'), pg_temp.pin('f1@paid'));
select public.board_rider(pg_temp.id('f2@paid'), pg_temp.pin('f2@paid'));
select public.end_ride(pg_temp.id('paid'));
reset role;

select is((select final_share_rwf from public.bookings where id = pg_temp.id('f1@paid')),
          (select least(b.quoted_share_rwf, public.fuel_share(r.fuel_cost_rwf, 2))
             from public.bookings b join public.rides r on r.id = b.ride_id where b.id = pg_temp.id('f1@paid')),
          'a rider on board owes the share for the riders on board, never more than quoted');
select ok((select final_share_rwf <= quoted_share_rwf from public.bookings where id = pg_temp.id('f2@paid')),
          'never more than the share quoted when joining');
select ok((select sum(b.final_share_rwf) <= r.fuel_cost_rwf
             from public.bookings b join public.rides r on r.id = b.ride_id
            where b.ride_id = pg_temp.id('paid') group by r.fuel_cost_rwf),
          'riders together never pay more than the fuel cost');
select is((select final_share_rwf from public.bookings where id = pg_temp.id('f3@paid')), null::integer,
          'a no-show owes nothing');

select pg_temp.as_user('f1');
set local role authenticated;
select throws_ok($$ select public.confirm_payment(pg_temp.id('f1@paid'), 'momo') $$, 'P0002', null,
                 'a rider cannot mark their own payment');
select is((select row(boarded, paid_method, collect_fuel_shares)::text from public.my_bookings() where booking_id = pg_temp.id('f1@paid')),
          '(t,,t)', 'the rider sees they boarded and still owe their share');
reset role;

select pg_temp.as_user('f0');
set local role authenticated;
select throws_ok($$ select public.confirm_payment(pg_temp.id('f1@paid'), 'card') $$, '23514', null,
                 'only MoMo or cash');
select lives_ok($$ select public.confirm_payment(pg_temp.id('f1@paid'), 'momo') $$, 'the driver confirms a MoMo payment');
select is((select paid_method from public.ride_riders(pg_temp.id('paid')) where first_name = 'Ann'), 'momo',
          'the driver sees it was paid by MoMo');
reset role;

select pg_temp.as_user('f3');
set local role authenticated;
select is((select row(boarded, final_share_rwf)::text from public.my_bookings() where booking_id = pg_temp.id('f3@paid')),
          '(f,)', 'the no-show sees they did not board and owe nothing');
reset role;

select * from finish();
rollback;
