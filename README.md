# KAB

**Shared rides for Kigali commuters.** Drivers post rides with free seats, riders join and split the fare, and the price per seat drops as more people join.

Created and maintained by **Mugabe Richard**.

| | |
|---|---|
| Platforms | Android and iPhone (Flutter) |
| Backend | Supabase (Postgres + PostGIS, Auth, Storage, Realtime, Edge Functions) |
| Languages | Kinyarwanda and English |
| Status | Phase 1 – accounts and rides (in development) |

## Team

| Name | Role | GitHub |
|---|---|---|
| Mugabe Richard | Project owner, lead developer | [@mugabee](https://github.com/mugabee) |
| _Open_ | Tester (part-time) | |
| _Open_ | _Add new collaborators here_ | |

Want to help? Read [CONTRIBUTING.md](CONTRIBUTING.md) and the [Project Guide](docs/PROJECT_GUIDE.md).

## Repository layout

```
app/                    Flutter app (Android + iPhone)
supabase/migrations/    Database: profiles, drivers, vehicles, rides, repeating rides,
                        settings, pricing, security rules (RLS), file storage
supabase/tests/         82 automated database checks (pricing and security)
supabase/seed.sql       Local development data
docs/PROJECT_GUIDE.md   Scope, decisions and coding rules — read this first
docs/SRS.pdf            Full requirements specification (v1.0)
docs/TRANSLATIONS.md    Every app text in Kinyarwanda and English, for review
docs/XCODE.md           Opening and running the iPhone app in Xcode
docs/MAPS.md            Getting a Google Maps key and where to put it
```

## Roadmap

1. **Phase 1 – Accounts and rides:** phone sign-in, profiles, driver approval, posting and repeating rides
2. **Phase 2 – Join and live price:** search, join, live seat price, group chat, push notifications
3. **Phase 3 – The trip:** live car location, boarding PIN, ratings, SOS, women-only rides, admin page
4. **Phase 4 – Free beta**
5. **Phase 5 – Payments:** MTN MoMo in the sandbox

---

## Getting started

### 1. Install the tools

| Tool | What it's for | Where to get it |
|---|---|---|
| Git | Version control | git-scm.com |
| Flutter SDK | Building the app | docs.flutter.dev/get-started/install |
| Android Studio | Android SDK and emulator | developer.android.com/studio |
| Xcode | iPhone SDK and simulator (Mac only) | Mac App Store |
| CocoaPods | iPhone packages used by Flutter plugins | `brew install cocoapods` |
| Docker Desktop | Running Supabase locally | docker.com/products/docker-desktop |
| Supabase CLI | Managing the database | supabase.com/docs/guides/cli |

Run `flutter doctor` and fix anything marked ✗ (Chrome can be ignored).

- **Android:** use the emulator from Android Studio, or a phone with **Developer options → USB debugging** turned on.
- **iPhone:** after installing Xcode, open it once, then run `sudo xcodebuild -runFirstLaunch`. Use the simulator, or connect an iPhone, tap **Trust**, and turn on **Settings → Privacy & Security → Developer Mode**.

### 2. Run the database locally

Start Docker Desktop, then:

```bash
supabase start       # first run downloads a few GB; settings are in supabase/config.jsonc
supabase db reset    # builds the database from the migrations
supabase test db     # runs the 38 checks — all should say "ok"
```

`supabase start` prints a **Studio URL** (usually http://localhost:54323) where you can browse the tables.

### 3. Fill in the app's server settings

The app reads the Supabase address and key from `app/lib/config/env.dart`. That file is **not in Git** (it differs per computer), so create it once:

```bash
cp app/lib/config/env.example.dart app/lib/config/env.dart
supabase status      # shows API_URL and PUBLISHABLE_KEY
```

Open `app/lib/config/env.dart` and paste `API_URL` into `supabaseUrl` and `PUBLISHABLE_KEY` into `supabasePublishableKey`. Keep `127.0.0.1` in the address: the app switches to `10.0.2.2` automatically on the Android emulator. Only the publishable key goes in the app — never the secret key.

### 4. Run the app

```bash
cd app
flutter run          # opens on the running emulator, simulator or connected phone
```

In debug builds the home screen shows **"Server: connected ✓"** when the app can reach Supabase (tap it to check again). If it says **"not reachable ✗"**, check that Docker and `supabase start` are running.

### Making yourself admin

After signing up in the app for the first time, open Supabase Studio → SQL editor and run (with your phone number):

```sql
update public.profiles set is_admin = true
where id = (select id from auth.users where phone = '2507XXXXXXXX');
```

## Key decisions

See the [Project Guide](docs/PROJECT_GUIDE.md) for the full list.

- **Pricing:** the driver sets one fare for the whole trip, suggested by the system and adjustable within ±20% by default. Each rider pays the fare divided by the number of riders, never below 500 RWF, rounded up to the next 50 RWF. All numbers live in the `settings` table and can be changed by an admin.
- **Suggested fare:** 1,000 RWF base + 400 RWF per km (straight-line distance × 1.3). Placeholder numbers, to be set after talking to drivers.
- **Repeating rides:** a driver creates a series (e.g. weekdays at 7:30); `generate_series_rides()` creates the rides for the next 7 days and runs daily.

## Accounts needed later

- **Supabase** online project – end of Phase 1
- **MTN MoMo developer portal** (sandbox) – Phase 5
- **Google Play Console** ($25 once) – before the Phase 4 beta
- **Apple Developer Program** ($99/year) – TestFlight, App Store and iPhone push, before the Phase 4 beta

## Going online

```bash
supabase link --project-ref <your-project-ref>
supabase db push
```

Before real users sign up (Phase 4), check with NCSA whether storing data in the chosen Supabase region needs permission.

Online data is saved in an encrypted file every day: see `docs/BACKUPS.md`.

## License

© Mugabe Richard. All rights reserved. The code is visible publicly, but it may not be copied, modified or used without written permission.
