import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'features/notifications/push_service.dart';
import 'l10n/language.dart';
import 'router.dart';
import 'theme/kab_theme.dart';

class KabApp extends ConsumerWidget {
  const KabApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(pushStarterProvider); // phone notifications (does nothing without Firebase)
    return MaterialApp.router(
      title: 'KAB',
      debugShowCheckedModeBanner: false,
      // Light or dark follows the phone's setting.
      theme: KabTheme.light(),
      darkTheme: KabTheme.dark(),
      themeMode: ThemeMode.system,
      locale: Locale(ref.watch(appLanguageProvider)),
      supportedLocales: appSupportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
