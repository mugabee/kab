import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/driver/driver_repository.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/features/trips/trip_repository.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

void main() {
  final tomorrow = DateTime.now().toUtc().add(const Duration(days: 1));

  RideMatch match({bool requested = false}) => RideMatch(
        rideId: 'ride-1',
        departureAt: tomorrow,
        pickupLabel: 'Kicukiro',
        dropoffLabel: 'Kacyiru',
        pickup: const GeoPoint(-1.9706, 30.1035),
        dropoff: const GeoPoint(-1.9355, 30.0937),
        seatsOffered: 3,
        seatsLeft: 3,
        fuelCost: 3000,
        shareIfJoin: 1500,
        womenOnly: false,
        alreadyJoined: false,
        pickupWalkM: 100,
        dropoffWalkM: 100,
        driverFirstName: 'Jean',
        carMakeModel: 'Toyota Corolla',
        carColour: 'Silver',
        approveRiders: true,
        alreadyRequested: requested,
      );

  Future<ProviderContainer> open(WidgetTester tester,
      {FakeTripRepository? trips, FakeRideRepository? rides, bool driver = false}) async {
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: driver ? 'Jean' : 'Aline'),
        trips: trips,
        rides: rides,
        driver: driver
            ? FakeDriverRepository(application: const DriverApplication(status: DriverStatus.approved, licenceNumber: 'RW-1'))
            : null,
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

  testWidgets('a rider requests a seat from a driver who approves each rider', (tester) async {
    final trips = FakeTripRepository(matches: [match()]);
    final container = await open(tester, trips: trips);
    container.read(routerProvider).push('/find/ride', extra: match());
    await tester.pumpAndSettle();

    expect(find.text('Jean accepts each rider. Send a request; you get your PIN once Jean accepts.'), findsOneWidget);
    await tap(tester, 'details-seats-plus');
    await tap(tester, 'reserve-seat'); // labelled "Request seat"
    expect(trips.requested, [('ride-1', 2)]);
    expect(trips.joinedSeats, isEmpty, reason: 'no booking until Jean accepts');
    expect(find.text('Request sent. Jean will accept or decline it.'), findsOneWidget);
  });

  testWidgets('after asking, ride details say so and offer Your trips', (tester) async {
    final container = await open(tester, trips: FakeTripRepository(matches: [match(requested: true)]));
    container.read(routerProvider).push('/find/ride', extra: match(requested: true));
    await tester.pumpAndSettle();
    expect(find.text('You asked to join. Waiting for Jean.'), findsOneWidget);
    expect(find.byKey(const Key('open-trips')), findsOneWidget);
    expect(find.byKey(const Key('details-seats-plus')), findsNothing);
  });

  testWidgets('Your trips shows a waiting request, which the rider can withdraw', (tester) async {
    final trips = FakeTripRepository()
      ..requests.addAll([
        RideRequest(
          id: 'q1',
          status: RequestStatus.pending,
          seats: 2,
          quotedTotal: 2000,
          rideId: 'ride-1',
          departureAt: tomorrow,
          pickupLabel: 'Kicukiro',
          dropoffLabel: 'Kacyiru',
          driverFirstName: 'Jean',
        ),
        RideRequest(
          id: 'q2',
          status: RequestStatus.declined,
          seats: 1,
          quotedTotal: 1500,
          rideId: 'ride-2',
          departureAt: tomorrow,
          pickupLabel: 'Remera',
          dropoffLabel: 'Town',
          driverFirstName: 'Eric',
        ),
      ]);
    final container = await open(tester, trips: trips);
    container.read(routerProvider).push('/trips');
    await tester.pumpAndSettle();

    expect(find.text('Waiting for Jean to accept'), findsOneWidget);
    expect(find.text('Your travel cost: at most 2,000 RWF for 2 seats'), findsOneWidget);
    expect(find.text("Eric can't take you on this ride."), findsOneWidget);
    expect(find.byKey(const Key('withdraw-q2')), findsNothing);

    await tap(tester, 'withdraw-q1');
    expect(trips.withdrawn, ['q1']);
    expect(find.byKey(const Key('request-q1')), findsNothing);
  });

  testWidgets('the driver sees a request on the ride and accepts it', (tester) async {
    final rides = FakeRideRepository()
      ..myRides.add(MyRide(
        id: 'ride-1',
        departureAt: tomorrow,
        pickupLabel: 'Kicukiro',
        dropoffLabel: 'Kacyiru',
        seats: 3,
        carSeats: 4,
        fuelCost: 3000,
        requestsWaiting: 1,
      ))
      ..joinRequests['ride-1'] = [const JoinRequest(id: 'q1', riderId: 'r1', firstName: 'Aline', seats: 2)];
    final container = await open(tester, rides: rides, driver: true);
    container.read(routerProvider).push('/rides');
    await tester.pumpAndSettle();

    expect(find.text('1 request'), findsOneWidget);
    await tap(tester, 'ride-ride-1');
    expect(find.text('Aline · 2 seats'), findsOneWidget);
    await tap(tester, 'accept-q1');
    expect(rides.decisions, [('q1', true)]);
    expect(find.text('Aline can join. They get their PIN in Your trips.'), findsOneWidget);
  });
}
