-- Tidy grants left from Supabase's defaults (no behaviour change).
--
-- ratings, ride_locations, sos_alerts and trip_shares are written only by security
-- definer functions, but still carried the default grants: insert, update, delete and
-- truncate for signed-out (anon) and signed-in users. Row-level security already
-- blocked those writes, but TRUNCATE ignores row-level security, so the grants go.
-- Signed-in users keep SELECT where a policy lets them read.
-- payout_accounts keeps insert/update/delete (drivers manage their own, under RLS)
-- but loses truncate, trigger and references.

revoke all on public.ratings, public.ride_locations, public.sos_alerts, public.trip_shares from anon, authenticated;
grant select on public.ratings, public.ride_locations, public.sos_alerts to authenticated;

revoke truncate, trigger, references on public.payout_accounts from authenticated;
