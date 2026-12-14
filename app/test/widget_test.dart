import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/features/home/home_screen.dart';
import 'package:kab/l10n/language.dart';

import 'fakes.dart';

void main() {
  // The real check talks to the server; in tests we pretend the answer.
  Widget homeWith({required bool reachable}) => ProviderScope(
        overrides: fakeServer(
          FakeAuthRepository(signedIn: true),
          FakeProfileRepository(firstName: 'Bob'),
          reachable: reachable,
        ),
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: appSupportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          home: const HomeScreen(),
        ),
      );

  testWidgets('home screen shows the app name', (tester) async {
    await tester.pumpWidget(homeWith(reachable: true));
    expect(find.text('KAB'), findsOneWidget);
  });

  testWidgets('home screen shows when the server is reachable', (tester) async {
    await tester.pumpWidget(homeWith(reachable: true));
    await tester.pumpAndSettle();
    expect(find.text('Server: connected ✓'), findsOneWidget);
  });

  testWidgets('home screen shows when the server is not reachable', (tester) async {
    await tester.pumpWidget(homeWith(reachable: false));
    await tester.pumpAndSettle();
    expect(find.text('Server: not reachable ✗'), findsOneWidget);
  });
}
