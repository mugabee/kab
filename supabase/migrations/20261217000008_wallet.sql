-- Wallet: one place to see money, without KAB ever holding any.
--
-- Riders pay drivers directly (MoMo, bank, cash) and drivers pay KAB its commission;
-- these functions only add up what the trips already recorded. Read-only, for the
-- signed-in user's own trips. Months are Kigali months.

-- Rider: trips they boarded that had a travel cost, paid or still to pay.
create function public.my_payments()
returns table (booking_id uuid, ride_id uuid, departure_at timestamptz, pickup_label text,
               dropoff_label text, driver_first_name text, seats smallint, amount_rwf integer,
               paid_method text, paid_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select b.id, r.id, r.departure_at, r.pickup_label, r.dropoff_label, p.first_name,
         b.seats, b.final_share_rwf, b.paid_method, b.paid_at
  from public.bookings b
  join public.rides r on r.id = b.ride_id
  join public.profiles p on p.id = r.driver_id
  where b.rider_id = auth.uid()
    and b.boarded_at is not null
    and coalesce(b.final_share_rwf, 0) > 0
  order by r.departure_at desc
  limit 100;
$$;

-- Driver: each finished trip with riders on board: what riders owed him, what he
-- marked as received, and KAB's commission on it.
create function public.my_earnings()
returns table (ride_id uuid, departure_at timestamptz, pickup_label text, dropoff_label text,
               seats_boarded integer, due_rwf integer, received_rwf integer, commission_rwf integer)
language sql
stable
security definer
set search_path = ''
as $$
  select r.id, r.departure_at, r.pickup_label, r.dropoff_label,
         sum(b.seats)::integer,
         coalesce(sum(b.final_share_rwf), 0)::integer,
         coalesce(sum(b.final_share_rwf) filter (where b.paid_at is not null), 0)::integer,
         coalesce((select sum(c.amount_rwf) from public.commission_charges c where c.ride_id = r.id), 0)::integer
  from public.rides r
  join public.bookings b on b.ride_id = r.id and b.boarded_at is not null
  where r.driver_id = auth.uid() and r.status = 'completed'
  group by r.id
  order by r.departure_at desc
  limit 100;
$$;

-- Driver: the payments he made to KAB.
create function public.my_commission_payments()
returns table (paid_at timestamptz, amount_rwf integer, method text)
language sql
stable
security definer
set search_path = ''
as $$
  select p.created_at, p.amount_rwf, p.method
  from public.commission_payments p
  where p.driver_id = auth.uid()
  order by p.created_at desc
  limit 100;
$$;

-- The totals at the top of the wallet.
create function public.wallet_summary()
returns table (owe_now_rwf integer, paid_this_month_rwf integer,
               received_this_month_rwf integer, still_due_from_riders_rwf integer,
               commission_owed_rwf integer)
language sql
stable
security definer
set search_path = ''
as $$
  with month_start as (
    select (date_trunc('month', now() at time zone 'Africa/Kigali')) at time zone 'Africa/Kigali' as t
  ), mine as (
    select b.final_share_rwf as amount, b.paid_at
    from public.bookings b
    where b.rider_id = auth.uid() and b.boarded_at is not null and coalesce(b.final_share_rwf, 0) > 0
  ), theirs as (
    select b.final_share_rwf as amount, b.paid_at
    from public.bookings b
    join public.rides r on r.id = b.ride_id
    where r.driver_id = auth.uid() and r.status = 'completed'
      and b.boarded_at is not null and coalesce(b.final_share_rwf, 0) > 0
  )
  select
    coalesce((select sum(amount) from mine where paid_at is null), 0)::integer,
    coalesce((select sum(amount) from mine, month_start where paid_at >= month_start.t), 0)::integer,
    coalesce((select sum(amount) from theirs, month_start where paid_at >= month_start.t), 0)::integer,
    coalesce((select sum(amount) from theirs where paid_at is null), 0)::integer,
    case when exists (select 1 from public.drivers d where d.user_id = auth.uid())
         then public.commission_owed(auth.uid()) else 0 end;
$$;

revoke execute on function public.my_payments() from public, anon;
revoke execute on function public.my_earnings() from public, anon;
revoke execute on function public.my_commission_payments() from public, anon;
revoke execute on function public.wallet_summary() from public, anon;
grant execute on function public.my_payments() to authenticated;
grant execute on function public.my_earnings() to authenticated;
grant execute on function public.my_commission_payments() to authenticated;
grant execute on function public.wallet_summary() to authenticated;
