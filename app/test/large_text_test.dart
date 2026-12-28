// The project guide says: respect the phone's text-size setting; layouts must not
// break at large sizes. These tests open the main screens on a small phone with
// text twice as big as normal, in English and in Kinyarwanda (whose words are
// often longer). Text that does not fit makes Flutter report an overflow, and the
// test fails.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/driver/driver_repository.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/features/trips/trip_repository.dart';
import 'package:kab/l10n/kigali_time.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

void main() {
  /// A small Android phone (360 x 740 points), with text at 200 %.
  void smallPhoneBigText(WidgetTester tester) {
    tester.view.physicalSize = const Size(720, 1480);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  /// Scrolls down until [key] is on screen (big text pushes things below the fold).
  Future<void> scrollTo(WidgetTester tester, String key) async {
    await tester.scrollUntilVisible(find.byKey(Key(key)), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
  }

  for (final language in ['en', 'rw']) {
    group('text at 200 % in "$language"', () {
      testWidgets('signing in: phone number and code', (tester) async {
        smallPhoneBigText(tester);
        await tester.pumpWidget(ProviderScope(
          overrides: fakeServer(FakeAuthRepository(), FakeProfileRepository(firstName: 'Alice'),
              signedOutLanguage: language),
          child: const KabApp(),
        ));
        await tester.pumpAndSettle();
        await scrollTo(tester, 'phone-field');

        await tester.enterText(find.byKey(const Key('phone-field')), '0780000001');
        await tester.pump();
        await scrollTo(tester, 'send-code-button');
        await tester.tap(find.byKey(const Key('send-code-button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('phone-field')), findsNothing, reason: 'now on the code screen');
      });

      testWidgets('welcome screen for a new user', (tester) async {
        smallPhoneBigText(tester);
        await tester.pumpWidget(ProviderScope(
          overrides: fakeServer(FakeAuthRepository(signedIn: true), FakeProfileRepository(language: language, contactPhone: null)),
          child: const KabApp(),
        ));
        await tester.pumpAndSettle();
      });

      // A signed-in driver (and admin) with one repeating ride: each screen gets its own test.
      for (final path in ['/', '/profile', '/rides', '/rides/new', '/admin/drivers', '/find', '/find/results', '/find/ride', '/trips', '/chat/r', '/admin/reports', '/admin/settings', '/admin/settings/words', '/notifications', '/drive/a', '/follow/r']) {
        testWidgets('screen $path', (tester) async {
          smallPhoneBigText(tester);
          final departs = kigaliToUtc(DateTime.now().add(const Duration(days: 1)), 8, 0);
          final rides = FakeRideRepository()
            ..myRides.add(MyRide(
              id: 'a',
              departureAt: departs,
              pickupLabel: 'Kimironko Market, KG 11 Ave',
              dropoffLabel: 'Kigali Convention Centre',
              seats: 3,
              carSeats: 4,
              fuelCost: 12500,
              seriesId: 's',
            ))
            ..mySeries.add(const MySeries(
              id: 's',
              pickupLabel: 'Kimironko Market, KG 11 Ave',
              dropoffLabel: 'Kigali Convention Centre',
              days: {1, 3, 5},
              hour: 7,
              minute: 30,
            ));
          // Its trip ended with two riders: one still owes (payment buttons), one did not board.
          rides
            ..riders['a'] = const [
              RideRider(bookingId: 'b1', firstName: 'Mukamana Josephine', share: 2500),
              RideRider(bookingId: 'b2', firstName: 'Habimana Emmanuel', share: 2500),
            ]
            ..collectShares = true
            ..stages['a'] = TripStage.completed
            ..boarded.add('b1')
            ..finalShares['b1'] = 2500;
          // A ride found by a search (with long names), joined once for Your trips.
          final match = RideMatch(
            rideId: 'r',
            departureAt: departs,
            pickupLabel: 'Kimironko Market, KG 11 Ave',
            dropoffLabel: 'Kigali Convention Centre',
            pickup: const GeoPoint(-1.9496, 30.1260),
            dropoff: const GeoPoint(-1.9545, 30.0930),
            seatsOffered: 4,
            seatsLeft: 3,
            fuelCost: 12500,
            shareIfJoin: 2500,
            womenOnly: true,
            alreadyJoined: false,
            pickupWalkM: 350,
            dropoffWalkM: 120,
            driverFirstName: 'Marie-Claire',
            carMakeModel: 'Toyota RAV4 Hybrid',
            carColour: 'Dark grey',
          );
          final trips = FakeTripRepository(matches: [match]);
          if (path == '/trips') await trips.join('r');
          final search = RideSearch(
            pickup: match.pickup,
            pickupName: match.pickupLabel,
            dropoff: match.dropoff,
            dropoffName: match.dropoffLabel,
            leaveAt: departs,
          );
          final container = ProviderContainer(overrides: fakeServer(
            trips: trips,
            FakeAuthRepository(signedIn: true),
            FakeProfileRepository(firstName: 'Jean-Bosco', language: language, isAdmin: true),
            driver: FakeDriverRepository(
              application: const DriverApplication(status: DriverStatus.approved, licenceNumber: 'RW-1'),
            ),
            rides: rides,
          ));
          addTearDown(container.dispose);
          await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
          await tester.pumpAndSettle();
          final router = container.read(routerProvider);
          if (path != '/') {
            router.push(path, extra: switch (path) { '/find/results' => search, '/find/ride' => match, _ => null });
          }
          await tester.pumpAndSettle();
          expect(router.state.uri.path, path);
          // Where a screen has a main button, it is on screen without scrolling.
          for (final key in ['post-ride-button', 'my-rides-post-ride', 'find-rides-button', 'reserve-seat']) {
            final button = find.byKey(Key(key));
            if (button.evaluate().isNotEmpty) expect(tester.getRect(button).bottom, lessThanOrEqualTo(740));
          }
          // Scroll to the bottom so everything below the fold is built and checked too.
          final scrollables = find.byType(Scrollable);
          if (scrollables.evaluate().isNotEmpty) {
            await tester.drag(scrollables.first, const Offset(0, -3000));
            await tester.pumpAndSettle();
          }
        });
      }

      testWidgets('the driver application form', (tester) async {
        smallPhoneBigText(tester);
        final container = ProviderContainer(overrides: fakeServer(
          FakeAuthRepository(signedIn: true),
          FakeProfileRepository(firstName: 'Eve', language: language),
          driver: FakeDriverRepository(),
        ));
        addTearDown(container.dispose);
        await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
        await tester.pumpAndSettle();
        container.read(routerProvider).push('/driver/apply');
        await tester.pumpAndSettle();
      });
    });
  }
}
