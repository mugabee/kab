import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/driver/driver_repository.dart';
import 'package:kab/features/ratings/rating_widgets.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/features/trips/trip_repository.dart';
import 'package:kab/l10n/app_localizations.dart';

import 'fakes.dart';

void main() {
  late FakeRideRepository rides;
  late FakeTripRepository trips;
  late FakeRatingRepository ratings;

  setUp(() {
    rides = FakeRideRepository();
    trips = FakeTripRepository();
    ratings = FakeRatingRepository();
  });

  Future<void> open(WidgetTester tester, String button) async {
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Jean'),
        driver: FakeDriverRepository(
          application: const DriverApplication(status: DriverStatus.approved, licenceNumber: 'RW-1'),
        ),
        rides: rides,
        trips: trips,
        ratings: ratings,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(button)));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Future<void> rate(WidgetTester tester, String key, int stars, {String? comment}) async {
    await tap(tester, key);
    final send = find.byKey(const Key('send-rating'));
    expect(tester.widget<FilledButton>(send).onPressed, isNull, reason: 'no stars chosen yet');
    await tester.tap(find.byKey(Key('star-$stars')));
    await tester.pumpAndSettle();
    expect(find.text('$stars stars'), findsOneWidget);
    if (comment != null) await tester.enterText(find.byKey(const Key('rate-comment')), comment);
    await tester.tap(send);
    await tester.pumpAndSettle();
  }

  MyBooking booking({bool boarded = true, int? myStars}) => MyBooking(
    bookingId: 'b1',
    status: BookingStatus.booked,
    pin: '1234',
    share: 0,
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
    boarded: boarded,
    finalShare: boarded ? 0 : null,
    driverId: 'driver-jean',
    driverRating: 4.75,
    driverRatingCount: 12,
    myStars: myStars,
  );

  testWidgets('a rider who was on board rates the driver after the trip', (tester) async {
    trips.bookings.add(booking());
    await open(tester, 'your-trips-button');
    expect(find.text('4.8 · 12'), findsOneWidget, reason: "the driver's average, one decimal");
    await rate(tester, 'rate-b1', 4, comment: '  Calm and on time ');
    expect(ratings.sent.single, (rideId: 'r1', personId: 'driver-jean', stars: 4, comment: 'Calm and on time'));
    expect(find.text('Thank you. Your rating was saved.'), findsOneWidget);
  });

  testWidgets('a rider who already rated sees their stars, not the button', (tester) async {
    trips.bookings.add(booking(myStars: 5));
    await open(tester, 'your-trips-button');
    expect(find.byKey(const Key('rate-b1')), findsNothing);
    expect(find.text('You gave 5 stars'), findsOneWidget);
  });

  testWidgets('a rider who never boarded cannot rate', (tester) async {
    trips.bookings.add(booking(boarded: false));
    await open(tester, 'your-trips-button');
    expect(find.byKey(const Key('rate-b1')), findsNothing);
  });

  testWidgets('after the trip, the driver rates riders who were on board only', (tester) async {
    final departure = DateTime.now().toUtc().subtract(const Duration(hours: 1));
    rides.myRides.add(MyRide(
      id: 'r1',
      departureAt: departure,
      pickupLabel: 'Kicukiro',
      dropoffLabel: 'Kacyiru',
      seats: 3,
      carSeats: 4,
      fuelCost: 1200,
      seatsBooked: 2,
      stage: TripStage.completed,
      canStartAt: departure.subtract(const Duration(minutes: 15)),
    ));
    rides.riders['r1'] = const [
      RideRider(bookingId: 'b1', firstName: 'Aline', share: 400, riderId: 'rider-aline', rating: 5, ratingCount: 3),
      RideRider(bookingId: 'b2', firstName: 'Eric', share: 400, riderId: 'rider-eric'),
    ];
    rides.boarded.add('b1');
    rides.finalShares['b1'] = 0;
    await open(tester, 'my-rides-button');
    await tap(tester, 'ride-r1');
    expect(find.text('Your trip'), findsOneWidget);
    expect(find.text('5.0 · 3'), findsOneWidget);
    expect(find.text('New'), findsOneWidget, reason: 'Eric has no rating yet');
    expect(find.byKey(const Key('rate-b2')), findsNothing, reason: 'Eric did not board');
    await rate(tester, 'rate-b1', 5);
    expect(ratings.sent.single.personId, 'rider-aline');
    expect(ratings.sent.single.stars, 5);
    expect(ratings.sent.single.comment, isNull);
  });

  testWidgets('a rating shows one decimal, and "New" before the first one', (tester) async {
    Future<void> show(Widget w) => tester.pumpWidget(MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: w),
        ));
    await show(const RatingLabel(average: 4.25, count: 8));
    await tester.pumpAndSettle();
    expect(find.text('4.3 · 8'), findsOneWidget);
    await show(const RatingLabel(average: null, count: 0));
    await tester.pumpAndSettle();
    expect(find.text('New'), findsOneWidget);
  });
}
