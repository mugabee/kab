import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/admin/admin_repository.dart';
import 'package:kab/features/driver/driver_repository.dart';
import 'package:kab/l10n/kigali_time.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

/// By default the driver's phone was confirmed by SMS; [phoneToCall] makes it a number
/// the admin must call (no SMS, driver_phone_check = 'admin_call').
PendingApplication _application(String id, String name, {String? phoneToCall}) => PendingApplication(
      userId: id,
      phoneConfirmedBySms: phoneToCall == null,
      contactPhone: phoneToCall,
      firstName: name,
      licenceNumber: 'RW-$id',
      submittedAt: DateTime.utc(2026, 12, 12, 16, 43),
      idDocumentPath: '$id/national_id.jpg',
      licenceDocPath: '$id/licence.jpg',
      vehicle: Vehicle(
        plate: 'RAD512B',
        makeModel: 'Toyota Corolla',
        colour: 'Silver',
        passengerSeats: 4,
        registrationDocPath: '$id/registration.jpg',
      ),
    );

void main() {
  test('times are shown in Kigali time (UTC+2)', () {
    expect(formatKigali(DateTime.utc(2026, 12, 12, 16, 43)), '12/12/2026 18:43');
    expect(formatKigali(DateTime.utc(2026, 12, 31, 23, 5)), '01/01/2027 01:05');
  });

  late FakeAdminRepository admin;
  late FakePhoneActions phone;
  ProviderContainer? container;

  Future<void> start(WidgetTester tester, {required bool isAdmin}) async {
    final c = container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Aline', isAdmin: isAdmin),
        admin: admin,
        phone: phone,
      ),
    );
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const KabApp()));
    await tester.pumpAndSettle();
  }

  GoRouter router() => container!.read(routerProvider);

  setUp(() {
    admin = FakeAdminRepository([_application('u1', 'Jean'), _application('u2', 'Eric')]);
    phone = FakePhoneActions();
  });
  tearDown(() {
    container?.dispose();
    container = null;
  });

  testWidgets('a normal user sees no admin card and cannot open admin screens', (tester) async {
    await start(tester, isAdmin: false);
    expect(find.byKey(const Key('admin-card')), findsNothing);

    router().go('/admin/drivers');
    await tester.pumpAndSettle();
    expect(router().state.matchedLocation, '/');
  });

  testWidgets('an admin sees the waiting applications', (tester) async {
    await start(tester, isAdmin: true);
    expect(find.text('2 applications waiting'), findsOneWidget);

    await tester.tap(find.byKey(const Key('admin-card')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('application-u1')), findsOneWidget);
    expect(find.byKey(const Key('application-u2')), findsOneWidget);
    expect(find.textContaining('RAD 512 B'), findsNWidgets(2));
  });

  Future<void> openJean(WidgetTester tester) async {
    await start(tester, isAdmin: true);
    await tester.tap(find.byKey(const Key('admin-card')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('application-u1')));
    await tester.pumpAndSettle();
  }

  Future<void> tapButton(WidgetTester tester, String key) async {
    await tester.scrollUntilVisible(find.byKey(Key(key)), 200,
        scrollable: find.descendant(of: find.byKey(const Key('application-details')), matching: find.byType(Scrollable)));
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('approving asks first, then calls the server', (tester) async {
    await openJean(tester);
    await tapButton(tester, 'approve-button');
    expect(find.text('Approve Jean as a driver?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('confirm-approve')));
    await tester.pumpAndSettle();
    expect(admin.decisions.single, (userId: 'u1', approve: true, reason: null));
    expect(find.text('Jean is now a driver.'), findsOneWidget);
    // Back on the list, which now only has Eric.
    expect(find.byKey(const Key('application-u1')), findsNothing);
    expect(find.byKey(const Key('application-u2')), findsOneWidget);
  });

  testWidgets('rejecting needs a reason', (tester) async {
    await openJean(tester);
    await tapButton(tester, 'reject-button');

    final confirm = find.byKey(const Key('confirm-reject'));
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull, reason: 'no reason yet');

    await tester.enterText(find.byKey(const Key('reject-reason')), 'The licence photo is blurry');
    await tester.pump();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(admin.decisions.single, (userId: 'u1', approve: false, reason: 'The licence photo is blurry'));
  });

  testWidgets('an admin cannot review their own application', (tester) async {
    admin.pending.add(_application('user-1', 'Aline')); // user-1 is the signed-in admin
    await start(tester, isAdmin: true);
    await tester.tap(find.byKey(const Key('admin-card')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('application-user-1')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('own-application')), 200,
        scrollable: find.descendant(of: find.byKey(const Key('application-details')), matching: find.byType(Scrollable)));
    expect(find.byKey(const Key('approve-button')), findsNothing);
    expect(find.byKey(const Key('reject-button')), findsNothing);
  });

  testWidgets('cancelling changes nothing', (tester) async {
    await openJean(tester);
    await tapButton(tester, 'approve-button');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(admin.decisions, isEmpty);
    expect(find.byKey(const Key('approve-button')), findsOneWidget);
  });

  testWidgets('a phone confirmed by SMS needs no call', (tester) async {
    await openJean(tester);
    expect(find.byKey(const Key('phone-by-sms')), findsOneWidget);
    expect(find.byKey(const Key('call-driver')), findsNothing);
    expect(tester.widget<FilledButton>(find.byKey(const Key('approve-button'))).onPressed, isNotNull);
  });

  testWidgets('without SMS the admin calls the driver, marks the number correct, then approves',
      (tester) async {
    admin.pending.add(_application('u3', 'Eva', phoneToCall: '+250788123456'));
    await start(tester, isAdmin: true);
    await tester.tap(find.byKey(const Key('admin-card')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('application-u3')));
    await tester.pumpAndSettle();

    expect(find.text('0788 123 456'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const Key('approve-button'))).onPressed, isNull,
        reason: 'approving waits for the phone check');

    await tester.tap(find.byKey(const Key('call-driver')));
    await tester.pumpAndSettle();
    expect(phone.opened.single, Uri(scheme: 'tel', path: '+250788123456'));

    await tester.tap(find.byKey(const Key('mark-phone-checked')));
    await tester.pumpAndSettle();
    expect(admin.phonesChecked, ['u3']);
    expect(find.byKey(const Key('phone-checked')), findsOneWidget);

    await tapButton(tester, 'approve-button');
    await tester.tap(find.byKey(const Key('confirm-approve')));
    await tester.pumpAndSettle();
    expect(admin.decisions.single, (userId: 'u3', approve: true, reason: null));
  });
}
