import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'package:kab/app.dart';
import 'package:kab/features/driver/driver_repository.dart';
import 'package:kab/features/rides/my_rides_screen.dart';
import 'package:kab/features/rides/post_ride_screen.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/l10n/kigali_time.dart';

import 'fakes.dart';

const _names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

void main() {
  test('weekdays are written briefly', () {
    expect(formatDays({1, 2, 3, 4, 5}, _names, 'Every day'), 'Mon–Fri');
    expect(formatDays({1, 3, 5}, _names, 'Every day'), 'Mon, Wed, Fri');
    expect(formatDays({6, 7}, _names, 'Every day'), 'Sat, Sun');
    expect(formatDays({1, 2, 3, 4, 5, 6, 7}, _names, 'Every day'), 'Every day');
  });

  late FakeRideRepository rides;
  late DateTime tomorrow8; // tomorrow 08:00 Kigali, in UTC
  late DateTime pickedDate;
  late TimeOfDay pickedTime;

  setUp(() {
    rides = FakeRideRepository();
    final t = nowInKigali().add(const Duration(days: 1));
    tomorrow8 = kigaliToUtc(DateTime(t.year, t.month, t.day), 8, 0);
    pickedDate = DateTime(t.year, t.month, t.day);
    pickedTime = const TimeOfDay(hour: 9, minute: 30);
  });

  MyRide ride(String id, {String? seriesId, int seats = 3, int booked = 0, Duration later = Duration.zero}) => MyRide(
        id: id,
        departureAt: tomorrow8.add(later),
        pickupLabel: 'Kicukiro',
        dropoffLabel: 'Kacyiru',
        seats: seats,
        carSeats: 4,
        fuelCost: 3000,
        seatsBooked: booked,
        seriesId: seriesId,
      );

  const weekdays = MySeries(
    id: 'series-1',
    pickupLabel: 'Kimironko',
    dropoffLabel: 'Town',
    days: {1, 2, 3, 4, 5},
    hour: 7,
    minute: 0,
  );

  Future<void> openMyRides(WidgetTester tester) async {
    final container = ProviderContainer(
      overrides: [
        ...fakeServer(
          FakeAuthRepository(signedIn: true),
          FakeProfileRepository(firstName: 'Jean'),
          driver: FakeDriverRepository(
            application: const DriverApplication(status: DriverStatus.approved, licenceNumber: 'RW-1'),
          ),
          rides: rides,
        ),
        dateTimePickersProvider.overrideWithValue((
          date: (context, {required initial, required first, required last}) async => pickedDate,
          time: (context, {required initial}) async => pickedTime,
        )),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('my-rides-button')));
    await tester.pumpAndSettle();
    expect(find.text('Your rides'), findsOneWidget);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('with no rides, the driver is invited to post one', (tester) async {
    await openMyRides(tester);
    expect(find.byKey(const Key('no-rides')), findsOneWidget);
    await tester.tap(find.text('Post a ride').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('post-ride-form')), findsOneWidget);
  });

  testWidgets('upcoming rides are listed with seats, fuel cost and their repeating ride', (tester) async {
    rides.myRides.addAll([ride('a'), ride('b', seriesId: 'series-1', later: const Duration(days: 1))]);
    rides.mySeries.add(weekdays);
    await openMyRides(tester);
    expect(find.byKey(const Key('ride-a')), findsOneWidget);
    expect(find.byKey(const Key('ride-b')), findsOneWidget);
    expect(find.text('Kicukiro → Kacyiru'), findsNWidgets(2));
    expect(find.text('3 seats'), findsNWidgets(2));
    expect(find.text('Trip cost 3,000 RWF'), findsNWidgets(2));
    expect(find.text('Every Mon–Fri'), findsOneWidget, reason: 'only ride b repeats');
    expect(find.text('Mon–Fri · 07:00'), findsOneWidget);
  });

  testWidgets('the driver changes the seats and time of a one-off ride', (tester) async {
    rides.myRides.add(ride('a'));
    await openMyRides(tester);
    await tap(tester, 'ride-a');
    expect(tester.widget<FilledButton>(find.byKey(const Key('save-ride'))).onPressed, isNull,
        reason: 'nothing changed yet');
    await tap(tester, 'edit-seats-minus');
    expect(find.text('2'), findsOneWidget);
    await tap(tester, 'edit-time');
    await tap(tester, 'save-ride');

    expect(rides.updates.single.seats, 2);
    expect(rides.updates.single.departureAt, kigaliToUtc(pickedDate, 9, 30));
    expect(find.text('Changes saved'), findsOneWidget);
    expect(find.text('2 seats'), findsOneWidget, reason: 'the list reloads');
  });

  testWidgets('the driver sees who joined, and can\'t offer fewer seats than that', (tester) async {
    rides.myRides.add(ride('a', booked: 2));
    rides.riders['a'] = const [
      RideRider(bookingId: 'b1', firstName: 'Rose', share: 750),
      RideRider(bookingId: 'b2', firstName: 'Remy', share: 750),
    ];
    await openMyRides(tester);
    expect(find.text('2 of 3 seats taken'), findsOneWidget);
    await tap(tester, 'ride-a');
    expect(find.text('Riders who joined'), findsOneWidget);
    expect(find.text('Rose'), findsOneWidget);
    expect(find.text('Remy'), findsOneWidget);
    expect(find.text('Travel cost 750 RWF'), findsNWidgets(2));
    await tap(tester, 'edit-seats-minus'); // 3 -> 2
    expect(tester.widget<IconButton>(find.byKey(const Key('edit-seats-minus'))).onPressed, isNull,
        reason: 'two riders have joined');
  });

  testWidgets('cancelling a ride with riders says they will see it', (tester) async {
    rides.myRides.add(ride('a', booked: 1));
    await openMyRides(tester);
    await tap(tester, 'ride-a');
    await tap(tester, 'cancel-ride');
    expect(find.textContaining('The riders who joined will see that the ride is cancelled.'), findsOneWidget);
  });

  testWidgets('seats stop at the car\'s passenger seats', (tester) async {
    rides.myRides.add(ride('a', seats: 4));
    await openMyRides(tester);
    await tap(tester, 'ride-a');
    expect(tester.widget<IconButton>(find.byKey(const Key('edit-seats-plus'))).onPressed, isNull);
  });

  testWidgets('a repeating ride\'s time can\'t be changed on its own', (tester) async {
    rides.myRides.add(ride('b', seriesId: 'series-1'));
    rides.mySeries.add(weekdays);
    await openMyRides(tester);
    await tap(tester, 'ride-b');
    expect(find.byKey(const Key('series-time-note')), findsOneWidget);
    expect(find.byKey(const Key('edit-time')), findsNothing);
    expect(find.byKey(const Key('edit-date')), findsNothing);
    await tap(tester, 'edit-seats-plus');
    await tap(tester, 'save-ride');
    expect(rides.updates.single.seats, 4);
    expect(rides.updates.single.departureAt, isNull, reason: 'only the seats are sent');
  });

  testWidgets('a time too soon is explained', (tester) async {
    rides.myRides.add(ride('a'));
    rides.updateError = const PostgrestException(message: 'Departure must be at least 30 minutes from now', code: '23514');
    await openMyRides(tester);
    await tap(tester, 'ride-a');
    await tap(tester, 'edit-time');
    await tap(tester, 'save-ride');
    expect(find.text('Choose a time at least 30 minutes from now.'), findsOneWidget);
  });

  testWidgets('cancelling asks first, and keeping the ride changes nothing', (tester) async {
    rides.myRides.add(ride('a'));
    await openMyRides(tester);
    await tap(tester, 'ride-a');
    await tap(tester, 'cancel-ride');
    expect(find.text('Cancel this ride?'), findsOneWidget);
    await tester.tap(find.text('Keep ride'));
    await tester.pumpAndSettle();
    expect(rides.cancelled, isEmpty);

    await tap(tester, 'cancel-ride');
    await tap(tester, 'confirm-cancel-ride');
    expect(rides.cancelled, ['a']);
    expect(find.text('Ride cancelled'), findsOneWidget);
    expect(find.byKey(const Key('ride-a')), findsNothing);
  });

  testWidgets('stopping a repeating ride asks first and says how many rides go', (tester) async {
    rides.myRides.addAll([
      ride('b1', seriesId: 'series-1'),
      ride('b2', seriesId: 'series-1', later: const Duration(days: 1)),
      ride('a', later: const Duration(days: 2)),
    ]);
    rides.mySeries.add(weekdays);
    await openMyRides(tester);
    await tap(tester, 'stop-series-series-1');
    expect(find.text('No new rides will be added, and its 2 upcoming rides will be cancelled.'), findsOneWidget);
    await tap(tester, 'confirm-stop-series');

    expect(rides.stopped, ['series-1']);
    expect(find.text('Repeating ride stopped'), findsOneWidget);
    expect(find.byKey(const Key('series-series-1')), findsNothing);
    expect(find.byKey(const Key('ride-b1')), findsNothing);
    expect(find.byKey(const Key('ride-a')), findsOneWidget, reason: 'one-off rides stay');
  });

  testWidgets('the driver edits a repeating ride\'s days, time and seats', (tester) async {
    rides.mySeries.add(const MySeries(
      id: 'series-1',
      pickupLabel: 'Kimironko',
      dropoffLabel: 'Town',
      days: {1, 2, 3, 4, 5},
      hour: 7,
      minute: 0,
      seats: 3,
      carSeats: 3,
    ));
    rides.keptAfterSeriesUpdate = 1;
    pickedTime = const TimeOfDay(hour: 7, minute: 30);
    await openMyRides(tester);
    await tap(tester, 'edit-series-series-1');

    // Nothing changed yet: Save is off. Seats stop at the car's seats.
    expect(tester.widget<FilledButton>(find.byKey(const Key('series-save'))).onPressed, isNull);
    expect(tester.widget<IconButton>(find.byKey(const Key('series-seats-plus'))).onPressed, isNull);

    await tap(tester, 'day-5'); // no more Fridays
    await tap(tester, 'series-time');
    await tap(tester, 'series-seats-minus');
    await tap(tester, 'series-save');

    final saved = rides.seriesUpdates.single;
    expect(saved.id, 'series-1');
    expect(saved.days, {1, 2, 3, 4});
    expect((saved.hour, saved.minute, saved.seats), (7, 30, 2));
    expect(find.text('Saved. 1 ride riders joined keeps its old time.'), findsOneWidget);
  });

  testWidgets('a repeating ride needs at least one day, and a driver who owes KAB is told why', (tester) async {
    rides.mySeries.add(const MySeries(
      id: 'series-1',
      pickupLabel: 'Kimironko',
      dropoffLabel: 'Town',
      days: {1},
      hour: 7,
      minute: 0,
      seats: 2,
      carSeats: 3,
    ));
    rides.updateSeriesError = const PostgrestException(message: 'You owe KAB 25000 RWF.', code: 'KB001', details: '25000');
    await openMyRides(tester);
    await tap(tester, 'edit-series-series-1');

    await tap(tester, 'day-1'); // no day left
    await tap(tester, 'series-save');
    expect(find.text('Choose at least one day.'), findsOneWidget);
    expect(rides.seriesUpdates, isEmpty);

    await tap(tester, 'day-2');
    await tap(tester, 'series-save');
    expect(find.byKey(const Key('series-error')), findsOneWidget);
    expect(find.textContaining('You owe KAB 25,000 RWF'), findsOneWidget);
  });
}
