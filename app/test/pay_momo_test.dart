import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/driver/driver_repository.dart';
import 'package:kab/features/driver/payout_repository.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/features/trips/pay_options.dart';
import 'package:kab/features/trips/trip_repository.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

void main() {
  late FakeTripRepository trips;
  late FakePayoutRepository payouts;
  late FakePhoneActions phone;

  MyBooking owing({String? riderPaidMethod}) => MyBooking(
        bookingId: 'b1',
        status: BookingStatus.booked,
        pin: '1234',
        share: 400,
        quotedShare: 400,
        rideId: 'r1',
        rideStatus: RideStatus.completed,
        departureAt: DateTime.now().toUtc().subtract(const Duration(hours: 1)),
        pickupLabel: 'Kicukiro',
        dropoffLabel: 'Kacyiru',
        womenOnly: false,
        driverFirstName: 'Jean',
        carMakeModel: 'Toyota Corolla',
        carColour: 'Silver',
        carPlate: 'RAD 512 B',
        boarded: true,
        finalShare: 400,
        collectShares: true,
        riderPaidMethod: riderPaidMethod,
      );

  setUp(() {
    trips = FakeTripRepository();
    payouts = FakePayoutRepository();
    phone = FakePhoneActions();
    payouts.options['b1'] = const [
      PayoutAccount(kind: PayoutKind.momo, accountName: 'Jean Habimana', accountNumber: '0781234567'),
      PayoutAccount(kind: PayoutKind.cash),
    ];
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Aline'),
        trips: trips,
        payouts: payouts,
        phone: phone,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('your-trips-button')));
    await tester.pumpAndSettle();
  }

  test('the MoMo code sends the amount to an MTN number only', () {
    expect(momoPayCode('078 123 4567', 400), '*182*1*1*0781234567*400#');
    expect(momoPayCode('+250791234567', 1500), '*182*1*1*0791234567*1500#');
    expect(momoPayCode('0721234567', 400), isNull, reason: 'Airtel numbers are not MTN MoMo');
    expect(momoPayCode('12345', 400), isNull);
  });

  testWidgets('on Android, Pay with MoMo opens the phone app with the code', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    trips.bookings.add(owing());
    await open(tester);
    await tester.tap(find.byKey(const Key('pay-momo-0781234567')));
    await tester.pumpAndSettle();
    expect(phone.opened.single, Uri(scheme: 'tel', path: '*182*1*1*0781234567*400#'));
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('on iPhone, Pay with MoMo copies the code instead', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    trips.bookings.add(owing());
    await open(tester);
    await tester.tap(find.byKey(const Key('pay-momo-0781234567')));
    await tester.pumpAndSettle();
    expect(phone.opened, isEmpty);
    expect(copied, '*182*1*1*0781234567*400#');
    expect(find.textContaining('MoMo code copied'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets("I've paid asks how, then tells the driver", (tester) async {
    trips.bookings.add(owing());
    await open(tester);
    await tester.tap(find.byKey(const Key('i-paid-b1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('i-paid-momo')));
    await tester.pumpAndSettle();
    expect(trips.saidPaid, [('b1', 'momo')]);
    expect(find.textContaining('Jean was told'), findsOneWidget);
  });

  testWidgets('after saying it, the rider sees it waits for the driver', (tester) async {
    trips.bookings.add(owing(riderPaidMethod: 'cash'));
    await open(tester);
    expect(find.text('You said you paid by Cash. Waiting for Jean to confirm.'), findsOneWidget);
    expect(find.text('Change how I paid'), findsOneWidget);
  });

  testWidgets('the driver sees that a rider says they paid', (tester) async {
    final rides = FakeRideRepository();
    final departure = DateTime.now().toUtc().subtract(const Duration(hours: 1));
    rides.myRides.add(MyRide(
      id: 'r1',
      departureAt: departure,
      pickupLabel: 'Kicukiro',
      dropoffLabel: 'Kacyiru',
      seats: 3,
      carSeats: 4,
      fuelCost: 1200,
      seatsBooked: 1,
      stage: TripStage.completed,
      canStartAt: departure,
    ));
    rides.riders['r1'] = const [
      RideRider(bookingId: 'b1', firstName: 'Aline', share: 400, riderPaidMethod: 'momo'),
    ];
    rides.boarded.add('b1');
    rides.finalShares['b1'] = 400;
    rides.collectShares = true;
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Jean'),
        driver: FakeDriverRepository(
          application: const DriverApplication(status: DriverStatus.approved, licenceNumber: 'RW-1'),
        ),
        rides: rides,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    container.read(routerProvider).push('/drive/r1');
    await tester.pumpAndSettle();
    expect(find.text('Aline says they paid by MoMo. Check, then confirm below.'), findsOneWidget);
    expect(find.byKey(const Key('paid-momo-b1')), findsOneWidget, reason: 'the driver still confirms');
  });
}
