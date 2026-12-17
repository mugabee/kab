import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';

import 'fakes.dart';

void main() {
  late FakeAuthRepository auth;
  late FakeAccountDeletion deletion;

  setUp(() {
    auth = FakeAuthRepository(signedIn: true);
    deletion = FakeAccountDeletion(auth);
  });

  Future<void> openProfile(WidgetTester tester) async {
    final container = ProviderContainer(
      overrides: fakeServer(auth, FakeProfileRepository(firstName: 'Aline'), deletion: deletion),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('delete-account-button')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.byKey(const Key('delete-account-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-account-button')));
    await tester.pumpAndSettle();
  }

  testWidgets('it says what is deleted and kept, and cancelling keeps the account', (tester) async {
    await openProfile(tester);
    expect(find.text('Delete your account?'), findsOneWidget);
    expect(find.textContaining("can't be undone"), findsOneWidget);
    expect(find.textContaining('Kept without your name'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(deletion.deleted, 0);
    expect(auth.isSignedIn, isTrue);
  });

  testWidgets('confirming deletes the account and goes back to sign-in', (tester) async {
    await openProfile(tester);
    await tester.tap(find.byKey(const Key('delete-account-confirm')));
    await tester.pumpAndSettle();
    expect(deletion.deleted, 1);
    expect(auth.isSignedIn, isFalse);
    expect(find.text('Your account was deleted.'), findsOneWidget);
  });

  testWidgets('during a trip it asks to finish the trip first', (tester) async {
    deletion.duringTrip = true;
    await openProfile(tester);
    await tester.tap(find.byKey(const Key('delete-account-confirm')));
    await tester.pumpAndSettle();
    expect(auth.isSignedIn, isTrue);
    expect(find.text('Finish your trip first, then delete your account.'), findsOneWidget);
  });

  testWidgets('an account deleted on another phone signs out instead of loading forever', (tester) async {
    final profile = FakeProfileRepository(firstName: 'Aline')..gone = true;
    final container = ProviderContainer(overrides: fakeServer(auth, profile));
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    expect(auth.isSignedIn, isFalse);
    expect(find.text('Enter your phone number'), findsOneWidget);
  });
}
