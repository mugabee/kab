-- KAB — how KAB earns: a commission on what riders pay their drivers (replaces the planned
-- driver subscription). Decided by Mugabe on 17 Dec 2026.
--
-- * For every rider who boarded (PIN) and owes a share when the trip ends, the driver owes KAB
--   commission_pct (10) percent of that share, rounded down to a whole franc.
-- * It is counted when the trip ends, whether or not the driver marks the payment.
-- * Once a driver owes commission_collect_at_rwf (25,000 RWF) or more, he can't post new rides
--   (one-off or repeating) until he pays; rides already posted still go ahead.
-- * During the free beta riders owe nothing, so nothing is counted.
-- * Payments to KAB are recorded by an admin for now; MoMo "request to pay" comes later.

-- 1. Settings ------------------------------------------------------------------------------------------
alter table public.settings
  add column commission_collect_at_rwf integer not null default 25000
    check (commission_collect_at_rwf >= 0);
comment on column public.settings.commission_pct is
  'Percent of each boarded rider''s share that the driver owes KAB (whole number).';
comment on column public.settings.commission_collect_at_rwf is
  'A driver who owes KAB this much or more cannot post new rides until he pays. 0 = never block.';

-- 2. What drivers owe, and what they paid ------------------------------------------------------------
create table public.commission_charges (
  id          uuid primary key default gen_random_uuid(),
  driver_id   uuid not null references public.profiles (id) on delete cascade,
  booking_id  uuid not null unique references public.bookings (id) on delete cascade,
  ride_id     uuid not null references public.rides (id) on delete cascade,
  share_rwf   integer not null check (share_rwf > 0),
  pct         integer not null check (pct between 0 and 100),
  amount_rwf  integer not null check (amount_rwf > 0),
  created_at  timestamptz not null default now()
);
create index on public.commission_charges (driver_id);

create table public.commission_payments (
  id           uuid primary key default gen_random_uuid(),
  driver_id    uuid not null references public.profiles (id) on delete cascade,
  amount_rwf   integer not null check (amount_rwf > 0),
  method       text not null check (method in ('momo', 'bank', 'cash')),
  note         text check (note is null or char_length(note) <= 200),
  recorded_by  uuid references public.profiles (id),
  created_at   timestamptz not null default now()
);
create index on public.commission_payments (driver_id);

-- Drivers read their own rows, admins read all. Nobody writes directly: only the functions below.
alter table public.commission_charges enable row level security;
alter table public.commission_payments enable row level security;
create policy "Drivers and admins read commission charges" on public.commission_charges
  for select to authenticated using (driver_id = auth.uid() or public.is_admin());
create policy "Drivers and admins read commission payments" on public.commission_payments
  for select to authenticated using (driver_id = auth.uid() or public.is_admin());
revoke all on public.commission_charges, public.commission_payments from anon, authenticated;
grant select on public.commission_charges, public.commission_payments to authenticated;

-- What a driver owes KAB right now.
create function public.commission_owed(driver uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select (coalesce((select sum(amount_rwf) from public.commission_charges where driver_id = driver), 0)
        - coalesce((select sum(amount_rwf) from public.commission_payments where driver_id = driver), 0))::integer;
$$;
revoke execute on function public.commission_owed(uuid) from public, anon, authenticated;

-- 3. Counting it when the trip ends --------------------------------------------------------------------
-- end_ride() sets each boarded rider's final share; this adds the charge at that moment.
alter type public.notification_kind add value 'commission_due';

create function public.add_commission_charge()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.rides;
  pct integer;
  collect_at integer;
  amount integer;
  before_owed integer;
begin
  select * into r from public.rides where id = new.ride_id;
  select s.commission_pct, s.commission_collect_at_rwf into pct, collect_at from public.settings s;
  amount := (new.final_share_rwf * coalesce(pct, 0)) / 100;   -- integer division: rounded down
  if amount <= 0 then
    return new;
  end if;
  before_owed := public.commission_owed(r.driver_id);
  insert into public.commission_charges (driver_id, booking_id, ride_id, share_rwf, pct, amount_rwf)
    values (r.driver_id, new.id, r.id, new.final_share_rwf, pct, amount)
    on conflict (booking_id) do nothing;
  -- Tell the driver once, when this trip takes him to the amount KAB collects.
  if found and collect_at > 0 and before_owed < collect_at and before_owed + amount >= collect_at then
    insert into public.notifications (user_id, kind, ride_id, amount_rwf)
      values (r.driver_id, 'commission_due', r.id, before_owed + amount);
  end if;
  return new;
end;
$$;
revoke execute on function public.add_commission_charge() from public, anon, authenticated;

create trigger bookings_add_commission_charge
  after update of final_share_rwf on public.bookings
  for each row
  when (new.final_share_rwf > 0 and old.final_share_rwf is null and new.boarded_at is not null)
  execute function public.add_commission_charge();

-- 4. Blocking new rides ------------------------------------------------------------------------------
-- Error KB001 lets the app show "You owe KAB … RWF" instead of a general error.
create function public.check_commission_paid()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  collect_at integer;
  owed integer;
begin
  select s.commission_collect_at_rwf into collect_at from public.settings s;
  if collect_at > 0 then
    owed := public.commission_owed(new.driver_id);
    if owed >= collect_at then
      raise exception 'You owe KAB % RWF. Pay it to post new rides.', owed
        using errcode = 'KB001', detail = owed::text;
    end if;
  end if;
  return new;
end;
$$;
revoke execute on function public.check_commission_paid() from public, anon, authenticated;

create trigger rides_check_commission_paid
  before insert on public.rides
  for each row execute function public.check_commission_paid();
create trigger ride_series_check_commission_paid
  before insert on public.ride_series
  for each row execute function public.check_commission_paid();

-- 5. What the driver sees ------------------------------------------------------------------------------
create function public.my_commission()
returns table (owed_rwf integer, collect_at_rwf integer, pct integer, blocked boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select o.owed, s.commission_collect_at_rwf, s.commission_pct,
         s.commission_collect_at_rwf > 0 and o.owed >= s.commission_collect_at_rwf
    from public.settings s, (select public.commission_owed(auth.uid()) as owed) o
   where exists (select 1 from public.drivers d where d.user_id = auth.uid());
$$;

-- 6. Admins: who owes what, and recording a payment ------------------------------------------------------
create function public.commission_balances()
returns table (driver_id uuid, first_name text, owed_rwf integer, charged_rwf integer, paid_rwf integer,
               last_charge_at timestamptz, blocked boolean)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'Admins only' using errcode = 'insufficient_privilege';
  end if;
  return query
  with c as (select cc.driver_id, sum(cc.amount_rwf)::integer as charged, max(cc.created_at) as last_at
               from public.commission_charges cc group by cc.driver_id),
       p as (select cp.driver_id, sum(cp.amount_rwf)::integer as paid
               from public.commission_payments cp group by cp.driver_id)
  select c.driver_id, pr.first_name, c.charged - coalesce(p.paid, 0), c.charged, coalesce(p.paid, 0), c.last_at,
         s.commission_collect_at_rwf > 0 and c.charged - coalesce(p.paid, 0) >= s.commission_collect_at_rwf
    from c
    join public.profiles pr on pr.id = c.driver_id
    left join p on p.driver_id = c.driver_id
    cross join public.settings s
   where c.charged - coalesce(p.paid, 0) > 0
   order by c.charged - coalesce(p.paid, 0) desc, pr.first_name;
end;
$$;

create function public.record_commission_payment(driver uuid, amount integer, method text, note text default null)
returns integer   -- what the driver still owes afterwards
language plpgsql
security definer
set search_path = ''
as $$
declare
  owed integer;
begin
  if not public.is_admin() then
    raise exception 'Admins only' using errcode = 'insufficient_privilege';
  end if;
  -- One payment at a time per driver, so two admins can't record the same money twice.
  perform 1 from public.drivers where user_id = driver for update;
  if not found then
    raise exception 'Driver not found' using errcode = 'no_data_found';
  end if;
  owed := public.commission_owed(driver);
  if amount is null or amount <= 0 or amount > owed then
    raise exception 'The amount must be between 1 and % RWF', owed using errcode = 'check_violation';
  end if;
  insert into public.commission_payments (driver_id, amount_rwf, method, note, recorded_by)
    values (driver, amount, method, nullif(btrim(note), ''), auth.uid());
  return owed - amount;
end;
$$;

revoke execute on function public.my_commission() from public, anon;
revoke execute on function public.commission_balances() from public, anon;
revoke execute on function public.record_commission_payment(uuid, integer, text, text) from public, anon;
grant execute on function public.my_commission() to authenticated;
grant execute on function public.commission_balances() to authenticated;
grant execute on function public.record_commission_payment(uuid, integer, text, text) to authenticated;
