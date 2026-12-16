import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/driver/driver_repository.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/features/safety/trip_safety_repository.dart';
import 'package:kab/features/trips/trip_repository.dart';
import 'package:kab/l10n/kigali_time.dart';

import 'fakes.dart';

void main() {
  late FakeRideRepository rides;
  late FakeTripRepository trips;
  late FakeTripSafetyRepository safety;
  late FakeCarTracker tracker;
  late FakePhoneActions phone;

  setUp(() {
    rides = FakeRideRepository();
    trips = FakeTripRepository();
    safety = FakeTripSafetyRepository();
    tracker = FakeCarTracker();
    phone = FakePhoneActions();
  });

  Future<void> open(WidgetTester tester, String button, {bool isAdmin = false}) async {
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Jean', isAdmin: isAdmin),
        driver: FakeDriverRepository(
          application: const DriverApplication(status: DriverStatus.approved, licenceNumber: 'RW-1'),
        ),
        rides: rides,
        trips: trips,
        safetyTrips: safety,
        tracker: tracker,
        phone: phone,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(Key(button)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(button)));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    // Long screens build only what is in view: scroll down until the button exists.
    // Drag on the page's title, not on the map: the map keeps drags for itself.
    for (var i = 0; i < 6 && find.byKey(Key(key)).evaluate().isEmpty; i++) {
      await tester.dragFrom(const Offset(400, 560), const Offset(0, -250)); // below the map
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  // --- The driver ----------------------------------------------------------------------------------

  void aTripLeavingSoon() {
    final departure = DateTime.now().toUtc().add(const Duration(minutes: 10));
    rides.myRides.add(MyRide(
      id: 'r1',
      departureAt: departure,
      pickupLabel: 'Kicukiro',
      dropoffLabel: 'Kacyiru',
      seats: 3,
      carSeats: 4,
      fuelCost: 1200,
      seatsBooked: 1,
      canStartAt: departure.subtract(const Duration(minutes: 15)),
    ));
    rides.riders['r1'] = const [RideRider(bookingId: 'b1', firstName: 'Aline', share: 400)];
  }

  Future<void> startTrip(WidgetTester tester) async {
    await open(tester, 'my-rides-button');
    await tap(tester, 'ride-r1');
    await tap(tester, 'open-trip');
    await tap(tester, 'start-trip');
  }

  testWidgets('during the trip the driver\'s phone shares the car\'s position, and stops at the end',
      (tester) async {
    aTripLeavingSoon();
    await startTrip(tester);
    expect(find.byKey(const Key('car-sharing-on')), findsOneWidget);
    expect(find.byKey(const Key('sos-button')), findsOneWidget, reason: 'SOS in the top bar during the trip');

    tracker.moves.add(const GeoPoint(-1.95, 30.10));
    await tester.pumpAndSettle();
    expect(safety.sent, [const GeoPoint(-1.95, 30.10)]);

    await tap(tester, 'end-trip');
    await tester.tap(find.byKey(const Key('confirm-end-trip')));
    await tester.pumpAndSettle();
    tracker.moves.add(const GeoPoint(-1.96, 30.11));
    await tester.pumpAndSettle();
    expect(safety.sent, hasLength(1), reason: 'no position is sent after the trip');
    expect(find.byKey(const Key('sos-button')), findsNothing);
  });

  testWidgets('without location permission, the driver is told how to share the car', (tester) async {
    aTripLeavingSoon();
    tracker.allowed = false;
    await startTrip(tester);
    expect(find.text('Turn on location for KAB so riders can see the car.'), findsOneWidget);
  });

  // --- The rider -----------------------------------------------------------------------------------

  MyBooking booking({RideStatus status = RideStatus.inProgress}) => MyBooking(
    bookingId: 'b1',
    status: BookingStatus.booked,
    pin: '1234',
    share: 400,
    quotedShare: 400,
    rideId: 'r1',
    rideStatus: status,
    departureAt: DateTime.now().toUtc().add(const Duration(minutes: 5)),
    pickupLabel: 'Kicukiro',
    dropoffLabel: 'Kacyiru',
    womenOnly: false,
    driverFirstName: 'Jean',
    carMakeModel: 'Toyota Corolla',
    carColour: 'Silver',
    carPlate: 'RAD 512 B',
    driverId: 'driver-jean',
  );

  testWidgets('a rider follows the car live once the trip has started', (tester) async {
    trips.bookings.add(booking());
    await open(tester, 'your-trips-button');
    expect(find.text('Follow the car'), findsOneWidget);
    await tap(tester, 'follow-b1');
    expect(find.text('Waiting for Jean’s phone to share the car’s position.'), findsOneWidget);
    expect(find.text('Plate RAD 512 B'), findsOneWidget);

    final seen = DateTime.now().toUtc();
    safety.cars.add(CarPosition(point: const GeoPoint(-1.95, 30.10), at: seen));
    await tester.pumpAndSettle();
    expect(find.text('Car seen at ${formatKigaliTime(seen)}'), findsOneWidget);
  });

  testWidgets('before the trip starts, the card offers to share the trip', (tester) async {
    trips.bookings.add(booking(status: RideStatus.scheduled));
    await open(tester, 'your-trips-button');
    expect(find.text('Share trip'), findsOneWidget);
    await tap(tester, 'follow-b1');
    expect(find.text('You will see the car here once the trip starts.'), findsOneWidget);
  });

  testWidgets('Share trip sends a private link with the phone\'s share sheet', (tester) async {
    trips.bookings.add(booking());
    await open(tester, 'your-trips-button');
    await tap(tester, 'follow-b1');
    await tap(tester, 'share-trip');
    expect(phone.shared.single,
        'I am on a KAB trip. Follow it here until I arrive: https://kab.example/trip-share?t=abc&lang=en');
  });

  testWidgets('SOS alerts KAB and calls 112, after one confirmation', (tester) async {
    trips.bookings.add(booking());
    await open(tester, 'your-trips-button');
    await tap(tester, 'follow-b1');

    await tap(tester, 'sos-button');
    expect(find.text('Call 112 and alert KAB?'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(phone.calls112, 0, reason: '"Not now" does nothing');

    await tap(tester, 'sos-button');
    await tester.tap(find.byKey(const Key('sos-confirm')));
    await tester.pumpAndSettle();
    expect(safety.sos.single.rideId, 'r1');
    expect(safety.sos.single.at, const GeoPoint(-1.9441, 30.0619), reason: "the phone's position is sent");
    expect(phone.calls112, 1);
    expect(find.text('KAB’s team has been alerted.'), findsOneWidget);
  });

  testWidgets('if KAB cannot be alerted, SOS still calls 112 and says so', (tester) async {
    trips.bookings.add(booking());
    safety.sosError = Exception('offline');
    await open(tester, 'your-trips-button');
    await tap(tester, 'follow-b1');
    await tap(tester, 'sos-button');
    await tester.tap(find.byKey(const Key('sos-confirm')));
    await tester.pumpAndSettle();
    expect(phone.calls112, 1);
    expect(find.text('KAB could not be alerted. Call 112 if you have not.'), findsOneWidget);
  });

  // --- Admins ----------------------------------------------------------------------------------------

  testWidgets('admins see SOS alerts first, open the map and resolve them', (tester) async {
    safety.alerts.add(SosAlert(
      id: 'a1',
      createdAt: DateTime.now().toUtc(),
      firstName: 'Aline',
      phone: '+250780000001',
      rideLabel: 'Kicukiro → Kacyiru',
      point: const GeoPoint(-1.95, 30.1),
    ));
    await open(tester, 'reports-card', isAdmin: true);
    expect(find.text('SOS alerts'), findsOneWidget);
    expect(find.text('+250780000001'), findsOneWidget);
    await tap(tester, 'sos-map-a1');
    expect(phone.opened.single.toString(), 'https://www.google.com/maps/search/?api=1&query=-1.95%2C30.1');
    await tap(tester, 'sos-resolve-a1');
    expect(safety.resolved, ['a1']);
    expect(find.text('SOS alerts'), findsNothing);
  });

  test('SOS phone numbers get their "+" back, so they dial from any phone', () {
    SosAlert alert(String? phone) =>
        SosAlert.fromJson({'alert_id': 'a', 'created_at': '2026-12-16T20:00:00Z', 'first_name': 'A', 'phone': phone});
    expect(alert('250780000003').phone, '+250780000003');
    expect(alert('+250780000003').phone, '+250780000003');
    expect(alert(null).phone, isNull);
  });

  testWidgets('an SOS opened from its notification shows, even if Home loaded before it', (tester) async {
    // Home loads the (empty) list of alerts first...
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Aline', isAdmin: true),
        safetyTrips: safety,
        phone: phone,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reports-card')), findsOneWidget);

    // ...then someone presses SOS, and the admin taps the notification (which opens the
    // Reports screen directly, without the Home card).
    safety.alerts.add(SosAlert(id: 'a2', createdAt: DateTime.now().toUtc(), firstName: 'Eric'));
    GoRouter.of(tester.element(find.byKey(const Key('reports-card')))).push('/admin/reports');
    await tester.pumpAndSettle();
    expect(find.text('SOS alerts'), findsOneWidget);
    expect(find.byKey(const Key('sos-a2')), findsOneWidget);
  });
}
