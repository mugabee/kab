# Third-party notices

KAB includes or adapts code from the open-source projects below. Their licences require us to keep these notices.

When you add code from another project, add an entry here: project name, link, licence, copyright line, and which KAB files use it. Only MIT, BSD or Apache 2.0 code may be used; fonts may also use the SIL Open Font License (see `docs/PROJECT_GUIDE.md`, "Reusing open-source code").

| Project | Link | Licence | Copyright | Used in |
|---|---|---|---|---|
| Inter (font) | https://github.com/rsms/inter | SIL Open Font License 1.1 | Copyright (c) 2016 The Inter Project Authors | `app/assets/fonts/Inter-*.ttf` (licence: `app/assets/fonts/Inter-OFL.txt`) |
| Playfair Display (font) | https://github.com/google/fonts/tree/main/ofl/playfairdisplay | SIL Open Font License 1.1 | Copyright 2017 The Playfair Display Project Authors | `app/assets/fonts/PlayfairDisplay.ttf` (licence: `app/assets/fonts/PlayfairDisplay-OFL.txt`) |
| MOTIS ridesharing-flutter (ideas, rewritten) | https://github.com/motis-project/ridesharing-flutter | MIT | Copyright (c) 2023 MOTIS-Mitfahr-App | `app/lib/features/trips/ride_widgets.dart` (seat indicator), layout ideas for `ride_results_screen.dart` and `ride_details_screen.dart`; the idea of a messages table and a reports table with set reasons (`supabase/migrations/20261216000004_chat_reports.sql`), chat bubbles and report form (`app/lib/features/chat/`, `app/lib/features/safety/`); about and help page (`app/lib/features/about/`); profile features and profile page (`app/lib/features/profile/preferences.dart`, `person_screen.dart`, `supabase/migrations/20261217000003_profile_preferences.sql`); search sorting and filters (`app/lib/features/trips/results_filter.dart`); editing a repeating ride (`supabase/migrations/20261217000004_edit_series.sql`, `app/lib/features/rides/my_rides_screen.dart`); reserving several seats (`supabase/migrations/20261217000005_multi_seat.sql`, `app/lib/features/trips/ride_details_screen.dart`); ride requests the driver accepts (`supabase/migrations/20261217000006_rider_approval.sql`) |
