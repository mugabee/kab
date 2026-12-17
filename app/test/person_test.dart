import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/profile/person_repository.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/features/trips/trip_repository.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

void main() {
  final jean = PersonProfile(
    id: 'driver-1',
    firstName: 'Jean',
    about: 'I drive to Kacyiru every weekday.',
    preferences: const ['no_smoking', 'quiet'],
    memberSince: DateTime.utc(2026, 12, 10),
    rating: 4.8,
    ratingCount: 12,
    tripsDriven: 30,
    tripsRidden: 2,
  );

  final match = RideMatch(
    rideId: 'ride-1',
    departureAt: DateTime.now().toUtc().add(const Duration(days: 1)),
    pickupLabel: 'Kicukiro',
    dropoffLabel: 'Kacyiru',
    pickup: const GeoPoint(-1.9706, 30.1035),
    dropoff: const GeoPoint(-1.9355, 30.0937),
    seatsOffered: 3,
    seatsLeft: 2,
    fuelCost: 3000,
    shareIfJoin: 750,
    womenOnly: false,
    alreadyJoined: false,
    pickupWalkM: 120,
    dropoffWalkM: 80,
    driverFirstName: 'Jean',
    carMakeModel: 'Toyota Corolla',
    carColour: 'Silver',
    driverId: 'driver-1',
    driverPreferences: const ['no_smoking', 'quiet'],
  );

  Future<(ProviderContainer, FakeProfileRepository)> open(WidgetTester tester) async {
    final profile = FakeProfileRepository(firstName: 'Aline');
    final container = ProviderContainer(
      overrides: fakeServer(FakeAuthRepository(signedIn: true), profile,
          people: FakePersonRepository({'driver-1': jean})),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    return (container, profile);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.scrollUntilVisible(find.byKey(Key(key)), 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('on Profile, a person writes about themselves and picks ride preferences', (tester) async {
    final (container, profile) = await open(tester);
    container.read(routerProvider).push('/profile');
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.byKey(const Key('about-field')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.enterText(find.byKey(const Key('about-field')), '  I work in Kacyiru.  ');
    await tester.pumpAndSettle();
    await tap(tester, 'about-save');
    expect(profile.about, 'I work in Kacyiru.');

    await tap(tester, 'pref-choice-quiet');
    await tap(tester, 'pref-choice-no_smoking');
    // Saved in the fixed order, whatever the tapping order.
    expect(profile.preferences, ['no_smoking', 'quiet']);

    await tap(tester, 'pref-choice-quiet');
    expect(profile.preferences, ['no_smoking']);
  });

  testWidgets('ride details show the driver\'s preferences, and tapping the driver opens their profile', (tester) async {
    final (container, _) = await open(tester);
    container.read(routerProvider).push('/find/ride', extra: match);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pref-no_smoking')), findsOneWidget);
    expect(find.byKey(const Key('pref-quiet')), findsOneWidget);
    expect(find.byKey(const Key('pref-music')), findsNothing);

    await tap(tester, 'details-driver');
    expect(find.text('Jean'), findsWidgets);
    expect(find.text('I drive to Kacyiru every weekday.'), findsOneWidget);
    expect(find.text('On KAB since December 2026'), findsOneWidget);
    expect(find.text('30 trips driven · 2 trips taken'), findsOneWidget);
    expect(find.text('No smoking'), findsOneWidget);
  });

  testWidgets('a profile that is not available says so', (tester) async {
    final (container, _) = await open(tester);
    container.read(routerProvider).push('/person/someone-else');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('person-missing')), findsOneWidget);
  });
}
