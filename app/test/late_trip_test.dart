import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/trips/trip_repository.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

/// A driver who starts late must not cost the rider their PIN.
void main() {
  MyBooking booking({
    required Duration leavesIn,
    RideStatus ride = RideStatus.scheduled,
    BookingStatus status = BookingStatus.booked,
  }) => MyBooking(
    bookingId: 'b1',
    status: status,
    pin: '4821',
    share: 500,
    quotedShare: 500,
    rideId: 'r1',
    rideStatus: ride,
    departureAt: DateTime.now().toUtc().add(leavesIn),
    pickupLabel: 'Kicukiro',
    dropoffLabel: 'Kacyiru',
    womenOnly: false,
    driverFirstName: 'Jean',
    carMakeModel: 'Toyota Noah',
    carColour: 'Silver',
    carPlate: 'RAD 512 B',
  );

  Future<void> openTrips(WidgetTester tester, MyBooking b) async {
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Aline'),
        trips: FakeTripRepository()..bookings.add(b),
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    container.read(routerProvider).push('/trips');
    await tester.pumpAndSettle();
  }

  testWidgets('the driver is late: the PIN stays, and the rider sees why they wait', (tester) async {
    await openTrips(tester, booking(leavesIn: const Duration(minutes: -20)));
    expect(find.text('Coming up'), findsOneWidget);
    expect(find.text('4821'), findsOneWidget);
    expect(find.text('Waiting for Jean to start the trip'), findsOneWidget);
    expect(find.byKey(const Key('leave-b1')), findsOneWidget, reason: 'the rider can give up waiting');
  });

  testWidgets('before the departure time, nothing says the driver is late', (tester) async {
    await openTrips(tester, booking(leavesIn: const Duration(minutes: 20)));
    expect(find.text('4821'), findsOneWidget);
    expect(find.byKey(const Key('trip-late-b1')), findsNothing);
  });

  test('a trip that ended, was cancelled or left is not coming up', () {
    const ago = Duration(hours: -1);
    expect(booking(leavesIn: ago, ride: RideStatus.completed).upcoming, isFalse);
    expect(booking(leavesIn: ago, ride: RideStatus.cancelled).upcoming, isFalse);
    expect(booking(leavesIn: ago, status: BookingStatus.cancelled).upcoming, isFalse);
    expect(booking(leavesIn: ago, ride: RideStatus.inProgress).upcoming, isTrue);
  });
}
