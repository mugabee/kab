# KAB — Project Guide

This guide describes what we are building, the decisions already made, and the rules every contributor follows. Read it before your first change.

**Project owner:** Mugabe Richard

## What KAB is

KAB is a shared-ride app for commuters in Kigali, Rwanda. Drivers post rides with free seats. Riders search, join a ride, and split the fare. The price per seat drops as more riders join. Everything happens inside the app.

The full requirements are in `docs/SRS.pdf` (Software Requirements Specification v1.0). We are building a **smaller first version** of it, listed below. Features outside this list are not built until the project owner agrees.

## How we work

- Work in **small steps**: one feature at a time, testable on a phone (or emulator/simulator) the same day.
- **Plan before coding.** For any feature, write the plan in plain words and get it agreed first.
- **Explain what changed** in each pull request or commit, in plain language, and why.
- When something fails, find and explain the cause before fixing it.
- Prefer simple, readable code over clever code. Add short comments where the logic is not obvious.

## Tech stack (decided)

| Part | Choice |
|---|---|
| Mobile app | Flutter for Android and iPhone (one codebase), one app with rider mode and driver mode, in `app/`. Android is the main test device; check every feature on iPhone too before committing. |
| Backend | Supabase: Postgres + PostGIS, Auth (phone + SMS code), Storage, Realtime, Edge Functions |
| Database changes | SQL migration files in `supabase/migrations/`, applied with the Supabase CLI |
| Maps | Google Maps (`google_maps_flutter`) |
| Push | Firebase Cloud Messaging |
| Payments (Phase 5 only) | MTN MoMo API, called only from a Supabase Edge Function |
| Code hosting | Public GitHub repository (github.com/mugabee/kab) — never commit secrets or real user data |

State management: `flutter_riverpod`. Navigation: `go_router`. Supabase client: `supabase_flutter`. No other large packages without the project owner's agreement.

## First version scope

Phase 1 – Accounts and rides
- Phone sign-up with SMS code; profile with first name and photo
- Kinyarwanda and English
- Driver mode: upload ID, licence, car details; admin approves
- Driver posts a ride (pickup, destination, time, seats, trip fare); repeating rides (weekdays)
- Driver sees, edits and cancels their rides

Phase 2 – Join and live price
- Search by pickup, destination and time (within ~1 km and ±20 min), map and list
- Join a ride; seats left update
- Live price per seat; drops when someone joins; never goes up; locks 15 min before departure
- Group chat per ride (first names only); report a user
- Push notifications: joined, price changed, cancelled

Phase 3 – The trip
- Driver name, photo, car, plate shown to riders; live car location
- Boarding PIN; driver starts and ends trip; ratings both ways
- SOS button and trip-sharing link; women-only rides
- Simple admin web page

Phase 4 – Free beta (no payments; rides are free)

Phase 5 – Payments: MoMo "request to pay" at price lock, in the sandbox, with a ledger

Not in the first version: passenger routines and voting, polls, wallet, Airtel Money, automated payouts, French.

## iPhone notes

- Platform-specific setup (permissions in `Info.plist`, Google Maps iOS key, push) must be done for **both** `android/` and `ios/` whenever a feature needs it.
- Testing on a personal iPhone works with a free Apple ID (the app expires after 7 days). TestFlight/App Store and iPhone push notifications (APNs key) need the paid Apple Developer Program ($99/year) — needed before the Phase 4 beta.

## Business rules (decided)

- **Money is in Rwandan francs (RWF), stored as whole integers.** Never use floating point for money.
- **Pricing:** the driver sets a **trip fare** for the whole car, suggested by `suggest_trip_fare()` and adjustable only within the limits in the `settings` table. **Price per seat = max(minimum per seat, trip fare ÷ number of riders), rounded up to the nearest 50 RWF.**
- A rider's price can only go down after joining, never up. It locks 15 minutes before departure (`settings.price_lock_minutes`).
- All prices and fees live in the `settings` table, editable by admins, never hard-coded in the app.
- Phone numbers are never shown to other users. Other users see first name and photo only (use the `public_profiles` view).
- Times are stored as `timestamptz`; display in Africa/Kigali time.

## Rules for code

1. **Security first.** Every table has row-level security (RLS) enabled with explicit policies. After adding a table, list its policies in the pull request so they can be reviewed.
2. **The server decides money and permissions.** Prices, approvals and payments are calculated in the database or Edge Functions, never trusted from the app.
3. **Admin actions go through database functions** that check `is_admin()` (see `approve_driver`, `set_user_suspended`).
4. **No secrets in the app or in Git.** API keys for MoMo, SMS and maps go in Supabase secrets or a local `.env` that is in `.gitignore`. The Supabase anon key is fine in the app; the service role key never is.
5. **Database changes only through new migration files.** Never edit a migration that has already been applied; add a new one.
6. **Tests for anything involving money or prices** (`supabase/tests/`), plus widget tests for important screens.
7. **One feature per commit**, with a clear message. Never leave the app broken at the end of a work session.
8. Ask the project owner before deleting files, changing the database structure in a way that loses data, or adding a new dependency.

## Project layout

```
app/                    Flutter app (Android + iPhone)
supabase/migrations/    Database changes, applied in order
supabase/seed.sql       Default settings and test data for local development
supabase/tests/         Database tests
docs/                   SRS and this guide
```

## Useful commands

- `supabase start` — run Supabase locally (needs Docker)
- `supabase db reset` — rebuild the local database from migrations + seed
- `supabase test db` — run the database tests
- `supabase db push` — apply new migrations to the online project
- `cd app && flutter run` — run the app on the connected phone, emulator or simulator
- `cd app && flutter test` — run app tests
