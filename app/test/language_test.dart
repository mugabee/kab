import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';

import 'fakes.dart';

/// The text keys in an ARB file (lines starting with "@" are notes, not texts).
Set<String> arbKeys(String file) {
  final json = jsonDecode(File('lib/l10n/$file').readAsStringSync()) as Map<String, dynamic>;
  return json.keys.where((k) => !k.startsWith('@')).toSet();
}

void main() {
  test('every text exists in both English and Kinyarwanda', () {
    final en = arbKeys('app_en.arb');
    final rw = arbKeys('app_rw.arb');
    expect(rw.difference(en), isEmpty, reason: 'only in Kinyarwanda');
    expect(en.difference(rw), isEmpty, reason: 'missing in Kinyarwanda');
  });

  testWidgets('the app opens in Kinyarwanda', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: fakeServer(FakeAuthRepository(), FakeProfileRepository(), signedOutLanguage: null),
      child: const KabApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Andika nimero ya telefoni yawe'), findsOneWidget);
  });

  testWidgets('the sign-in screen can switch to English and back', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: fakeServer(FakeAuthRepository(), FakeProfileRepository(), signedOutLanguage: null),
      child: const KabApp(),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('language-button')));
    await tester.pumpAndSettle();
    expect(find.text('Enter your phone number'), findsOneWidget);

    await tester.tap(find.byKey(const Key('language-button')));
    await tester.pumpAndSettle();
    expect(find.text('Andika nimero ya telefoni yawe'), findsOneWidget);
  });

  testWidgets('English picked on the sign-in screen is saved to a new profile', (tester) async {
    final auth = FakeAuthRepository();
    final profile = FakeProfileRepository(firstName: 'Aline', language: 'rw'); // the database default
    await tester.pumpWidget(ProviderScope(
      overrides: fakeServer(auth, profile, signedOutLanguage: null),
      child: const KabApp(),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('language-button'))); // -> English
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('phone-field')), '0780000001');
    await tester.pump();
    await tester.tap(find.byKey(const Key('send-code-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('code-field')), '123456');
    await tester.pumpAndSettle();

    expect(profile.language, 'en');
    expect(find.text('Hello, Aline'), findsOneWidget);
  });

  testWidgets('a signed-in user can switch language on the profile screen', (tester) async {
    final profile = FakeProfileRepository(firstName: 'Bob', language: 'rw');
    await tester.pumpWidget(ProviderScope(
      overrides: fakeServer(FakeAuthRepository(signedIn: true), profile, signedOutLanguage: null),
      child: const KabApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Muraho, Bob'), findsOneWidget);

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    expect(find.text('Umwirondoro'), findsOneWidget);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(profile.language, 'en');
    expect(find.text('Profile'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Sign out'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Sign out'), findsOneWidget);
  });

  testWidgets('after signing out, the sign-in screen keeps the user\'s language', (tester) async {
    final auth = FakeAuthRepository(signedIn: true);
    await tester.pumpWidget(ProviderScope(
      overrides: fakeServer(auth, FakeProfileRepository(firstName: 'Bob', language: 'en'),
          signedOutLanguage: null),
      child: const KabApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Bob'), findsOneWidget);

    await auth.signOut();
    await tester.pumpAndSettle();
    expect(find.text('Enter your phone number'), findsOneWidget);
  });

  testWidgets('another user signing in keeps their own saved language', (tester) async {
    final auth = FakeAuthRepository(signedIn: true);
    final profile = FakeProfileRepository(firstName: 'Bob', language: 'en');
    await tester.pumpWidget(ProviderScope(
      overrides: fakeServer(auth, profile, signedOutLanguage: null),
      child: const KabApp(),
    ));
    await tester.pumpAndSettle();
    await auth.signOut();
    await tester.pumpAndSettle();

    // A different person (saved language: Kinyarwanda) signs in on the same phone.
    profile
      ..firstName = 'Keza'
      ..language = 'rw';
    await tester.enterText(find.byKey(const Key('phone-field')), '0780000002');
    await tester.pump();
    await tester.tap(find.byKey(const Key('send-code-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('code-field')), '123456');
    await tester.pumpAndSettle();

    expect(profile.language, 'rw');
    expect(find.text('Muraho, Keza'), findsOneWidget);
  });
}
