import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';

import 'fakes.dart';

void main() {
  Future<void> start(WidgetTester tester, {required bool signedIn, String language = 'en'}) async {
    final container = ProviderContainer(
      overrides: fakeServer(FakeAuthRepository(signedIn: signedIn), FakeProfileRepository(firstName: 'Aline'),
          signedOutLanguage: language),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    if (find.byKey(Key(key)).evaluate().isEmpty) {
      await tester.scrollUntilVisible(find.byKey(Key(key)), 200, scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('before signing in, the terms and privacy policy can be read', (tester) async {
    await start(tester, signedIn: false);
    expect(find.textContaining('you agree to KAB'), findsOneWidget);
    await tap(tester, 'sign-in-terms');
    expect(find.text('Terms of use'), findsOneWidget);
    expect(find.text('Sharing the cost, never a profit'), findsOneWidget, reason: 'a heading');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, 'sign-in-privacy');
    expect(find.text('Privacy policy'), findsOneWidget);
    expect(find.text('What we collect'), findsOneWidget);
    expect(find.textContaining('# KAB'), findsNothing, reason: 'no raw Markdown');
    expect(find.textContaining('**'), findsNothing);
  });

  testWidgets('About opens both documents', (tester) async {
    await start(tester, signedIn: true);
    await tap(tester, 'profile-button');
    await tap(tester, 'about-button');
    await tap(tester, 'privacy-button');
    expect(find.text('Who we are'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, 'terms-button');
    expect(find.text('What KAB is'), findsOneWidget);
  });

  testWidgets('in Kinyarwanda it says the document is in English for now', (tester) async {
    await start(tester, signedIn: false, language: 'rw');
    await tap(tester, 'sign-in-privacy');
    expect(find.textContaining('Cyongereza'), findsOneWidget);
  });
}
