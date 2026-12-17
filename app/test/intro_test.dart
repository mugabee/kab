import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';

import 'fakes.dart';

void main() {
  Future<void> open(WidgetTester tester, {String language = 'en', double textScale = 1}) async {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(ProviderScope(
      overrides: fakeServer(FakeAuthRepository(), FakeProfileRepository(firstName: 'Alice'),
          introSeen: false, signedOutLanguage: language),
      child: const KabApp(),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('someone new sees how KAB works, page by page, then the phone screen', (tester) async {
    await open(tester);
    expect(find.text('Share the cost of the trip'), findsOneWidget);

    await tester.tap(find.byKey(const Key('intro-next')));
    await tester.pumpAndSettle();
    expect(find.text('Your boarding PIN'), findsOneWidget);

    await tester.tap(find.byKey(const Key('intro-next')));
    await tester.pumpAndSettle();
    expect(find.text('Pay the driver directly'), findsOneWidget);
    expect(find.byKey(const Key('intro-skip')), findsNothing, reason: 'nothing to skip on the last page');
    expect(find.text('Get started'), findsOneWidget);

    await tester.tap(find.byKey(const Key('intro-next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
  });

  testWidgets('Skip goes straight to the phone screen', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('intro-skip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
  });

  testWidgets('the language can be switched on the first page', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('intro-language')));
    await tester.pumpAndSettle();
    expect(find.text("Musangire ikiguzi cy'urugendo"), findsOneWidget);
  });

  for (final language in ['en', 'rw']) {
    testWidgets('the pages fit at 200 % text ($language)', (tester) async {
      await open(tester, language: language, textScale: 2);
      for (var i = 0; i < 3; i++) {
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('intro-next')));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }
}
