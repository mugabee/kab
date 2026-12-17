import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/driver/driver_repository.dart';
import 'package:kab/features/driver/payout_repository.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/features/trips/trip_repository.dart';

import 'fakes.dart';

void main() {
  late FakeRideRepository rides;
  late FakeTripRepository trips;
  late FakePayoutRepository payouts;

  // A ride leaving in 10 minutes (it can be started) with Aline and Eric on it.
  setUp(() {
    rides = FakeRideRepository();
    trips = FakeTripRepository();
    payouts = FakePayoutRepository();
    final departure = DateTime.now().toUtc().add(const Duration(minutes: 10));
    rides.myRides.add(
      MyRide(
        id: 'r1',
        departureAt: departure,
        pickupLabel: 'Kicukiro',
        dropoffLabel: 'Kacyiru',
        seats: 3,
        carSeats: 4,
        fuelCost: 1200,
        seatsBooked: 2,
        canStartAt: departure.subtract(const Duration(minutes: 15)),
      ),
    );
    rides.riders['r1'] = const [
      RideRider(bookingId: 'b1', firstName: 'Aline', share: 400),
      RideRider(bookingId: 'b2', firstName: 'Eric', share: 400),
    ];
    rides.pins.addAll({'b1': '1234', 'b2': '5678'});
  });

  Future<void> open(WidgetTester tester, {String path = '/rides'}) async {
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Jean'),
        driver: FakeDriverRepository(
          application: const DriverApplication(
            status: DriverStatus.approved,
            licenceNumber: 'RW-1',
          ),
        ),
        rides: rides,
        trips: trips,
        payouts: payouts,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const KabApp()),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        Key(path == '/rides' ? 'my-rides-button' : 'your-trips-button'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Future<void> startTrip(WidgetTester tester) async {
    await open(tester);
    expect(find.text('Ready to start'), findsOneWidget);
    await tap(tester, 'ride-r1');
    await tap(tester, 'open-trip');
    expect(find.text('Your trip'), findsOneWidget);
    await tap(tester, 'start-trip');
  }

  Future<void> board(WidgetTester tester, String booking, String pin) async {
    await tap(tester, 'board-$booking');
    await tester.enterText(find.byKey(const Key('pin-field')), pin);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('board-confirm')));
    await tester.pumpAndSettle();
  }

  Future<void> endTrip(WidgetTester tester) async {
    await tap(tester, 'end-trip');
    await tester.tap(find.byKey(const Key('confirm-end-trip')));
    await tester.pumpAndSettle();
  }

  testWidgets('the driver starts the trip and boards riders with their PIN', (
    tester,
  ) async {
    await startTrip(tester);
    expect(rides.stages['r1'], TripStage.inProgress);
    expect(find.text('On the way'), findsOneWidget);

    await board(tester, 'b1', '9999');
    expect(find.text('Wrong PIN. Check it with Aline.'), findsOneWidget);
    expect(rides.boarded, isEmpty);

    await tester.enterText(find.byKey(const Key('pin-field')), '1234');
    await tester.pumpAndSettle();
    expect(
      find.text('Wrong PIN. Check it with Aline.'),
      findsNothing,
      reason: 'typing clears the old message',
    );
    await tester.tap(find.byKey(const Key('board-confirm')));
    await tester.pumpAndSettle();
    expect(rides.boarded, {'b1'});
    expect(
      find.descendant(
        of: find.byKey(const Key('trip-rider-b1')),
        matching: find.text('On board'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('board-b1')), findsNothing);
    expect(
      find.byKey(const Key('board-b2')),
      findsOneWidget,
      reason: 'Eric is not on board yet',
    );
  });

  testWidgets('during the free beta, ending the trip asks nobody to pay', (
    tester,
  ) async {
    await startTrip(tester);
    await board(tester, 'b1', '1234');
    await endTrip(tester);
    expect(rides.stages['r1'], TripStage.completed);
    expect(find.text('Trip ended'), findsOneWidget);
    expect(find.byKey(const Key('trip-ended-note')), findsOneWidget);
    expect(find.text('Free during the beta: nothing to pay.'), findsOneWidget);
    expect(find.byKey(const Key('paid-momo-b1')), findsNothing);
    expect(
      find.text('Did not board'),
      findsOneWidget,
      reason: 'Eric is a no-show',
    );
  });

  testWidgets('when shares are collected, the driver marks each payment', (
    tester,
  ) async {
    rides.collectShares = true;
    await startTrip(tester);
    await board(tester, 'b1', '1234');
    await board(tester, 'b2', '5678');
    await endTrip(tester);
    expect(find.text('400 RWF'), findsNWidgets(2));

    await tap(tester, 'paid-momo-b1');
    expect(rides.paid, {'b1': 'momo'});
    expect(find.text('Paid · MoMo'), findsOneWidget);
    await tap(tester, 'paid-bank-b2');
    expect(rides.paid, {'b1': 'momo', 'b2': 'bank'});
    expect(find.text('Paid · Bank'), findsOneWidget);
  });

  testWidgets('a trip that charged shares keeps its payment note after the setting changes', (tester) async {
    rides.collectShares = true;
    await startTrip(tester);
    await board(tester, 'b1', '1234');
    await endTrip(tester);
    rides.collectShares = false; // an admin switches back to free rides later
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Ended'), findsOneWidget, reason: 'Your rides reloads after the trip screen');
    await tap(tester, 'ride-r1');
    expect(find.text('Free during the beta: nothing to pay.'), findsNothing);
    expect(find.byKey(const Key('paid-momo-b1')), findsOneWidget, reason: 'Aline still owes 400 RWF');
  });


  testWidgets('a ride far in the future cannot be started yet', (tester) async {
    final later = DateTime.now().toUtc().add(const Duration(days: 1));
    rides.myRides
      ..clear()
      ..add(
        MyRide(
          id: 'r2',
          departureAt: later,
          pickupLabel: 'Kicukiro',
          dropoffLabel: 'Kacyiru',
          seats: 3,
          carSeats: 4,
          fuelCost: 1200,
          canStartAt: later.subtract(const Duration(minutes: 15)),
        ),
      );
    await open(tester);
    expect(find.text('Ready to start'), findsNothing);
    await tap(tester, 'ride-r2');
    expect(find.byKey(const Key('open-trip')), findsNothing);
  });

  MyBooking booking({
    required RideStatus rideStatus,
    bool boarded = false,
    int? finalShare,
    String? paidMethod,
    bool collect = true,
  }) => MyBooking(
    bookingId: 'b1',
    status: BookingStatus.booked,
    pin: '1234',
    share: finalShare ?? 400,
    quotedShare: 400,
    rideId: 'r1',
    rideStatus: rideStatus,
    departureAt: DateTime.now().toUtc().subtract(const Duration(minutes: 5)),
    pickupLabel: 'Kicukiro',
    dropoffLabel: 'Kacyiru',
    womenOnly: false,
    driverFirstName: 'Jean',
    carMakeModel: 'Toyota Corolla',
    carColour: 'Silver',
    carPlate: 'RAD 512 B',
    boarded: boarded,
    finalShare: finalShare,
    paidMethod: paidMethod,
    collectShares: collect,
  );

  testWidgets('a rider sees the trip has started, and cannot leave any more', (
    tester,
  ) async {
    trips.bookings.add(booking(rideStatus: RideStatus.inProgress));
    await open(tester, path: '/trips');
    expect(
      find.text('Your trip has started. Show Jean your PIN.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('leave-b1')), findsNothing);
    expect(find.byKey(const Key('trip-pin-b1')), findsOneWidget);
  });

  testWidgets('after the trip, a rider on board sees what to pay the driver', (
    tester,
  ) async {
    trips.bookings.add(
      booking(rideStatus: RideStatus.completed, boarded: true, finalShare: 400),
    );
    payouts.options['b1'] = const [
      PayoutAccount(
        kind: PayoutKind.momo,
        accountName: 'Jean Habimana',
        accountNumber: '0781234567',
      ),
      PayoutAccount(
        kind: PayoutKind.bank,
        bankName: 'Bank of Kigali',
        accountName: 'Jean Habimana',
        accountNumber: '00012345678',
      ),
      PayoutAccount(kind: PayoutKind.cash),
    ];
    await open(tester, path: '/trips');
    expect(find.text('Pay Jean 400 RWF directly.'), findsOneWidget);
    expect(find.text('Ways to pay Jean'), findsOneWidget);
    expect(find.text('MoMo · 078 123 4567'), findsOneWidget);
    expect(find.text('Bank of Kigali · 00012345678'), findsOneWidget);
    expect(find.byKey(const Key('pay-option-cash-cash')), findsOneWidget);
  });

  testWidgets('a paid trip says so', (tester) async {
    trips.bookings.add(
      booking(
        rideStatus: RideStatus.completed,
        boarded: true,
        finalShare: 400,
        paidMethod: 'momo',
      ),
    );
    await open(tester, path: '/trips');
    expect(find.text('Paid 400 RWF · MoMo'), findsOneWidget);
  });

  testWidgets('a rider who did not board owes nothing', (tester) async {
    trips.bookings.add(booking(rideStatus: RideStatus.completed));
    await open(tester, path: '/trips');
    expect(find.text('You did not board. Nothing to pay.'), findsOneWidget);
  });
}
