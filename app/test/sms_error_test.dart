import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthRetryableFetchException;

import 'package:kab/app.dart';
import 'package:kab/features/auth/auth_repository.dart';
import 'package:kab/l10n/app_localizations.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

/// When a code can't be sent, KAB says what the problem really is.
void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final noInternet = AuthRetryableFetchException(message: 'SocketException: Failed host lookup');
  final serverError = AuthRetryableFetchException(message: 'hook failed', statusCode: '500');

  test('no internet, a failed SMS and a failed email get different messages', () {
    String message(Object e, String to) => authErrorMessage(e, en, sendingTo: to);
    expect(message(noInternet, '+250788123456'), en.errorNoConnection);
    expect(message(serverError, '+250788123456'), en.errorSmsFailed);
    expect(message(serverError, 'aline@example.com'), en.errorGeneric);
    expect(authErrorMessage(serverError, en), en.errorGeneric, reason: 'checking a code, not sending one');
  });

  Future<ProviderContainer> open(WidgetTester tester, FakeAuthRepository auth) async {
    final container = ProviderContainer(
        overrides: fakeServer(auth, FakeProfileRepository(firstName: 'Aline', language: 'en')));
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('signing in: a failed SMS says so and offers email', (tester) async {
    await open(tester, FakeAuthRepository()..sendError = serverError);
    await tester.enterText(find.byKey(const Key('phone-field')), '788123456');
    await tester.pump();
    await tester.tap(find.byKey(const Key('send-code-button')));
    await tester.pumpAndSettle();
    expect(find.text(en.errorSmsFailed), findsOneWidget);
    expect(find.byKey(const Key('use-email-button')), findsOneWidget);
  });

  testWidgets('adding a phone: the whole message shows in the box', (tester) async {
    final auth = FakeAuthRepository(signedIn: true, phone: null, email: 'aline@example.com')
      ..sendError = serverError;
    final container = await open(tester, auth);
    container.read(routerProvider).push('/profile');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('add-phone')), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const Key('add-phone')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('contact-field')), '788123456');
    await tester.pump();
    await tester.tap(find.byKey(const Key('contact-send')));
    await tester.pumpAndSettle();
    expect(find.text(en.errorSmsFailed), findsOneWidget);
    final field = tester.widget<TextField>(find.byKey(const Key('contact-field')));
    expect(field.decoration!.errorMaxLines, greaterThan(1));
  });
}
