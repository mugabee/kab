# KAB — Project Guide

This guide describes what we are building, the decisions already made, and the rules every contributor follows. Read it before your first change.

**Project owner:** Mugabe Richard

## What KAB is

KAB is **cost-sharing carpooling**, starting with commuters in Kigali. Car owners who would otherwise drive alone offer their empty seats on trips they are already making. Riders whose trip lies along the driver's route join, and **everyone in the car splits the fuel cost**. Drivers save money but **never make a profit** — this is what makes KAB carpooling, not a taxi service.

- **Riders use KAB for free.** They pay their share of the trip cost (the app calls it their **travel cost**) **directly to the driver**, by MoMo, bank transfer or cash, using the payment accounts the driver added. The app shows the amount; the driver confirms it was paid.
- **KAB earns a commission**: the driver owes KAB 10% of what each rider who boarded pays him. KAB collects it once a driver owes 25,000 RWF (decided by Mugabe, 17 Dec 2026; replaces the earlier plan of driver subscriptions).

The original requirements are in `docs/SRS.pdf` (Software Requirements Specification v1.0). Where the SRS and this guide disagree (pricing, payments, income, design), **this guide wins**. We are building a **smaller first version**, listed below. Features outside this list are not built until the project owner agrees.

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
| Backend | Supabase: Postgres + PostGIS, Auth (phone + SMS code, or email + email code; no passwords), Storage, Realtime, Edge Functions |
| Database changes | SQL migration files in `supabase/migrations/`, applied with the Supabase CLI |
| Maps | Google Maps (`google_maps_flutter`) |
| Push | Firebase Cloud Messaging |
| Payments | MTN MoMo Collection API for **collecting drivers' commission only** ("request to pay" from the driver), called only from Supabase Edge Functions. Riders pay drivers directly; the app never holds riders' money. |
| Code hosting | Public GitHub repository (github.com/mugabee/kab) — never commit secrets or real user data |

State management: `flutter_riverpod`. Navigation: `go_router`. Supabase client: `supabase_flutter`. No other large packages without the project owner's agreement.

## First version scope

Phase 1 – Accounts and rides
- Sign-up with a phone (SMS code) or an email (email code); either can be added to the account later, and both open the same account. Drivers must have a checked phone number before applying: confirmed by SMS, or (setting `driver_phone_check` = `admin_call`, while SMS codes can't reach real phones) typed in the application and checked by an admin's call before approval. While SMS is off, sign-in is by email only. Every account gives a phone number at sign-up (`profiles.contact_phone`, not checked by SMS), seen only by its owner and admins. Profile with first name and photo
- Kinyarwanda and English
- Driver mode: upload ID, licence, car details; admin approves
- Driver posts a ride (pickup, destination, time, seats); the app shows the trip cost and each person's share; repeating rides (weekdays)
- Each car records its fuel type (petrol or diesel) and fuel use (litres per 100 km)
- Driver sees, edits and cancels their rides

Phase 2 – Join and live price
- Search by pickup, destination and time: rides whose route passes within ~1 km of the rider's pickup and drop-off, in the right direction, within ±30 min; map and list
- Join a ride; seats left update; each rider gets a 4-digit boarding PIN
- Live travel cost: drops when someone joins; a rider never pays more than the share they were quoted when joining
- Group chat per ride (first names only), with a word filter; report or block a user
- Push notifications: joined, price changed, cancelled

Phase 3 – The trip
- Driver name, photo, car, plate shown to riders; live car location
- Driver starts the trip, boards riders with their PIN, ends the trip; riders who boarded see what they owe; the driver confirms each payment (MoMo or cash); ratings both ways
- SOS button and trip-sharing link; women-only rides
- Simple admin web page

Phase 4 – Free beta (no payments; rides are free)

Phase 5 – Commission: drivers add how riders pay them (MoMo numbers, bank accounts, cash); KAB counts 10% of each boarded rider's share; drivers who owe the collect amount can't post new rides until they pay; admins record payments; then MoMo "request to pay" from the driver (sandbox first)

Not in the first version: passenger routines and voting, polls, wallet, collecting riders' payments in the app, Airtel Money, French.

## iPhone notes

- Platform-specific setup (permissions in `Info.plist`, Google Maps iOS key, push) must be done for **both** `android/` and `ios/` whenever a feature needs it.
- Testing on a personal iPhone works with a free Apple ID (the app expires after 7 days). TestFlight/App Store and iPhone push notifications (APNs key) need the paid Apple Developer Program ($99/year) — needed before the Phase 4 beta.

## Business rules (decided)

All amounts are whole Rwandan francs (RWF), stored as integers. Never use floating point for money. Every number below lives in the `settings` table, editable by admins — never hard-coded in the app.

- **Fuel cost of a ride** = distance (the road route if known, otherwise straight-line distance × road factor) × the car's litres per 100 km ÷ 100 × the pump price for its fuel type. Calculated by the database, never by the app.
- **Each rider's share** = fuel cost ÷ the number of people sharing, **rounded down** to 50 RWF. By default the driver counts as one of the people sharing (`split_mode = all_occupants`); admins can switch to riders only.
- Rounding down guarantees **riders together never pay more than the fuel cost**: the driver never profits. Tests must check this; never change it.
- A rider may reserve several seats (for a child or a friend); **each seat counts as one person sharing**, and the booking owes the per-person share × its seats.
- A driver may choose to **approve each rider**: riders then send a request, which takes no seat; accepting it makes the booking, and the per-seat share is never more than the rider saw when asking.
- When a rider joins, everyone's share drops. A rider **never pays more than the share they were quoted when joining**, even if others cancel or don't show up.
- At the end of a trip, riders who boarded owe their final share; riders who never boarded are no-shows and owe nothing.
- **Commission:** when a trip ends, the driver owes KAB `commission_pct` percent of each boarded rider's final share, **rounded down** to a whole franc, whether or not he marks the payment. Riders who never boarded count for nothing. Calculated by the database, never by the app.
- Once a driver owes `commission_collect_at_rwf` or more, he **can't post new rides** (one-off or repeating) until he pays; rides already posted still go ahead. Payments to KAB are recorded by admins (later collected by MoMo).
- **Payment accounts:** riders see a driver's MoMo numbers and bank accounts only after a trip they boarded and still have to pay. Nobody else sees them.
- Starting values (placeholders until tested with drivers): petrol 2,938 and diesel 2,927 RWF per litre (update when RURA revises prices), 8 L/100 km default, road factor 1.3, 10% commission, collected at 25,000 RWF.
- The commission is income from rides: describe this model to RURA when applying for approval.
- Phone numbers and emails are never shown to other users. Other users see first name, photo, rating, trip counts, a short "about" and ride preferences only (the `public_profiles` view and `person_profile()`). Written rating comments stay private.
- Times are stored as `timestamptz`; display in Africa/Kigali time.
- No paid rides before RURA approval: the Phase 4 beta is free.

## Design (decided)

KAB looks premium and calm: Apple-style typography, the midnight-and-gold palette, and the restraint of high-end ride apps. Apply these rules to every screen.

**Colours** (define once in `app/lib/theme/`; never write colour values in screens):

| Colour | Role | Use |
|---|---|---|
| Midnight `#0E1621` | primary | Dark screens, headers, main buttons, text on light surfaces |
| Gold `#C9A45C` | accent | Logo, prices on dark backgrounds, button text on midnight, one highlight per screen |
| Deep gold `#80652B` | accent text | Prices and links on ivory or white |
| Ivory `#F7F3EA` | surface | Light screens; cards on midnight |
| White `#FFFFFF` | raised card | Cards on ivory |
| Warm grey `#6B6457` | muted text | Times, labels, secondary details on ivory |
| Soft grey `#8E8A80` | muted text (dark) | Secondary text on midnight |
| Night card `#1A2330` | surface (dark) | Inputs and chips on midnight |
| Red `#C62828` | danger | SOS and serious errors only |
| Light red `#F26B6B` | danger text (dark theme) | Error text on midnight and night card |
| Plum `#7A3E6E` | women only | The women-only label only |

- Gold is used sparingly: the logo, prices and one main action per screen. Never large gold areas or gold body text. Text on gold is always midnight.
- Provide a light and a dark theme with the same roles. All text colours above meet WCAG AA contrast.

**Typography**

- iPhone: the system font (San Francisco), which Flutter uses automatically. Never bundle SF Pro or any Apple font file: its licence forbids use outside Apple platforms.
- Android and web: **Inter** (SIL Open Font License), bundled in `app/assets/fonts/`.
- Logo wordmark only: **Playfair Display** (SIL OFL), uppercase, letter spacing about 4.
- Type scale (the only sizes): large title 32/700 (letter spacing −0.6), title 22/600 (−0.3), headline 17/600, body 15/400, caption 13/400, small 12/400; big prices 40/700 (−1).
- Two or three weights only. Respect the phone's text-size setting; layouts must not break at large sizes.

**Layout and behaviour**

- One large title per screen ("Where to?", "Your rides"), with a small grey label above it when useful.
- Generous spacing (multiples of 8; screen margins 16–20). Separate with space and soft cards (radius 14–16), not lines and borders.
- One full-width main button per screen, at the bottom, within thumb reach (radius 14, height about 52).
- The travel cost is the biggest number on ride screens. Always show the car model and the driver's rating.
- Calm wording: "Reserve seat", "Your travel cost", "Pay Jean directly after the ride". Say "travel cost" or "trip cost" to people, not "fuel" (only the car form talks about fuel). No exclamation marks, ads, banners or flashing promotions.
- One outline icon style, never mixed with filled icons.
- Take principles from Apple and premium ride apps, never their exact screens, logos or brand assets.

## Reusing open-source code

We strengthen KAB with code from existing open-source projects, but only this way:

1. **Check the licence first.** Only code with a licence file allowing reuse: MIT, BSD or Apache 2.0. Never code with no licence, "all rights reserved", "portfolio only", GPL or AGPL.
2. **Keep the credit.** Add every project used to `THIRD_PARTY_NOTICES.md` (name, link, licence, copyright line, which KAB files use it) and keep copyright headers in copied files.
3. **Adapt, don't paste.** Rewrite borrowed code to fit our structure (Riverpod, go_router, our theme). Money, bookings and permissions always go through our database functions.
4. **Test before committing**, like any other code.

| Source | Licence | Use it for | When |
|---|---|---|---|
| [MOTIS ridesharing-flutter](https://github.com/motis-project/ridesharing-flutter) | MIT | Ideas for ride search, ride details, chat, reviews screens | Phases 2–3 |
| [GoRide](https://github.com/samarthpathak62-cmyk/GoRide) | **None: no LICENSE file (checked 15 Dec 2026)** | **Not usable** under rule 1. Use only if a licence file is added; otherwise build live location and trip steps ourselves | — |
| OSRM or Valhalla routing | BSD / MIT | Real road routes and distances, for more accurate fuel costs | After the beta |
| [Uber H3](https://github.com/uber/h3) | Apache 2.0 | Grouping riders by area; spotting areas short of drivers | With many users |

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
