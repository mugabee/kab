import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/features/trips/results_filter.dart';
import 'package:kab/features/trips/trip_repository.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

void main() {
  final base = DateTime.utc(2026, 12, 18, 5, 0);

  RideMatch ride(String id, {int minutes = 0, int share = 500, double? rating, int count = 0,
          bool womenOnly = false, List<String> prefs = const []}) =>
      RideMatch(
        rideId: id,
        departureAt: base.add(Duration(minutes: minutes)),
        pickupLabel: 'Kicukiro',
        dropoffLabel: 'Kacyiru',
        pickup: const GeoPoint(-1.9706, 30.1035),
        dropoff: const GeoPoint(-1.9355, 30.0937),
        seatsOffered: 3,
        seatsLeft: 2,
        fuelCost: 3000,
        shareIfJoin: share,
        womenOnly: womenOnly,
        alreadyJoined: false,
        pickupWalkM: 100,
        dropoffWalkM: 100,
        driverFirstName: 'Driver $id',
        carMakeModel: 'Toyota Corolla',
        carColour: 'Silver',
        driverRating: rating,
        driverRatingCount: count,
        driverPreferences: prefs,
      );

  // In the database's order (closest to the asked time first).
  final rides = [
    ride('a', minutes: 10, share: 750, rating: 4.2, count: 5, prefs: ['music']),
    ride('b', minutes: -20, share: 450, womenOnly: true, prefs: ['no_smoking', 'quiet']),
    ride('c', minutes: 25, share: 450, rating: 4.9, count: 2, prefs: ['no_smoking']),
    ride('d', minutes: 0, share: 600, rating: 3.5, count: 8),
  ];
  List<String> ids(List<RideMatch> l) => [for (final m in l) m.rideId];

  group('ResultsFilter', () {
    test('best match keeps the database order', () {
      expect(ids(const ResultsFilter().apply(rides)), ['a', 'b', 'c', 'd']);
    });

    test('sorts by time, by travel cost (ties keep the database order) and by rating', () {
      expect(ids(const ResultsFilter(sort: ResultsSort.earliest).apply(rides)), ['b', 'd', 'a', 'c']);
      expect(ids(const ResultsFilter(sort: ResultsSort.lowestCost).apply(rides)), ['b', 'c', 'd', 'a']);
      // Drivers without ratings come last.
      expect(ids(const ResultsFilter(sort: ResultsSort.bestRated).apply(rides)), ['c', 'a', 'd', 'b']);
    });

    test('filters by women-only, rating 4+ and preferences, together', () {
      expect(ids(const ResultsFilter(womenOnly: true).apply(rides)), ['b']);
      expect(ids(const ResultsFilter(minRating4: true).apply(rides)), ['a', 'c']);
      expect(ids(const ResultsFilter(preferences: {'no_smoking'}).apply(rides)), ['b', 'c']);
      expect(ids(const ResultsFilter(preferences: {'no_smoking', 'quiet'}).apply(rides)), ['b']);
      expect(ids(const ResultsFilter(minRating4: true, preferences: {'no_smoking'}).apply(rides)), ['c']);
      expect(const ResultsFilter(minRating4: true, preferences: {'quiet'}).activeCount, 2);
    });
  });

  testWidgets('results screen: sort by lowest cost, filter, and clear filters when nothing matches', (tester) async {
    // A tall screen, so all four cards are built.
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: fakeServer(FakeAuthRepository(signedIn: true), FakeProfileRepository(firstName: 'Eric'),
          trips: FakeTripRepository(matches: rides)),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    container.read(routerProvider).push('/find/results',
        extra: RideSearch(
          pickup: const GeoPoint(-1.97, 30.10),
          pickupName: 'Kicukiro',
          dropoff: const GeoPoint(-1.93, 30.09),
          dropoffName: 'Kacyiru',
          leaveAt: base,
        ));
    await tester.pumpAndSettle();

    double top(String id) => tester.getTopLeft(find.byKey(Key('match-$id'))).dy;
    expect(top('a'), lessThan(top('b')));

    await tester.tap(find.byKey(const Key('results-sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sort-lowestCost')));
    await tester.pumpAndSettle();
    expect(top('b'), lessThan(top('a')));

    // A man doesn't see the women-only filter.
    await tester.tap(find.byKey(const Key('results-filters')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('filter-women-only')), findsNothing);
    await tester.tap(find.byKey(const Key('filter-rating')));
    await tester.tap(find.byKey(const Key('filter-pref-quiet')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filters-apply')));
    await tester.pumpAndSettle();

    expect(find.text('Filters (2)'), findsOneWidget);
    expect(find.byKey(const Key('no-rides-match')), findsOneWidget);
    await tester.tap(find.byKey(const Key('clear-filters')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('match-a')), findsOneWidget);
    expect(find.text('Filters'), findsOneWidget);
  });
}
