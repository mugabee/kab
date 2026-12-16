import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'package:kab/app.dart';
import 'package:kab/features/notifications/notification_repository.dart';
import 'package:kab/features/rides/map_picker.dart';
import 'package:kab/features/rides/post_ride_screen.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/features/trips/trip_repository.dart';
import 'package:kab/l10n/kigali_time.dart';

import 'fakes.dart';

void main() {
  late FakeTripRepository trips;
  late DateTime tomorrow730; // tomorrow 07:30 Kigali, in UTC

  setUp(() {
    final t = nowInKigali().add(const Duration(days: 1));
    tomorrow730 = kigaliToUtc(DateTime(t.year, t.month, t.day), 7, 30);
    trips = FakeTripRepository();
  });

  RideMatch match(String id, {int share = 750, int left = 2, bool womenOnly = false, bool joined = false}) => RideMatch(
        rideId: id,
        departureAt: tomorrow730,
        pickupLabel: 'Kicukiro',
        dropoffLabel: 'Kacyiru',
        pickup: const GeoPoint(-1.9706, 30.1035),
        dropoff: const GeoPoint(-1.9355, 30.0937),
        seatsOffered: 3,
        seatsLeft: left,
        fuelCost: 3000,
        shareIfJoin: share,
        womenOnly: womenOnly,
        alreadyJoined: joined,
        pickupWalkM: 120,
        dropoffWalkM: 80,
        driverFirstName: 'Jean',
        carMakeModel: 'Toyota Corolla',
        carColour: 'Silver',
      );

  Future<void> openHome(WidgetTester tester, {FakeNotificationRepository? notifications}) async {
    var picks = 0;
    final container = ProviderContainer(
      overrides: [
        ...fakeServer(FakeAuthRepository(signedIn: true), FakeProfileRepository(firstName: 'Aline'),
            trips: trips, notifications: notifications),
        // The map picker returns Kicukiro, then Kacyiru.
        placePickerProvider.overrideWithValue((context, {required title, start}) async => (picks++).isEven
            ? const PickedPlace(GeoPoint(-1.9618, 30.1011), name: 'Sonatubes')
            : const PickedPlace(GeoPoint(-1.9443, 30.0962), name: 'Kacyiru')),
        dateTimePickersProvider.overrideWithValue((
          date: (context, {required initial, required first, required last}) async => initial,
          time: (context, {required initial}) async => const TimeOfDay(hour: 7, minute: 15),
        )),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester) async {
    await openHome(tester);
    await tap(tester, 'where-to-button');
    expect(find.text('Where to?'), findsOneWidget);
    await tap(tester, 'find-pickup');
    await tap(tester, 'find-dropoff');
    await tap(tester, 'find-time');
    await tap(tester, 'find-rides-button');
  }

  testWidgets('the rider must choose both places before searching', (tester) async {
    await openHome(tester);
    await tap(tester, 'where-to-button');
    await tap(tester, 'find-rides-button');
    expect(find.byKey(const Key('find-missing')), findsOneWidget);
    expect(trips.searches, isEmpty);
  });

  testWidgets('the search sends the places and time, and lists rides along the way', (tester) async {
    trips.matches.addAll([match('r1'), match('r2', share: 1000, womenOnly: true)]);
    await search(tester);
    expect(trips.searches, hasLength(1));
    final s = trips.searches.single;
    expect(s.pickup, const GeoPoint(-1.9618, 30.1011));
    expect(s.dropoff, const GeoPoint(-1.9443, 30.0962));
    expect(formatKigaliTime(s.leaveAt), '07:15');
    expect(find.text('2 rides along your way'), findsOneWidget);
    expect(find.text('Sonatubes → Kacyiru'), findsOneWidget, reason: 'the search is shown above the title');
    expect(find.byKey(const Key('match-r1')), findsOneWidget);
    expect(find.text('750 RWF'), findsOneWidget);
    expect(find.text('Women only'), findsOneWidget);
    expect(find.text('Leaves 07:30'), findsNWidgets(2));
    expect(find.text('2 seats left'), findsNWidgets(2));
  });

  testWidgets('with no rides, the rider is told to try another time', (tester) async {
    await search(tester);
    expect(find.text('No rides found'), findsOneWidget);
    expect(find.byKey(const Key('no-rides-found')), findsOneWidget);
  });

  testWidgets('during the free beta, ride details say there is nothing to pay', (tester) async {
    trips.matches.add(match('r1'));
    await search(tester);
    await tap(tester, 'match-r1');
    expect(find.text('Free during the beta: nothing to pay.'), findsOneWidget);
    expect(find.textContaining('directly after the ride'), findsNothing);
  });

  testWidgets('ride details show the driver, car and fuel share; reserving gives a PIN in Your trips',
      (tester) async {
    trips.collectShares = true; // after the beta
    trips.matches.add(match('r1'));
    await search(tester);
    await tap(tester, 'match-r1');
    expect(find.text('Kicukiro → Kacyiru'), findsOneWidget);
    expect(find.text('Toyota Corolla · Silver'), findsOneWidget);
    final share = tester.widget<Text>(find.byKey(const Key('details-share')));
    expect(share.data, '750 RWF');
    expect(share.style?.fontSize, 40, reason: 'the fuel share is the biggest number');
    expect(find.text('Pay Jean directly after the ride, by MoMo or cash.'), findsOneWidget);

    await tap(tester, 'reserve-seat');
    expect(find.text('Your trips'), findsOneWidget);
    expect(find.byKey(const Key('trip-pin-booking-1')), findsOneWidget);
    expect(find.text('4821'), findsOneWidget);
    expect(find.text('Plate RAD 512 B'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('trip-share-booking-1'))).data, '750 RWF');

    // Back goes home, not to the old search.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rider-card')), findsOneWidget);
  });

  testWidgets('a ride that filled up meanwhile says so and keeps the rider on the details', (tester) async {
    trips.matches.add(match('r1'));
    trips.joinError = const PostgrestException(message: 'This ride is full');
    await search(tester);
    await tap(tester, 'match-r1');
    await tap(tester, 'reserve-seat');
    expect(find.text('This ride is full.'), findsOneWidget);
    expect(find.byKey(const Key('reserve-seat')), findsOneWidget);
  });

  testWidgets('a ride the rider has already joined offers Your trips instead of Reserve seat', (tester) async {
    trips.matches.add(match('r1', joined: true));
    await search(tester);
    expect(find.text('Joined'), findsOneWidget);
    await tap(tester, 'match-r1');
    expect(find.byKey(const Key('reserve-seat')), findsNothing);
    expect(find.byKey(const Key('open-trips')), findsOneWidget);
  });

  testWidgets('Your trips reloads when a notification says the trip has started', (tester) async {
    final notifications = FakeNotificationRepository();
    trips.matches.add(match('r1'));
    await trips.join('r1');
    await openHome(tester, notifications: notifications);
    await tap(tester, 'your-trips-button');
    expect(find.byKey(const Key('leave-booking-1')), findsOneWidget);

    // The driver starts the trip: the database changes the ride and notifies the rider.
    final b = trips.bookings.single;
    trips.bookings[0] = MyBooking(
      bookingId: b.bookingId,
      status: b.status,
      pin: b.pin,
      share: b.share,
      quotedShare: b.quotedShare,
      rideId: b.rideId,
      rideStatus: RideStatus.inProgress,
      departureAt: b.departureAt,
      pickupLabel: b.pickupLabel,
      dropoffLabel: b.dropoffLabel,
      womenOnly: b.womenOnly,
      driverFirstName: b.driverFirstName,
      carMakeModel: b.carMakeModel,
      carColour: b.carColour,
      carPlate: b.carPlate,
    );
    notifications.arrive(NotificationKind.tripStarted, actorName: 'Jean');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('leave-booking-1')), findsNothing,
        reason: 'nobody can leave a trip that has started');
    expect(find.byKey(const Key('trip-stage-booking-1')), findsOneWidget);
  });

  testWidgets('the rider can leave a ride from Your trips', (tester) async {
    trips.matches.add(match('r1'));
    await trips.join('r1');
    await openHome(tester);
    await tap(tester, 'your-trips-button');
    expect(find.byKey(const Key('trip-booking-1')), findsOneWidget);
    await tap(tester, 'leave-booking-1');
    expect(find.text('Leave this ride?'), findsOneWidget);
    await tap(tester, 'confirm-leave');
    expect(trips.left, ['booking-1']);
    expect(find.byKey(const Key('no-trips')), findsOneWidget);
  });
}
