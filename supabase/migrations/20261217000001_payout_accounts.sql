-- KAB — how riders pay their driver: the driver's MoMo numbers and bank accounts, and whether he
-- accepts cash. Riders pay the driver directly; the app never holds their money.
--
-- Who sees what:
--   * the driver: reads, adds, changes and deletes his own accounts;
--   * a rider: sees them only through trip_payment_options(), for a trip that has ended, that the
--     rider boarded, and that the rider still has to pay;
--   * nobody else (other riders, other drivers, the public).

-- 1. The accounts ------------------------------------------------------------------------------------
create type public.payout_kind as enum ('momo', 'bank');

create table public.payout_accounts (
  id              uuid primary key default gen_random_uuid(),
  driver_id       uuid not null default auth.uid() references public.drivers (user_id) on delete cascade,
  kind            public.payout_kind not null,
  -- The bank's name; empty for mobile money.
  bank_name       text check (bank_name is null or char_length(btrim(bank_name)) between 2 and 60),
  -- The name the account is registered in, so the rider can check before sending.
  account_name    text not null check (char_length(btrim(account_name)) between 2 and 80),
  -- MoMo: a Rwandan mobile number written 07XXXXXXXX. Bank: letters, digits and dashes, no spaces.
  account_number  text not null,
  created_at      timestamptz not null default now(),
  constraint payout_momo_number check (kind <> 'momo' or account_number ~ '^07[2389][0-9]{7}$'),
  constraint payout_bank_number check (kind <> 'bank' or account_number ~ '^[0-9A-Za-z-]{5,34}$'),
  constraint payout_bank_name check ((kind = 'bank') = (bank_name is not null)),
  unique (driver_id, kind, account_number)
);
create index payout_accounts_driver on public.payout_accounts (driver_id);

alter table public.payout_accounts enable row level security;

create policy "Drivers read their own payment accounts" on public.payout_accounts
  for select to authenticated using (driver_id = auth.uid());
-- At most 5 accounts each.
create policy "Drivers add their own payment accounts" on public.payout_accounts
  for insert to authenticated
  with check (driver_id = auth.uid()
              and exists (select 1 from public.drivers d where d.user_id = auth.uid())
              and (select count(*) from public.payout_accounts a where a.driver_id = auth.uid()) < 5);
create policy "Drivers change their own payment accounts" on public.payout_accounts
  for update to authenticated using (driver_id = auth.uid()) with check (driver_id = auth.uid());
create policy "Drivers delete their own payment accounts" on public.payout_accounts
  for delete to authenticated using (driver_id = auth.uid());

revoke all on public.payout_accounts from anon;
grant select, insert, update, delete on public.payout_accounts to authenticated;

-- 2. Cash -------------------------------------------------------------------------------------------
alter table public.drivers add column accepts_cash boolean not null default true;

-- Drivers can't update their drivers row directly (status, review), so cash goes through here.
create function public.set_accepts_cash(accepts boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.drivers set accepts_cash = accepts where user_id = auth.uid();
  if not found then
    raise exception 'Only drivers can do this' using errcode = 'insufficient_privilege';
  end if;
end;
$$;

create function public.my_accepts_cash()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select accepts_cash from public.drivers where user_id = auth.uid();
$$;

-- 3. What a rider sees after the trip ------------------------------------------------------------------
-- One row per way to pay; cash is a row with kind 'cash' and no number. Empty when there is nothing
-- to pay: the trip hasn't ended, the rider didn't board, already paid, or the free beta.
create function public.trip_payment_options(booking uuid)
returns table (kind text, bank_name text, account_name text, account_number text)
language sql
stable
security definer
set search_path = ''
as $$
  with b as (
    select r.driver_id
      from public.bookings b
      join public.rides r on r.id = b.ride_id
     where b.id = booking
       and b.rider_id = auth.uid()
       and b.status = 'booked'
       and r.status = 'completed'
       and b.boarded_at is not null
       and b.paid_at is null
       and coalesce(b.final_share_rwf, 0) > 0
  )
  select o.kind, o.bank_name, o.account_name, o.account_number
    from (
      select a.kind::text as kind, a.bank_name, a.account_name, a.account_number, a.created_at
        from b join public.payout_accounts a on a.driver_id = b.driver_id
      union all
      select 'cash', null, null, null, null
        from b join public.drivers d on d.user_id = b.driver_id
       where d.accepts_cash
    ) o
   -- MoMo first, then bank, then cash; oldest account first.
   order by case o.kind when 'momo' then 1 when 'bank' then 2 else 3 end, o.created_at;
$$;

-- 4. The driver can mark a bank transfer too ------------------------------------------------------------
alter table public.bookings drop constraint bookings_paid_method_check;
alter table public.bookings add constraint bookings_paid_method_check
  check (paid_method in ('momo', 'bank', 'cash'));

create or replace function public.confirm_payment(booking uuid, method text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.bookings;
  r public.rides;
begin
  select * into b from public.bookings where id = booking for update;
  if b.id is null then
    raise exception 'Booking not found' using errcode = 'no_data_found';
  end if;
  r := public.my_ride_for_update(b.ride_id);
  if r.status <> 'completed' or b.boarded_at is null or coalesce(b.final_share_rwf, 0) = 0 then
    raise exception 'Nothing to pay for this booking' using errcode = 'check_violation';
  end if;
  if method is null or method not in ('momo', 'bank', 'cash') then
    raise exception 'Payment must be momo, bank or cash' using errcode = 'check_violation';
  end if;
  update public.bookings set paid_method = method, paid_at = now() where id = b.id;
end;
$$;

revoke execute on function public.set_accepts_cash(boolean) from public, anon;
revoke execute on function public.my_accepts_cash() from public, anon;
revoke execute on function public.trip_payment_options(uuid) from public, anon;
grant execute on function public.set_accepts_cash(boolean) to authenticated;
grant execute on function public.my_accepts_cash() to authenticated;
grant execute on function public.trip_payment_options(uuid) to authenticated;
