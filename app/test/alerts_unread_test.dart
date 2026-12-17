import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/notifications/notification_repository.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/features/trips/places_repository.dart';
import 'package:kab/features/trips/trip_repository.dart';
import 'package:kab/l10n/kigali_time.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

void main() {
  late FakeTripRepository trips;
  late FakePlacesRepository places;
  late FakeChatRepository chat;
  late FakeNotificationRepository notifications;

  const kicukiro = GeoPoint(-1.9706, 30.1035);
  const remera = GeoPoint(-1.9440, 30.1127);
  final search = RideSearch(
    pickup: kicukiro,
    pickupName: 'Kicukiro',
    dropoff: remera,
    dropoffName: 'Remera',
    leaveAt: DateTime.now().toUtc().add(const Duration(days: 1)),
  );

  setUp(() {
    trips = FakeTripRepository();
    places = FakePlacesRepository();
    chat = FakeChatRepository();
    notifications = FakeNotificationRepository();
  });

  MyBooking booking({required RideStatus status, required DateTime at}) => MyBooking(
        bookingId: 'b1',
        status: BookingStatus.booked,
        pin: '1234',
        share: 400,
        quotedShare: 400,
        rideId: 'r1',
        rideStatus: status,
        departureAt: at,
        pickupLabel: 'Kicukiro',
        dropoffLabel: 'Remera',
        womenOnly: false,
        driverFirstName: 'Jean',
        carMakeModel: 'Toyota Corolla',
        carColour: 'Silver',
        carPlate: 'RAD 512 B',
        boarded: status == RideStatus.completed,
        finalShare: status == RideStatus.completed ? 0 : null,
        collectShares: false,
        pickup: kicukiro,
        dropoff: remera,
      );

  Future<ProviderContainer> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Aline'),
        trips: trips,
        places: places,
        chat: chat,
        notifications: notifications,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('with no rides, the rider can ask to be told when one is posted', (tester) async {
    final container = await open(tester);
    container.read(routerProvider).push('/find/results', extra: search);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('no-rides-found')), findsOneWidget);
    await tap(tester, 'create-alert');
    expect(places.createdAlerts.single.pickupName, 'Kicukiro');
    expect(places.createdAlerts.single.leaveAt, search.leaveAt);
    expect(find.textContaining('next 30 days'), findsOneWidget);
    expect(find.byKey(const Key('create-alert')), findsNothing, reason: 'no second alert for the same route');
    expect(find.byKey(const Key('alert-on')), findsOneWidget);
  });

  testWidgets('alerts are listed on Where to?, and can be removed', (tester) async {
    places.alertsList.add(const RideAlert(id: 'a1', pickupName: 'Kicukiro', dropoffName: 'Remera', leaveMinute: 450));
    await open(tester);
    await tap(tester, 'where-to-button');
    expect(find.text('Ride alerts'), findsOneWidget);
    expect(find.text('Around 07:30, any day'), findsOneWidget);
    await tap(tester, 'alert-delete-a1');
    expect(places.alertsList, isEmpty);
    expect(find.text('Ride alerts'), findsNothing);
  });

  testWidgets('a ride alert notification opens the search for its route', (tester) async {
    places.alertSearch = search;
    notifications.arrive(NotificationKind.rideAlert, actorName: 'Jean', amountRwf: 500);
    await open(tester);
    await tap(tester, 'notifications-button');
    expect(find.text('Jean posted a ride on your route (500 RWF each)'), findsOneWidget);
    await tester.tap(find.text('Jean posted a ride on your route (500 RWF each)'));
    await tester.pumpAndSettle();
    expect(trips.searches.single.pickup, kicukiro);
    expect(trips.searches.single.dropoff, remera);
  });

  testWidgets('the chat button shows unread messages until the chat is opened', (tester) async {
    trips.bookings.add(booking(status: RideStatus.scheduled, at: DateTime.now().toUtc().add(const Duration(hours: 3))));
    chat.unreadCounts['r1'] = 2;
    await open(tester);
    await tap(tester, 'your-trips-button');
    final badge = find.byKey(const Key('chat-unread-r1'));
    expect(tester.widget<Badge>(badge).isLabelVisible, isTrue);
    expect(find.descendant(of: badge, matching: find.text('2')), findsOneWidget);

    await tap(tester, 'chat-b1');
    expect(chat.readRides, contains('r1'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.widget<Badge>(find.byKey(const Key('chat-unread-r1'))).isLabelVisible, isFalse);
  });

  testWidgets('an earlier trip can be searched again for tomorrow', (tester) async {
    trips.bookings.add(booking(status: RideStatus.completed, at: DateTime.now().toUtc().subtract(const Duration(days: 2))));
    await open(tester);
    await tap(tester, 'your-trips-button');
    await tap(tester, 'again-b1');
    expect(find.text('Where to?'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('find-pickup-name'))).data, 'Kicukiro');
    expect(tester.widget<Text>(find.byKey(const Key('find-dropoff-name'))).data, 'Remera');
    await tap(tester, 'find-rides-button');
    final s = trips.searches.single;
    expect(s.pickup, kicukiro);
    final tomorrow = nowInKigali().add(const Duration(days: 1));
    expect(formatKigaliDate(s.leaveAt), formatKigaliDate(kigaliToUtc(DateTime(tomorrow.year, tomorrow.month, tomorrow.day), 12, 0)));
  });
}
