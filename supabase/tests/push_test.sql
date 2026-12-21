-- KAB — phone notifications: device tokens and the push trigger (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(20);

-- Driver Tom, riders Ann and Bob.
insert into auth.users (id, phone) values
  ('00000000-0000-0000-0000-0000000000f0', '+250780000900'),
  ('00000000-0000-0000-0000-0000000000f1', '+250780000901'),
  ('00000000-0000-0000-0000-0000000000f2', '+250780000902');
update public.profiles set first_name = 'Tom' where id = '00000000-0000-0000-0000-0000000000f0';
update public.profiles set first_name = 'Ann' where id = '00000000-0000-0000-0000-0000000000f1';
update public.profiles set first_name = 'Bob' where id = '00000000-0000-0000-0000-0000000000f2';
insert into public.drivers (user_id, licence_number, status) values ('00000000-0000-0000-0000-0000000000f0', 'RW-F0', 'approved');
insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
  values ('00000000-0000-0000-0000-0000000000f0', 'RAF 900 F', 'Toyota Noah', 'Silver', 4);
update public.drivers set status = 'approved' where user_id = '00000000-0000-0000-0000-0000000000f0';
update public.settings set min_notice_minutes = 0;

-- Push settings from a local live check must not change these tests.
select vault.update_secret(id, new_name => 'moved-by-test-' || name)
  from vault.secrets where name in ('kab_push_url', 'kab_push_secret');

create temp table ids (name text primary key, id uuid);
grant select, insert on ids to authenticated;
create or replace function pg_temp.as_user(who text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"00000000-0000-0000-0000-0000000000%s","role":"authenticated"}', who), true);
$$;
create or replace function pg_temp.id(name text) returns uuid language sql as $$
  select id from ids where ids.name = id.name;
$$;
-- Calls queued for send-push (pg_net sends them after the transaction).
create or replace function pg_temp.queued() returns bigint language sql as $$
  select count(*) from net.http_request_queue where url like '%send-push%';
$$;

-- Tom posts a ride (the notifications below need one).
select pg_temp.as_user('f0');
set local role authenticated;
with r as (
  insert into public.rides (driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                            departure_at, seats_offered, trip_fare_rwf)
  select auth.uid(), (select id from public.vehicles where driver_id = auth.uid()),
         st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
         st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography, 'Remera',
         now() + interval '2 hours', 4, 0
  returning id
)
insert into ids select 'ride', id from r;
reset role;

-- 1. The table is protected --------------------------------------------------------------------------
select ok((select relrowsecurity from pg_class where oid = 'public.device_tokens'::regclass),
  'device_tokens has row-level security');

-- 2. Registering phones --------------------------------------------------------------------------
select pg_temp.as_user('f1');
set local role authenticated;
select lives_ok($$ select public.register_device('ann-phone-token-0000000001', 'android') $$,
  'Ann registers her phone');
select is((select count(*) from public.device_tokens), 1::bigint, 'Ann sees her phone');
select throws_ok($$ insert into public.device_tokens (token, user_id, platform)
                    values ('fake-token-for-someone-0001', auth.uid(), 'android') $$,
  '42501', null, 'nobody writes phones directly');
select throws_ok($$ select public.register_device('ann-phone-token-0000000002', 'windows') $$,
  '22023', null, 'unknown platform refused');
select throws_ok($$ select public.register_device('short', 'android') $$,
  '23514', null, 'a token that is too short is refused');

select pg_temp.as_user('f2');
select is((select count(*) from public.device_tokens), 0::bigint, 'Bob does not see Ann''s phone');
select lives_ok($$ select public.unregister_device('ann-phone-token-0000000001') $$,
  'Bob tries to remove Ann''s phone');
reset role;
select is((select count(*) from public.device_tokens where user_id = '00000000-0000-0000-0000-0000000000f1'),
  1::bigint, '... and it is still Ann''s');

-- Bob signs in on Ann's phone: the phone moves to Bob.
select pg_temp.as_user('f2');
set local role authenticated;
select public.register_device('ann-phone-token-0000000001', 'android');
reset role;
select is((select user_id from public.device_tokens where token = 'ann-phone-token-0000000001'),
  '00000000-0000-0000-0000-0000000000f2'::uuid, 'a phone used by someone new moves to them');

-- Bob signs out: the phone is removed.
select pg_temp.as_user('f2');
set local role authenticated;
select public.unregister_device('ann-phone-token-0000000001');
reset role;
select is((select count(*) from public.device_tokens where token = 'ann-phone-token-0000000001'), 0::bigint, 'signing out removes the phone');

-- Signed out (anon) can't register.
set local role anon;
select throws_ok($$ select public.register_device('anon-phone-token-000000001', 'ios') $$,
  '42501', null, 'signed-out users can''t register a phone');
reset role;

-- 3. The push trigger --------------------------------------------------------------------------
-- Ann has a phone again; Bob has none.
select pg_temp.as_user('f1');
set local role authenticated;
select public.register_device('ann-phone-token-0000000001', 'ios');
reset role;

-- Push not set up (no Vault settings): the notification is made, nothing is sent.
insert into public.notifications (user_id, kind, ride_id, actor_name)
  values ('00000000-0000-0000-0000-0000000000f1', 'trip_started', pg_temp.id('ride'), null);
select is(pg_temp.queued(), 0::bigint, 'push not set up: nothing sent');
select is((select count(*) from public.notifications where user_id = '00000000-0000-0000-0000-0000000000f1'),
  1::bigint, '... and the notification is still made');

-- Push set up.
select vault.create_secret('http://kong:8000/functions/v1/send-push', 'kab_push_url');
select vault.create_secret('test-push-secret-not-real', 'kab_push_secret');

insert into public.notifications (user_id, kind, ride_id)
  values ('00000000-0000-0000-0000-0000000000f1', 'ride_cancelled', pg_temp.id('ride'))
  returning id \gset
select is(pg_temp.queued(), 1::bigint, 'a new notification for Ann is sent to send-push');
select is((select convert_from(body, 'utf8')::jsonb ->> 'notification_id'
             from net.http_request_queue where url like '%send-push%' order by id desc limit 1),
  :'id', '... with the notification''s id');
select is((select headers ->> 'x-push-secret'
             from net.http_request_queue where url like '%send-push%' order by id desc limit 1),
  'test-push-secret-not-real', '... and the shared secret');

insert into public.notifications (user_id, kind, ride_id)
  values ('00000000-0000-0000-0000-0000000000f2', 'ride_cancelled', pg_temp.id('ride'));
select is(pg_temp.queued(), 1::bigint, 'Bob has no phone: nothing sent for him');

-- A broken push setting never stops the notification.
select vault.update_secret((select id from vault.secrets where name = 'kab_push_url'), 'not a url');
select lives_ok($$ insert into public.notifications (user_id, kind, ride_id)
                   values ('00000000-0000-0000-0000-0000000000f1', 'trip_ended', pg_temp.id('ride')) $$,
  'a bad push address doesn''t stop the notification');

-- 4. Deleting the account removes the phones ----------------------------------------------------------
update public.profiles set deleted_at = now() where id = '00000000-0000-0000-0000-0000000000f1';
select is((select count(*) from public.device_tokens where user_id = '00000000-0000-0000-0000-0000000000f1'),
  0::bigint, 'a deleted account has no phones left');

select * from finish();
rollback;
