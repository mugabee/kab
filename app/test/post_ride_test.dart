import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'package:kab/app.dart';
import 'package:kab/features/driver/driver_repository.dart';
import 'package:kab/features/rides/map_picker.dart';
import 'package:kab/features/rides/money.dart';
import 'package:kab/features/rides/post_ride_screen.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/l10n/kigali_time.dart';

import 'fakes.dart';

const _kicukiro = GeoPoint(-1.9706, 30.1035);
const _kacyiru = GeoPoint(-1.9355, 30.0937);

void main() {
  test('money is shown in whole francs with thousands separators', () {
    expect(formatRwf(3100), '3,100 RWF');
    expect(formatRwf(500), '500 RWF');
  });

  test('a time picked in Kigali is stored as the right moment (UTC)', () {
    expect(kigaliToUtc(DateTime(2026, 12, 13), 8, 0), DateTime.utc(2026, 12, 13, 6, 0));
    expect(formatKigaliTime(DateTime.utc(2026, 12, 13, 6, 0)), '08:00');
  });

  test('database messages are turned into clear problems', () {
    PostRideProblem p(String message, [String? code]) =>
        postRideProblem(PostgrestException(message: message, code: code ?? '23514'));
    expect(p('Pickup and destination are too close (at least 500 m apart)'), PostRideProblem.tooClose);
    expect(p('Departure must be at least 30 minutes from now'), PostRideProblem.tooSoon);
    expect(p('This vehicle has only 4 passenger seats'), PostRideProblem.tooManySeats);
    expect(p('new row violates row-level security policy for table "rides"', '42501'), PostRideProblem.notApproved);
    expect(p('something else'), PostRideProblem.other);
  });

  late FakeRideRepository rides;
  late List<GeoPoint> mapAnswers; // what the "map" returns, in order
  late List<String?> mapNames; // the searched place's name for each answer (none by default)
  late DateTime pickedDate;
  late TimeOfDay pickedTime;
  late bool realDialogs; // open and close a real dialog, like the real pickers do

  setUp(() {
    rides = FakeRideRepository();
    mapAnswers = [_kicukiro, _kacyiru];
    mapNames = [];
    final tomorrow = nowInKigali().add(const Duration(days: 1));
    pickedDate = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    pickedTime = const TimeOfDay(hour: 8, minute: 0);
    realDialogs = false;
  });

  // Opens an empty dialog and closes it at once, so Flutter hands focus back afterwards.
  Future<void> openAndCloseDialog(BuildContext context) async {
    if (!realDialogs) return;
    final closed = showDialog<void>(context: context, builder: (_) => const SizedBox());
    Navigator.of(context, rootNavigator: true).pop();
    await closed;
  }

  Future<void> openPostRide(WidgetTester tester, {String? gender}) async {
    final container = ProviderContainer(
      overrides: [
        ...fakeServer(
          FakeAuthRepository(signedIn: true),
          FakeProfileRepository(firstName: 'Jean', gender: gender),
          driver: FakeDriverRepository(
            application: const DriverApplication(status: DriverStatus.approved, licenceNumber: 'RW-1'),
          ),
          rides: rides,
        ),
        placePickerProvider.overrideWithValue((context, {required title, start}) async =>
            PickedPlace(mapAnswers.removeAt(0), name: mapNames.isEmpty ? null : mapNames.removeAt(0))),
        dateTimePickersProvider.overrideWithValue((
          date: (context, {required initial, required first, required last}) async {
            await openAndCloseDialog(context);
            return pickedDate;
          },
          time: (context, {required initial}) async {
            await openAndCloseDialog(context);
            return pickedTime;
          },
        )),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('driver-card-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('post-ride-form')), findsOneWidget);
  }

  Finder inForm(String key) => find.byKey(Key(key));

  Future<void> show(WidgetTester tester, String key) async {
    final list = find.descendant(of: inForm('post-ride-form'), matching: find.byType(Scrollable)).first;
    await tester.drag(list, const Offset(0, 10000)); // back to the top first
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(inForm(key), 200, scrollable: list);
    await tester.ensureVisible(inForm(key));
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await show(tester, key);
    await tester.tap(inForm(key));
    await tester.pumpAndSettle();
  }

  Future<void> fillEverything(WidgetTester tester) async {
    await tapKey(tester, 'pickup-map-button');
    await tester.enterText(inForm('pickup-label'), 'Kicukiro centre');
    await tapKey(tester, 'dropoff-map-button');
    await tester.enterText(inForm('dropoff-label'), 'Kacyiru');
    await tapKey(tester, 'date-button');
    await tapKey(tester, 'time-button');
    await tester.pumpAndSettle();
  }

  testWidgets('an approved driver opens "Post a ride" from Home', (tester) async {
    await openPostRide(tester);
    await tester.scrollUntilVisible(find.text('RAD 512 B · Toyota Corolla'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('RAD 512 B · Toyota Corolla'), findsOneWidget);
    await show(tester, 'fuel-waiting');
    expect(inForm('fuel-waiting'), findsOneWidget, reason: 'no fuel cost before both places are chosen');
    expect(find.text('Petrol, 8 L per 100 km'), findsOneWidget);
  });

  testWidgets('a place found by search fills an empty name, never a typed one', (tester) async {
    mapNames = ['Kicukiro Centre', 'Kacyiru Police'];
    await openPostRide(tester);
    await tapKey(tester, 'pickup-map-button');
    expect(tester.widget<TextField>(inForm('pickup-label')).controller!.text, 'Kicukiro Centre');

    await show(tester, 'dropoff-label');
    await tester.enterText(inForm('dropoff-label'), 'Office');
    await tapKey(tester, 'dropoff-map-button');
    expect(tester.widget<TextField>(inForm('dropoff-label')).controller!.text, 'Office');
  });

  testWidgets('nothing is posted until everything is filled in', (tester) async {
    await openPostRide(tester);
    await tapKey(tester, 'post-ride-button');
    expect(rides.posted, isEmpty);
    String? errorOf(String key) => tester.widget<TextField>(inForm(key)).decoration?.errorText;
    await show(tester, 'pickup-label');
    expect(errorOf('pickup-label'), 'Choose this place on the map.');
    await show(tester, 'dropoff-label');
    expect(errorOf('dropoff-label'), 'Choose this place on the map.');
    await show(tester, 'when-note');
    expect(find.text('Choose the date and time of departure.'), findsOneWidget);
  });

  testWidgets("the fuel cost and each person's share come from the server", (tester) async {
    await openPostRide(tester);
    await fillEverything(tester);
    await show(tester, 'share-4');
    expect(rides.quotes, ['car-1'], reason: 'one quote, for the driver\'s car');
    // 3,000 RWF of fuel; the driver is one of the people sharing; rounded down to 50.
    expect(tester.widget<Text>(inForm('share-1')).data, '1,500 RWF');
    expect(tester.widget<Text>(inForm('share-2')).data, '1,000 RWF');
    expect(tester.widget<Text>(inForm('share-3')).data, '750 RWF');
    expect(tester.widget<Text>(inForm('share-4')).data, '600 RWF');
    await show(tester, 'fuel-share');
    expect(tester.widget<Text>(inForm('fuel-share')).data, '600 RWF', reason: 'the big number: a full car (4 riders)');
    expect(tester.widget<Text>(inForm('fuel-share')).style?.fontSize, 40);
    expect(tester.widget<Text>(inForm('fuel-cost')).data, 'Trip cost 3,000 RWF · 4.0 km');
  });

  testWidgets('fewer seats shows the share for a smaller full car', (tester) async {
    await openPostRide(tester);
    await fillEverything(tester);
    await tapKey(tester, 'ride-seats-minus'); // 4 -> 3 seats
    await show(tester, 'fuel-share');
    expect(tester.widget<Text>(inForm('fuel-share')).data, '750 RWF');
    expect(inForm('share-4'), findsNothing);
  });

  testWidgets('the driver can correct the car\'s fuel, and a new quote is asked', (tester) async {
    await openPostRide(tester);
    await fillEverything(tester);
    await tapKey(tester, 'change-fuel');
    await tester.tap(find.text('Diesel'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('litres-field')), '40');
    await tester.tap(find.byKey(const Key('save-fuel')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a number between 3 and 30.'), findsOneWidget);
    expect(rides.fuelUpdates, isEmpty);

    await tester.enterText(find.byKey(const Key('litres-field')), '6,5');
    await tester.tap(find.byKey(const Key('save-fuel')));
    await tester.pumpAndSettle();
    expect(rides.fuelUpdates.single.fuel.type.name, 'diesel');
    expect(rides.fuelUpdates.single.fuel.litresPer100km, 6.5);
    expect(rides.quotes.length, 2, reason: 'asked again with the new fuel');
    await show(tester, 'fuel-car-line');
    expect(find.text('Diesel, 6.5 L per 100 km'), findsOneWidget);
  });

  testWidgets('a full ride is posted with the chosen details', (tester) async {
    await openPostRide(tester);
    await fillEverything(tester);
    await tapKey(tester, 'ride-seats-minus'); // 4 -> 3 seats
    await tapKey(tester, 'post-ride-button');

    final ride = rides.posted.single;
    expect(ride.pickup, _kicukiro);
    expect(ride.pickupLabel, 'Kicukiro centre');
    expect(ride.dropoff, _kacyiru);
    expect(ride.seats, 3);
    expect(ride.carId, 'car-1');
    expect(ride.departureAt, kigaliToUtc(pickedDate, 8, 0));
    expect(find.text('Ride posted'), findsOneWidget);
    expect(find.byKey(const Key('post-ride-form')), findsNothing, reason: 'back on Home');
  });

  testWidgets('a woman driver can offer a women-only ride', (tester) async {
    await openPostRide(tester, gender: 'female');
    await fillEverything(tester);
    await tapKey(tester, 'women-only-switch');
    await tapKey(tester, 'post-ride-button');
    expect(rides.posted.single.womenOnly, isTrue);
  });

  testWidgets('a driver can choose to approve each rider', (tester) async {
    await openPostRide(tester, gender: 'male');
    await fillEverything(tester);
    await tapKey(tester, 'approve-riders-switch');
    await tapKey(tester, 'post-ride-button');
    expect(rides.posted.single.approveRiders, isTrue);
  });

  testWidgets('other drivers do not see the women-only switch', (tester) async {
    await openPostRide(tester, gender: 'male');
    expect(find.byKey(const Key('women-only-switch')), findsNothing);
    await fillEverything(tester);
    await tapKey(tester, 'post-ride-button');
    expect(rides.posted.single.womenOnly, isFalse);
    expect(rides.posted.single.approveRiders, isFalse, reason: 'reserving is instant unless the driver chooses');
  });

  testWidgets('the keyboard stays closed after choosing the date and time', (tester) async {
    realDialogs = true;
    await openPostRide(tester);
    await show(tester, 'dropoff-label');
    await tester.enterText(inForm('dropoff-label'), 'Kacyiru'); // keyboard opens
    expect(tester.testTextInput.isVisible, isTrue);
    await tapKey(tester, 'date-button');
    expect(tester.testTextInput.isVisible, isFalse, reason: 'closing the date picker must not reopen the keyboard');
    await show(tester, 'dropoff-label');
    await tester.enterText(inForm('dropoff-label'), 'Kacyiru');
    await tapKey(tester, 'time-button');
    expect(tester.testTextInput.isVisible, isFalse, reason: 'closing the time picker must not reopen the keyboard');
  });

  Future<void> chooseWeekly(WidgetTester tester) async {
    await tapKey(tester, 'pickup-map-button');
    await tester.enterText(inForm('pickup-label'), 'Kicukiro centre');
    await tapKey(tester, 'dropoff-map-button');
    await tester.enterText(inForm('dropoff-label'), 'Kacyiru');
    await show(tester, 'repeat-choice');
    await tester.tap(find.text('Every week'));
    await tester.pumpAndSettle();
  }

  testWidgets('a weekly ride is saved with the chosen days and time', (tester) async {
    await openPostRide(tester);
    await chooseWeekly(tester);
    expect(inForm('date-button'), findsNothing, reason: 'a weekly ride has days, not a date');
    for (final day in [1, 2, 3, 4, 5]) {
      expect(tester.widget<FilterChip>(inForm('day-$day')).selected, isTrue, reason: 'weekdays are on to start with');
    }
    await tapKey(tester, 'day-1'); // Monday off
    await tapKey(tester, 'day-6'); // Saturday on
    await tapKey(tester, 'time-button');
    await tapKey(tester, 'post-ride-button');

    expect(rides.posted, isEmpty, reason: 'no single ride');
    final series = rides.postedSeries.single;
    expect(series.days, {2, 3, 4, 5, 6});
    expect((series.hour, series.minute), (8, 0));
    expect(series.seats, 4);
    expect(series.pickupLabel, 'Kicukiro centre');
    expect(find.text('Repeating ride saved. 5 rides added for the next 7 days.'), findsOneWidget);
  });

  testWidgets('a weekly ride needs at least one day and a time', (tester) async {
    await openPostRide(tester);
    await chooseWeekly(tester);
    for (final day in [1, 2, 3, 4, 5]) {
      await tapKey(tester, 'day-$day');
    }
    await tapKey(tester, 'post-ride-button');
    await show(tester, 'when-note');
    expect(find.text('Choose at least one day.'), findsOneWidget);
    await tapKey(tester, 'day-3');
    await show(tester, 'when-note');
    expect(find.text('Choose the time of departure.'), findsOneWidget);
    expect(rides.postedSeries, isEmpty);
  });

  testWidgets('a time that is too soon is caught before sending', (tester) async {
    final today = nowInKigali();
    pickedDate = DateTime(today.year, today.month, today.day);
    pickedTime = const TimeOfDay(hour: 0, minute: 0); // already past today
    await openPostRide(tester);
    await fillEverything(tester);
    await tapKey(tester, 'post-ride-button');
    expect(rides.posted, isEmpty);
    await show(tester, 'when-note');
    expect(find.text('Choose a time at least 30 minutes from now.'), findsOneWidget);
  });

  testWidgets('places too close together are refused', (tester) async {
    rides.distanceM = 200;
    await openPostRide(tester);
    await fillEverything(tester);
    await tapKey(tester, 'post-ride-button');
    expect(rides.posted, isEmpty);
    await show(tester, 'too-close');
    expect(find.text('Pickup and destination are too close together.'), findsOneWidget);
  });

  testWidgets('when the database says the places are too close, the screen says so', (tester) async {
    rides.postError = const PostgrestException(
        message: 'Pickup and destination are too close (at least 500 m apart)', code: '23514');
    await openPostRide(tester);
    await fillEverything(tester);
    await tapKey(tester, 'post-ride-button');
    await show(tester, 'post-error');
    expect(find.text('Pickup and destination are too close together.'), findsWidgets);
  });

  testWidgets('a driver who owes KAB is told why he cannot post', (tester) async {
    rides.postError = const PostgrestException(
        message: 'You owe KAB 25300 RWF. Pay it to post new rides.', code: 'KB001', details: '25300');
    await openPostRide(tester);
    await fillEverything(tester);
    await tapKey(tester, 'post-ride-button');
    await show(tester, 'post-error');
    expect(find.text('You owe KAB 25,300 RWF. Pay it to post new rides. Rides you already posted still go ahead.'),
        findsOneWidget);
  });

  testWidgets('when the database says the car has fewer seats, the screen says so', (tester) async {
    rides.postError = const PostgrestException(message: 'This vehicle has only 4 passenger seats', code: '23514');
    await openPostRide(tester);
    await fillEverything(tester);
    await tapKey(tester, 'post-ride-button');
    await show(tester, 'post-error');
    expect(find.text('Your car has only 4 seats for passengers.'), findsOneWidget);
  });
}
