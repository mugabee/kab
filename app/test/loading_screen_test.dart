import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthRetryableFetchException;

import 'package:kab/app.dart';
import 'package:kab/features/auth/auth_repository.dart';

import 'fakes.dart';

/// Opening KAB when the profile can't be loaded. No pumpAndSettle while it fails:
/// the app keeps retrying.
void main() {
  late FakeProfileRepository profile;

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: fakeServer(FakeAuthRepository(signedIn: true), profile),
      child: const KabApp(),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
  }

  const offline = 'Cannot reach the server. Check your internet connection and try again.';

  setUp(() => profile = FakeProfileRepository(firstName: 'Aline', language: 'en'));

  testWidgets('without internet it says so, and opens Home by itself once online', (tester) async {
    profile.loadError = const SocketException('Failed host lookup');
    await open(tester);
    // The profile's language isn't known yet, so this may be in Kinyarwanda.
    expect(find.byKey(const Key('profile-load-error')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    // Two minutes offline: still the message, never the endless spinner.
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.byKey(const Key('profile-load-error')), findsOneWidget);

    profile.loadError = null;
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Aline'), findsOneWidget);
  });

  testWidgets('Try again loads at once', (tester) async {
    profile.loadError = const SocketException('Failed host lookup');
    await open(tester);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    profile.loadError = null;
    await tester.tap(find.byKey(const Key('profile-try-again')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Aline'), findsOneWidget);
  });

  testWidgets('another problem gives a different message', (tester) async {
    profile.loadError = Exception('server problem');
    await open(tester);
    final text = tester.widget<Text>(find.byKey(const Key('profile-load-error'))).data;
    expect(text, isNot(offline));
    await tester.pumpWidget(const SizedBox()); // stops the retries
  });

  test('connection errors are recognised', () {
    expect(isConnectionError(const SocketException('x')), isTrue);
    expect(isConnectionError(AuthRetryableFetchException()), isTrue);
    expect(isConnectionError(Exception('wrong code')), isFalse);
  });
}
