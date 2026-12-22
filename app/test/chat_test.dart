import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/chat/chat_repository.dart';
import 'package:kab/features/safety/safety_repository.dart';
import 'package:kab/features/rides/ride_repository.dart' show GeoPoint;
import 'package:kab/features/trips/trip_repository.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

void main() {
  late FakeChatRepository chat;
  late FakeSafetyRepository safety;

  setUp(() {
    chat = FakeChatRepository(members: const [
      RideMember(userId: 'driver-1', firstName: 'Jean', isDriver: true),
      RideMember(userId: 'user-1', firstName: 'Aline', isDriver: false),
    ]);
    safety = FakeSafetyRepository();
  });

  Future<ProviderContainer> openChat(WidgetTester tester, {bool isAdmin = false}) async {
    final container = ProviderContainer(overrides: [
      ...fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Aline', isAdmin: isAdmin),
        chat: chat,
        safety: safety,
      ),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    container.read(routerProvider).push('/chat/ride-1', extra: 'Kicukiro → Kacyiru');
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('an empty chat invites the first message', (tester) async {
    await openChat(tester);
    expect(find.text('Group chat'), findsOneWidget);
    expect(find.text('Kicukiro → Kacyiru'), findsOneWidget);
    expect(find.byKey(const Key('chat-empty')), findsOneWidget);
  });

  testWidgets('sending a message shows it; messages from others arrive live with first names', (tester) async {
    await openChat(tester);
    await tester.enterText(find.byKey(const Key('chat-field')), '  I am at the gate  ');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pumpAndSettle();
    expect(chat.messagesList.single.body, 'I am at the gate', reason: 'spaces are trimmed');
    expect(find.text('I am at the gate'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('chat-field'))).controller!.text, isEmpty);

    chat.incoming('driver-1', 'Jean', 'Leaving in 5 minutes', isDriver: true);
    await tester.pumpAndSettle();
    expect(find.text('Leaving in 5 minutes'), findsOneWidget);
    expect(find.text('Jean · Driver'), findsOneWidget);
  });

  testWidgets('an empty message is not sent', (tester) async {
    await openChat(tester);
    await tester.enterText(find.byKey(const Key('chat-field')), '   ');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pumpAndSettle();
    expect(chat.messagesList, isEmpty);
  });

  testWidgets('a message that fails to send says so and stays in the box', (tester) async {
    chat.failSend = true;
    await openChat(tester);
    await tester.enterText(find.byKey(const Key('chat-field')), 'Hello');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pumpAndSettle();
    expect(find.text('Message not sent. Check your connection and try again.'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('chat-field'))).controller!.text, 'Hello');
  });

  testWidgets('a rider reports the driver from People in this ride', (tester) async {
    await openChat(tester);
    await tester.tap(find.byKey(const Key('chat-people')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('member-driver-1')), findsOneWidget);
    expect(find.byKey(const Key('member-menu-user-1')), findsNothing, reason: 'you cannot report yourself');
    await tester.tap(find.byKey(const Key('member-menu-driver-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-driver-1')));
    await tester.pumpAndSettle();
    expect(find.text('Report Jean'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const Key('send-report'))).onPressed, isNull,
        reason: 'a reason must be chosen first');
    await tester.tap(find.byKey(const Key('reason-unsafeDriving')));
    await tester.enterText(find.byKey(const Key('report-details')), 'Drove too fast');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('send-report')));
    await tester.tap(find.byKey(const Key('send-report')));
    await tester.pumpAndSettle();
    expect(safety.reports.single, (userId: 'driver-1', rideId: 'ride-1', reason: ReportReason.unsafeDriving, details: 'Drove too fast'));
    expect(find.text('Report sent. Thank you, the KAB team will look at it.'), findsOneWidget);
  });

  testWidgets('admins see open reports, resolve them and can suspend the person', (tester) async {
    safety.open.add(OpenReport(
      id: 'rep-1',
      reason: ReportReason.harassment,
      details: 'Rude messages',
      createdAt: DateTime.now().toUtc(),
      reporterFirstName: 'Aline',
      reportedId: 'driver-1',
      reportedFirstName: 'Jean',
      reportedSuspended: false,
      rideLabel: 'Kicukiro → Kacyiru',
      rideDepartureAt: DateTime.now().toUtc(),
    ));
    final container = await openChat(tester, isAdmin: true);
    container.read(routerProvider).go('/');
    await tester.pumpAndSettle();
    expect(find.text('1 open report'), findsOneWidget);
    await tester.tap(find.byKey(const Key('reports-card')));
    await tester.pumpAndSettle();
    expect(find.text('Aline reported Jean'), findsOneWidget);
    expect(find.text('Harassment or threats'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('suspend-rep-1')));
    await tester.tap(find.byKey(const Key('suspend-rep-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-suspend')));
    await tester.pumpAndSettle();
    expect(safety.suspended, ['driver-1']);

    await tester.tap(find.byKey(const Key('resolve-rep-1')));
    await tester.pumpAndSettle();
    expect(safety.resolved, ['rep-1']);
    expect(find.byKey(const Key('no-reports')), findsOneWidget);
  });

  testWidgets('a report sent after Home loaded shows when the admin opens Reports', (tester) async {
    final container = ProviderContainer(overrides: fakeServer(
      FakeAuthRepository(signedIn: true),
      FakeProfileRepository(firstName: 'Aline', isAdmin: true),
      safety: safety,
    ));
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    expect(find.text('No open reports'), findsOneWidget);
    safety.open.add(OpenReport(
      id: 'rep-2',
      reason: ReportReason.noShow,
      createdAt: DateTime.now().toUtc(),
      reporterFirstName: 'Jean',
      reportedId: 'user-9',
      reportedFirstName: 'Eric',
      reportedSuspended: false,
    ));
    await tester.tap(find.byKey(const Key('reports-card')));
    await tester.pumpAndSettle();
    expect(find.text('Jean reported Eric'), findsOneWidget);
  });

  testWidgets('Your trips opens the ride chat', (tester) async {
    final trips = FakeTripRepository(matches: [
      RideMatch(
        rideId: 'ride-1',
        departureAt: DateTime.now().toUtc().add(const Duration(days: 1)),
        pickupLabel: 'Kicukiro',
        dropoffLabel: 'Kacyiru',
        pickup: const GeoPoint(-1.97, 30.10),
        dropoff: const GeoPoint(-1.97, 30.10),
        seatsOffered: 3,
        seatsLeft: 2,
        fuelCost: 3000,
        shareIfJoin: 750,
        womenOnly: false,
        alreadyJoined: false,
        pickupWalkM: 0,
        dropoffWalkM: 0,
        driverFirstName: 'Jean',
        carMakeModel: 'Toyota Corolla',
        carColour: 'Silver',
      ),
    ]);
    await trips.join('ride-1');
    final container = ProviderContainer(overrides: fakeServer(
      FakeAuthRepository(signedIn: true),
      FakeProfileRepository(firstName: 'Aline'),
      chat: chat,
      trips: trips,
    ));
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('your-trips-button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('chat-booking-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('chat-booking-1')));
    await tester.pumpAndSettle();
    expect(container.read(routerProvider).state.uri.path, '/chat/ride-1');
    expect(find.text('Kicukiro → Kacyiru'), findsOneWidget);
  });
}
