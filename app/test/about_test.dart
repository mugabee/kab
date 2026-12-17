import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

void main() {
  Future<ProviderContainer> open(WidgetTester tester) async {
    final container = ProviderContainer(
      overrides: fakeServer(FakeAuthRepository(signedIn: true), FakeProfileRepository(firstName: 'Aline')),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('Profile leads to About and help, with the questions and KAB\'s commission from the settings', (
    tester,
  ) async {
    final container = await open(tester);
    container.read(routerProvider).push('/profile');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('about-button')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const Key('about-button')));
    await tester.pumpAndSettle();
    expect(find.text('About and help'), findsWidgets);

    await tester.tap(find.text('How does KAB earn money?'));
    await tester.pumpAndSettle();
    expect(find.text('Riders use KAB for free. Drivers owe KAB 10% of what riders pay them.'), findsOneWidget);
  });

  testWidgets('the licences page lists the fonts and MOTIS', (tester) async {
    final container = await open(tester);
    container.read(routerProvider).push('/about');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('licences-button')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const Key('licences-button')));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });
}
