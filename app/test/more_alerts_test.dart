import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/driver/driver_repository.dart';
import 'package:kab/features/notifications/notification_repository.dart';
import 'package:kab/features/safety/safety_repository.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

/// Alerts about applications, reports, chat messages and departures.
void main() {
  late FakeNotificationRepository alerts;
  late FakeDriverRepository driver;

  setUp(() {
    alerts = FakeNotificationRepository();
    driver = FakeDriverRepository();
  });

  Future<void> openHome(WidgetTester tester, {bool isAdmin = false}) async {
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Jean', isAdmin: isAdmin),
        notifications: alerts,
        driver: driver,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
  }

  Future<void> tapInBell(WidgetTester tester, String text) async {
    await tester.tap(find.byKey(const Key('notifications-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('a chat alert opens that ride\'s chat, with its route', (tester) async {
    alerts.arrive(NotificationKind.chatMessage, actorName: 'Aline');
    await openHome(tester);
    await tapInBell(tester, "Aline wrote in your ride's chat");
    expect(find.text('Group chat'), findsOneWidget);
    expect(find.text('Kicukiro → Kacyiru'), findsOneWidget);
  });

  testWidgets('the reminder says when the ride leaves, in Kigali time', (tester) async {
    alerts.arrive(NotificationKind.riderReminder); // 05:00 UTC
    await openHome(tester);
    await tapInBell(tester, 'Your ride leaves at 07:00');
    expect(find.text('Your trips'), findsWidgets);
  });

  testWidgets("the driver's reminder opens Your rides", (tester) async {
    alerts.arrive(NotificationKind.driverReminder);
    await openHome(tester);
    await tapInBell(tester, 'Your ride leaves at 07:00');
    expect(find.text('Your rides'), findsWidgets);
  });

  testWidgets('a rejected driver opens the application to fix it', (tester) async {
    driver.application = const DriverApplication(
      status: DriverStatus.rejected, licenceNumber: 'RW-1', rejectionReason: 'Blurred photo');
    alerts.arrive(NotificationKind.driverRejected, aboutRide: false);
    await openHome(tester);
    await tapInBell(tester, 'Your driver application needs changes. See the reason in KAB.');
    expect(find.byKey(const Key('send-application-button')), findsOneWidget);
  });

  testWidgets('approved while KAB is open: Home shows it without reloading', (tester) async {
    driver.application = const DriverApplication(status: DriverStatus.pending, licenceNumber: 'RW-1');
    await openHome(tester);
    expect(find.byKey(const Key('driver-card-pending')), findsOneWidget);
    driver.application = const DriverApplication(status: DriverStatus.approved, licenceNumber: 'RW-1');
    alerts.arrive(NotificationKind.driverApproved, aboutRide: false);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('driver-card-approved')), findsOneWidget);
  });

  testWidgets('admins open the applications and the reports from their alerts', (tester) async {
    alerts
      ..arrive(NotificationKind.newApplication, actorName: 'Eric', aboutRide: false)
      ..arrive(NotificationKind.newReport);
    await openHome(tester, isAdmin: true);
    await tapInBell(tester, 'Eric applied to be a driver');
    expect(find.text('Driver applications'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('There is a new report to review'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('no-reports')), findsOneWidget);
  });

  testWidgets('forgotten trips: each alert says what happened and opens the right list', (tester) async {
    alerts
      ..arrive(NotificationKind.rideNotStarted)
      ..arrive(NotificationKind.tripNotEnded);
    await openHome(tester);
    await tapInBell(tester, "Your ride was cancelled because the driver didn't start it");
    expect(find.text('Your trips'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Is your trip over? Open it and tap End trip.'));
    await tester.pumpAndSettle();
    expect(find.text('Your rides'), findsWidgets);
  });

  testWidgets('an admin lifts a suspension, after confirming', (tester) async {
    final safety = FakeSafetyRepository()..people.add(const SuspendedPerson(id: 'u9', firstName: 'Eric'));
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Ada', isAdmin: true),
        safety: safety,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    container.read(routerProvider).push('/admin/reports');
    await tester.pumpAndSettle();
    expect(find.text('Suspended people'), findsOneWidget);
    await tester.tap(find.byKey(const Key('lift-u9')));
    await tester.pumpAndSettle();
    expect(safety.lifted, isEmpty, reason: 'asks first');
    await tester.tap(find.byKey(const Key('confirm-lift')));
    await tester.pumpAndSettle();
    expect(safety.lifted, ['u9']);
    expect(find.text('Suspended people'), findsNothing);
  });

  test('an alert this version does not know is shown plainly, not as a cancelled ride', () {
    expect(notificationKindFrom('something_new'), NotificationKind.other);
    expect(notificationKindFrom('ride_cancelled'), NotificationKind.rideCancelled);
  });

  test('an alert that is not about a ride can be read', () {
    final n = KabNotification.fromJson({
      'notification_id': 'n1', 'kind': 'driver_approved', 'ride_id': null, 'pickup_label': null,
      'dropoff_label': null, 'departure_at': null, 'actor_name': null, 'amount_rwf': null,
      'created_at': '2026-12-22T08:00:00Z', 'is_read': false,
    });
    expect(n.kind, NotificationKind.driverApproved);
    expect(n.rideId, isNull);
  });
}
