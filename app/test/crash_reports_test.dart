import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kab/features/crash/crash_reports.dart';
import 'package:kab/features/crash/crash_reports_switch.dart';
import 'package:kab/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FakeReporter implements CrashReporter {
  final sent = <(String, bool)>[];
  @override
  bool available = true;
  @override
  bool enabled = true;
  @override
  Future<void> setEnabled(bool on) async => enabled = on;
  @override
  void send(String problem, StackTrace? stack, {required bool fatal}) => sent.add((problem, fatal));
}

void main() {
  late FakeReporter fake;
  setUp(() {
    crashReporter = fake = FakeReporter();
    forgetSentProblems();
  });
  tearDown(() => crashReporter = const NoCrashReporter());

  test('everyday errors are not reported', () {
    for (final e in <Object>[
      const SocketException('no internet'),
      TimeoutException('slow'),
      const AuthException('Token has expired or is invalid', statusCode: '403'),
      AuthRetryableFetchException(), // no internet while signing in
      const PostgrestException(message: 'owes', code: 'KB001'),
      const PostgrestException(message: 'no seats left', code: 'P0001'),
      const PostgrestException(message: 'JWT expired', code: 'PGRST303'),
    ]) {
      reportProblem(e, null);
    }
    expect(fake.sent, isEmpty);
  });

  test('a code that the server could not send is reported', () {
    reportProblem(AuthRetryableFetchException(statusCode: '500'), null);
    expect(fake.sent, hasLength(1));
  });

  test('a server error sends its code, never its text', () {
    reportProblem(
      const PostgrestException(
        message: 'duplicate value +250781234567',
        code: '42P01',
        details: 'Key (email)=(jean@example.com)',
        hint: 'Kacyiru',
      ),
      null,
    );
    expect(fake.sent, [('PostgrestException 42P01', false)]);
  });

  test('other exceptions send only their kind', () {
    reportProblem(const FormatException('bad', '{"first_name":"Jean","phone":"+250781234567"}'), null);
    reportProblem(Exception('Jean lives in Kacyiru'), null);
    expect(fake.sent.map((s) => s.$1), ['FormatException', '_Exception']);
  });

  test('mistakes in the code keep their message without personal details', () {
    reportProblem(
      StateError('For jean.k@example.com, 078 123 4567, +250781234567 at -1.9441,30.0619 "Jean" '
          'https://x.supabase.co/a?token=abc 1e64aac5-67ce-4a2d-8371-4c0accc4fcd8'),
      null,
      fatal: true,
    );
    final (text, fatal) = fake.sent.single;
    expect(fatal, isTrue);
    expect(text, startsWith('StateError: Bad state: For [email] [number]'));
    for (final secret in ['jean', 'Jean', '078', '250', '1.94', '30.06', 'supabase', 'token', '1e64']) {
      expect(text, isNot(contains(secret)), reason: secret);
    }
  });

  test('useful messages stay readable', () {
    expect(
      withoutPersonalDetails("RangeError (index): Invalid value: Not in inclusive range 0..2: 3"),
      "RangeError (index): Invalid value: Not in inclusive range 0..2: 3",
    );
  });

  test('data that fails to load is reported once', () async {
    final broken = FutureProvider<int>((ref) => throw StateError('broken'), retry: (_, _) => null);
    final next = FutureProvider<int>((ref) => ref.watch(broken.future), retry: (_, _) => null);
    final container = ProviderContainer.test(observers: const [CrashObserver()]);
    container.listen(next, (_, _) {}, onError: (_, _) {});
    await expectLater(container.read(next.future), throwsA(anything));
    expect(fake.sent, [('StateError: Bad state: broken', false)]);
  });

  test('the same problem is sent once, a crash every time', () {
    for (var i = 0; i < 3; i++) {
      reportProblem(StateError('again'), null);
    }
    expect(fake.sent, hasLength(1));
    reportProblem(StateError('again'), null, fatal: true);
    reportProblem(StateError('again'), null, fatal: true);
    expect(fake.sent, hasLength(3));
  });

  test('builds without reports send nothing', () {
    crashReporter = const NoCrashReporter();
    reportProblem(StateError('x'), null);
    expect(crashReporter.available, isFalse);
  });

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
        ProviderScope(
          overrides: [crashReporterProvider.overrideWithValue(fake)],
          child: const MaterialApp(
            locale: Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: CrashReportsSwitch()),
          ),
        ),
      );

  testWidgets('the Profile switch turns reports off and on', (tester) async {
    await pump(tester);
    expect(find.text('Send crash reports'), findsOneWidget);
    await tester.tap(find.byKey(const Key('crash-reports-switch')));
    await tester.pump();
    expect(fake.enabled, isFalse);
    await tester.tap(find.byKey(const Key('crash-reports-switch')));
    await tester.pump();
    expect(fake.enabled, isTrue);
  });

  testWidgets('the switch is hidden in builds that send nothing', (tester) async {
    fake.available = false;
    await pump(tester);
    expect(find.byType(SwitchListTile), findsNothing);
  });

  test('only release builds may start reports', () => expect(kReleaseMode, isFalse));
}
