import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';

import 'fakes.dart';

void main() {
  late FakeAuthRepository auth;
  late FakeProfileRepository profile;

  Widget app() => ProviderScope(
        overrides: fakeServer(auth, profile),
        child: const KabApp(),
      );

  setUp(() {
    auth = FakeAuthRepository();
    profile = FakeProfileRepository(firstName: 'Alice'); // a returning user
  });

  testWidgets('a signed-out user lands on the phone screen', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Enter your phone number'), findsOneWidget);
  });

  testWidgets('Send code stays disabled until the number is valid', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    FilledButton button() =>
        tester.widget<FilledButton>(find.byKey(const Key('send-code-button')));

    expect(button().onPressed, isNull);
    await tester.enterText(find.byKey(const Key('phone-field')), '078000');
    await tester.pump();
    expect(button().onPressed, isNull);
    await tester.enterText(find.byKey(const Key('phone-field')), '0780000001');
    await tester.pump();
    expect(button().onPressed, isNotNull);
  });

  testWidgets('full sign-in and sign-out', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    // Phone number -> code is sent to the full +250 number.
    await tester.enterText(find.byKey(const Key('phone-field')), '0780000001');
    await tester.pump();
    await tester.tap(find.byKey(const Key('send-code-button')));
    await tester.pumpAndSettle();
    expect(auth.sentTo, ['+250780000001']);
    expect(find.text('Enter the code'), findsOneWidget);

    // A wrong code shows an error and keeps the user signed out.
    await tester.enterText(find.byKey(const Key('code-field')), '000000');
    await tester.pumpAndSettle();
    expect(find.textContaining('wrong or has expired'), findsOneWidget);
    expect(auth.isSignedIn, isFalse);

    // The right code opens Home (Alice already has a name, so no welcome screen).
    await tester.enterText(find.byKey(const Key('code-field')), '123456');
    await tester.pumpAndSettle();
    expect(find.text('Hello, Alice'), findsOneWidget);

    // Signing out (from the profile screen) goes back to the phone screen.
    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('sign-out-button')), 200,
        scrollable: find.byType(Scrollable).first);
    // Fully in view: a button only partly shown above "Save name" would get the tap.
    await tester.ensureVisible(find.byKey(const Key('sign-out-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sign-out-button')));
    await tester.pumpAndSettle();
    expect(find.text('Enter your phone number'), findsOneWidget);
  });

  // Found on the online iPhone build: the code was accepted, but the app stayed
  // on the code screen until it was restarted, because the profile loads over
  // the network after sign-in.
  testWidgets('a right code opens Home even when the profile loads slowly', (tester) async {
    profile.loadDelay = const Duration(milliseconds: 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('phone-field')), '0780000001');
    await tester.pump();
    await tester.tap(find.byKey(const Key('send-code-button')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('code-field')), '123456');
    await tester.pumpAndSettle();
    expect(find.text('Hello, Alice'), findsOneWidget);
    expect(find.text('Enter the code'), findsNothing);
  });
}
