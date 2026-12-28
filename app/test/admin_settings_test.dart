import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/admin/settings_repository.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

void main() {
  late FakeSettingsRepository settings;

  setUp(() => settings = FakeSettingsRepository());

  Future<void> open(WidgetTester tester, {bool isAdmin = true, String? path = '/admin/settings'}) async {
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Alice', isAdmin: isAdmin),
        settings: settings,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    if (path != null) {
      container.read(routerProvider).go(path);
      await tester.pumpAndSettle();
    }
  }

  Future<void> show(WidgetTester tester, Finder what) async {
    await tester.scrollUntilVisible(what, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, KabSetting setting, String value) async {
    final row = find.byKey(Key('setting-${setting.name}'));
    await show(tester, row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('setting-field')), value);
    await tester.tap(find.byKey(const Key('setting-save')));
    await tester.pumpAndSettle();
  }

  testWidgets('only admins see the settings card, or can open the screen', (tester) async {
    await open(tester, isAdmin: false);
    expect(find.byKey(const Key('setting-petrolPrice')), findsNothing);
    expect(find.byKey(const Key('settings-card')), findsNothing);
  });

  testWidgets('an admin opens the settings from Home', (tester) async {
    await open(tester, path: null);
    await show(tester, find.byKey(const Key('settings-card')));
    await tester.tap(find.byKey(const Key('settings-card')));
    await tester.pumpAndSettle();
    expect(find.text('2,938 RWF per litre'), findsOneWidget);
    expect(find.text('2,927 RWF per litre'), findsOneWidget);
  });

  testWidgets('a price changes only after the old and new are confirmed', (tester) async {
    await open(tester);
    await enter(tester, KabSetting.petrolPrice, '3010');
    expect(find.text('Change from 2,938 RWF per litre to 3,010 RWF per litre?'), findsOneWidget);
    expect(settings.values[KabSetting.petrolPrice], 2938, reason: 'nothing saved yet');

    await tester.tap(find.byKey(const Key('setting-confirm')));
    await tester.pumpAndSettle();
    expect(settings.values[KabSetting.petrolPrice], 3010);
    expect(find.text('3,010 RWF per litre'), findsOneWidget);

    await show(tester, find.text('Petrol: 2,938 RWF per litre → 3,010 RWF per litre'));
    expect(find.textContaining('Alice · '), findsOneWidget);
  });

  testWidgets('a cancelled change saves nothing', (tester) async {
    await open(tester);
    await enter(tester, KabSetting.petrolPrice, '3010');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(settings.values[KabSetting.petrolPrice], 2938);
  });

  testWidgets('a price with a digit missing is refused', (tester) async {
    await open(tester);
    await enter(tester, KabSetting.dieselPrice, '292');
    expect(find.text('Enter a value from 500 RWF per litre to 10,000 RWF per litre.'), findsOneWidget);
    expect(find.byKey(const Key('setting-confirm')), findsNothing);
  });

  testWidgets("another admin's change is not overwritten", (tester) async {
    await open(tester);
    settings.values[KabSetting.petrolPrice] = 2990; // changed on another phone
    await enter(tester, KabSetting.petrolPrice, '3010');
    await tester.tap(find.byKey(const Key('setting-confirm')));
    await tester.pumpAndSettle();
    expect(settings.values[KabSetting.petrolPrice], 2990);
    expect(find.text('Someone changed this meanwhile. Look at the new value and try again.'), findsOneWidget);
    expect(find.text('2,990 RWF per litre'), findsOneWidget);
  });

  testWidgets('the commission reminds admins of the terms, and has a limit', (tester) async {
    await open(tester);
    await enter(tester, KabSetting.commissionPct, '31');
    expect(find.textContaining('The terms of use tell drivers about this.'), findsOneWidget);
    expect(find.text('Enter a value from 0% to 30%.'), findsOneWidget);
  });

  testWidgets('paid rides are shown but cannot be switched on here', (tester) async {
    await open(tester);
    await show(tester, find.text('Off (free beta)'));
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('words are added once and removed after asking', (tester) async {
    await open(tester, path: '/admin/settings/words');
    Future<void> add(String word) async {
      await tester.enterText(find.byKey(const Key('word-field')), word);
      await tester.tap(find.byKey(const Key('word-add')));
      await tester.pumpAndSettle();
    }

    await add('two words');
    expect(find.text('Enter one word of 2 to 40 letters.'), findsOneWidget);
    await add('zznew');
    expect(find.byKey(const Key('word-zznew')), findsOneWidget);
    await add('zznew');
    expect(find.text('This word is already in the list'), findsOneWidget);
    expect(settings.wordList.where((w) => w == 'zznew').length, 1);

    await tester.ensureVisible(find.byKey(const Key('word-remove-zzbad')));
    await tester.tap(find.byKey(const Key('word-remove-zzbad')));
    await tester.pumpAndSettle();
    expect(settings.wordList, contains('zzbad'));
    await tester.tap(find.byKey(const Key('word-remove-confirm')));
    await tester.pumpAndSettle();
    expect(settings.wordList, isNot(contains('zzbad')));
  });
}
