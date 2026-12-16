import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/profile/profile_repository.dart';
import 'package:kab/l10n/app_localizations.dart';

import 'fakes.dart';

void main() {
  group('validateFirstName', () {
    final en = lookupAppLocalizations(const Locale('en'));
    test('accepts a normal name', () => expect(validateFirstName('Aline', en), isNull));
    test('refuses an empty name',
        () => expect(validateFirstName('', en), 'Please enter your first name.'));
    test('refuses only spaces', () => expect(validateFirstName('   ', en), isNotNull));
    test('refuses more than 50 characters',
        () => expect(validateFirstName('a' * 51, en), isNotNull));
  });

  late FakeAuthRepository auth;
  late FakeProfileRepository profile;

  Widget app() => ProviderScope(
        overrides: fakeServer(auth, profile),
        child: const KabApp(),
      );

  testWidgets('a new user must enter a first name before reaching Home', (tester) async {
    auth = FakeAuthRepository(signedIn: true);
    profile = FakeProfileRepository(); // no name yet
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Welcome to KAB'), findsOneWidget);

    // Spaces only: refused, still on the welcome screen.
    await tester.enterText(find.byKey(const Key('first-name-field')), '   ');
    await tester.tap(find.byKey(const Key('welcome-continue-button')));
    await tester.pumpAndSettle();
    expect(find.text('Please enter your first name.'), findsOneWidget);
    expect(profile.firstName, isNull);

    // A real name is saved (trimmed) and opens Home.
    await tester.enterText(find.byKey(const Key('first-name-field')), '  Aline ');
    await tester.tap(find.byKey(const Key('welcome-continue-button')));
    await tester.pumpAndSettle();
    expect(profile.firstName, 'Aline');
    expect(find.text('Hello, Aline'), findsOneWidget);
  });

  testWidgets('a returning user skips the welcome screen', (tester) async {
    auth = FakeAuthRepository(signedIn: true);
    profile = FakeProfileRepository(firstName: 'Bob');
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Welcome to KAB'), findsNothing);
    expect(find.text('Hello, Bob'), findsOneWidget);
  });

  testWidgets('the profile screen changes the name', (tester) async {
    auth = FakeAuthRepository(signedIn: true);
    profile = FakeProfileRepository(firstName: 'Bob');
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('profile-name-field')), 'Robert');
    await tester.pump();
    await tester.tap(find.byKey(const Key('save-name-button')));
    await tester.pumpAndSettle();
    expect(profile.firstName, 'Robert');
    expect(find.text('Name saved'), findsOneWidget);
  });

  testWidgets('the profile screen can remove a photo', (tester) async {
    auth = FakeAuthRepository(signedIn: true);
    profile = FakeProfileRepository(firstName: 'Bob', photoPath: 'user-1/photo.jpg');
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('remove-photo-button')));
    await tester.pumpAndSettle();
    expect(profile.photoPath, isNull);
    expect(find.byKey(const Key('remove-photo-button')), findsNothing);
  });

  testWidgets('the gender choice is saved and can be taken back', (tester) async {
    auth = FakeAuthRepository(signedIn: true);
    profile = FakeProfileRepository(firstName: 'Aline');
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();

    final woman = find.byKey(const Key('gender-female'));
    await tester.scrollUntilVisible(woman, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(woman);
    await tester.pumpAndSettle();
    expect(profile.gender, 'female');
    expect(tester.widget<ChoiceChip>(woman).selected, isTrue);

    await tester.tap(find.byKey(const Key('gender-none')));
    await tester.pumpAndSettle();
    expect(profile.gender, isNull);
  });
}
