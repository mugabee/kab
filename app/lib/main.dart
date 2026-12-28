import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'features/about/about_screen.dart';
import 'config/supabase_config.dart';
import 'features/crash/crash_reports.dart';
import 'features/notifications/push_service.dart';

Future<void> main() async {
  // Needed before using plugins (Supabase stores the sign-in session on the phone).
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );

  // Phone notifications (only in builds with the Firebase settings).
  await initFirebase();
  await startCrashReports();

  registerKabLicenses();

  // ProviderScope makes Riverpod providers available to the whole app.
  runApp(const ProviderScope(observers: [CrashObserver()], child: KabApp()));
}
