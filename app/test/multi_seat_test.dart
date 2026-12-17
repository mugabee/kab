import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'package:kab/app.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/features/trips/trip_repository.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

void main() {
  // 4 seats, one taken, so 3 free; fuel cost 4,000 RWF. One more seat: 3 people share
  // (the driver, the rider already on it, and this one) → 1,300 each (rounded down to 50).
  RideMatch ride({int left = 3}) => RideMatch(
        rideId: 'ride-1',
        departureAt: DateTime.now().toUtc().add(const Duration(days: 1)),
        pickupLabel: 'Kicukiro',
        dropoffLabel: 'Kacyiru',
        pickup: const GeoPoint(-1.9706, 30.1035),
        dropoff: const GeoPoint(-1.9355, 30.0937),
        seatsOffered: 4,
        seatsLeft: left,
        fuelCost: 4000,
        shareIfJoin: 1300,
        womenOnly: false,
        alreadyJoined: false,
        pickupWalkM: 100,
        dropoffWalkM: 100,
        driverFirstName: 'Jean',
        carMakeModel: 'Toyota Noah',
        carColour: 'Silver',
      );

  Future<FakeTripRepository> open(WidgetTester tester, RideMatch match) async {
    final trips = FakeTripRepository(matches: [match]);
    final container = ProviderContainer(
      overrides: fakeServer(FakeAuthRepository(signedIn: true), FakeProfileRepository(firstName: 'Aline'), trips: trips),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    container.read(routerProvider).push('/find/ride', extra: match);
    await tester.pumpAndSettle();
    return trips;
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  String text(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(Key(key))).data!;

  testWidgets('a rider reserves 2 seats: the total and the price per seat come from the server', (tester) async {
    final trips = await open(tester, ride());
    expect(text(tester, 'details-share'), '1,300 RWF');
    expect(find.byKey(const Key('details-per-seat')), findsNothing);

    await tap(tester, 'details-seats-plus');
    // 2 seats: 4 people share 4,000 → 1,000 each, 2,000 in total.
    expect(text(tester, 'details-seats-value'), '2');
    expect(text(tester, 'details-share'), '2,000 RWF');
    expect(text(tester, 'details-per-seat'), 'For 2 seats · 1,000 RWF each');

    await tap(tester, 'details-seats-plus');
    await tap(tester, 'details-seats-plus'); // only 3 are left
    expect(text(tester, 'details-seats-value'), '3');
    await tap(tester, 'details-seats-minus');

    await tap(tester, 'reserve-seat');
    expect(trips.joinedSeats, [2]);
    expect(trips.bookings.single.seats, 2);
  });

  testWidgets('with one seat left there is no seat picker', (tester) async {
    await open(tester, ride(left: 1));
    expect(find.byKey(const Key('details-seats-plus')), findsNothing);
  });

  testWidgets('if seats were taken meanwhile, the rider is asked to choose fewer', (tester) async {
    final trips = await open(tester, ride());
    trips.joinError = const PostgrestException(message: 'Only 1 seats left on this ride', code: '23514');
    await tap(tester, 'details-seats-plus');
    await tap(tester, 'reserve-seat');
    expect(find.text('Not that many seats are left. Choose fewer.'), findsOneWidget);
  });
}
