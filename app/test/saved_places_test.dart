import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/rides/map_picker.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/features/trips/places_repository.dart';

import 'fakes.dart';

void main() {
  late FakeTripRepository trips;
  late FakePlacesRepository places;
  late int mapOpened;

  const sonatubes = GeoPoint(-1.9618, 30.1011);
  const kacyiru = GeoPoint(-1.9443, 30.0962);

  setUp(() {
    trips = FakeTripRepository();
    places = FakePlacesRepository();
    mapOpened = 0;
  });

  Future<void> open(WidgetTester tester) async {
    final container = ProviderContainer(
      overrides: [
        ...fakeServer(FakeAuthRepository(signedIn: true), FakeProfileRepository(firstName: 'Aline'),
            trips: trips, places: places),
        // The map returns Sonatubes, then Kacyiru.
        placePickerProvider.overrideWithValue((context, {required title, start}) async => (mapOpened++).isEven
            ? const PickedPlace(sonatubes, name: 'Sonatubes')
            : const PickedPlace(kacyiru, name: 'Kacyiru')),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    await tap(tester, 'where-to-button');
  }

  testWidgets('with nothing saved, choosing a place opens the map straight away', (tester) async {
    await open(tester);
    await tap(tester, 'find-pickup');
    expect(mapOpened, 1);
    expect(find.text('Sonatubes'), findsOneWidget);
  });

  testWidgets('a chosen place can be saved as Home', (tester) async {
    await open(tester);
    expect(find.byKey(const Key('find-pickup-save')), findsNothing, reason: 'nothing to save yet');
    await tap(tester, 'find-pickup');
    await tap(tester, 'find-pickup-save');
    await tap(tester, 'save-place-confirm'); // Home is chosen first
    expect(places.places.single.kind, SavedPlaceKind.home);
    expect(places.places.single.label, 'Home');
    expect(places.places.single.placeName, 'Sonatubes');
    expect(places.places.single.point, sonatubes);
    expect(find.text('Saved as Home'), findsOneWidget);
  });

  testWidgets('another place gets its own name', (tester) async {
    await open(tester);
    await tap(tester, 'find-pickup');
    await tap(tester, 'find-pickup-save');
    await tap(tester, 'save-kind-other');
    await tester.enterText(find.byKey(const Key('save-label')), 'School');
    await tap(tester, 'save-place-confirm');
    expect(places.places.single.kind, SavedPlaceKind.other);
    expect(places.places.single.label, 'School');
  });

  testWidgets('saved places are offered first, and one tap fills the place', (tester) async {
    places.places.addAll(const [
      SavedPlace(id: 'h', kind: SavedPlaceKind.home, label: 'Home', placeName: 'Kimironko', point: GeoPoint(-1.95, 30.12)),
      SavedPlace(id: 'w', kind: SavedPlaceKind.work, label: 'Work', placeName: 'Kigali Heights', point: kacyiru),
    ]);
    await open(tester);
    await tap(tester, 'find-dropoff');
    expect(find.byKey(const Key('saved-h')), findsOneWidget);
    expect(find.byKey(const Key('choose-on-map')), findsOneWidget);
    await tap(tester, 'saved-w');
    expect(mapOpened, 0, reason: 'no map needed');
    expect(tester.widget<Text>(find.byKey(const Key('find-dropoff-name'))).data, 'Kigali Heights');

    // "Choose on the map" still works.
    await tap(tester, 'find-pickup');
    await tap(tester, 'choose-on-map');
    expect(mapOpened, 1);
  });

  testWidgets('a saved place can be removed', (tester) async {
    places.places.add(
      const SavedPlace(id: 'h', kind: SavedPlaceKind.home, label: 'Home', placeName: 'Kimironko', point: GeoPoint(-1.95, 30.12)),
    );
    await open(tester);
    await tap(tester, 'find-pickup');
    await tap(tester, 'saved-delete-h');
    expect(places.places, isEmpty);
    expect(find.byKey(const Key('saved-h')), findsNothing);
  });

  testWidgets('a search is remembered, and one tap on it fills both places', (tester) async {
    await open(tester);
    await tap(tester, 'find-pickup');
    await tap(tester, 'find-dropoff');
    await tap(tester, 'find-rides-button');
    expect(places.searches.single.pickupName, 'Sonatubes');
    expect(places.searches.single.dropoffName, 'Kacyiru');

    // Back on "Where to?" another time: the route is under "Recent".
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, 'where-to-button');
    expect(find.text('Recent'), findsOneWidget);
    expect(find.text('Sonatubes → Kacyiru'), findsOneWidget);
    await tap(tester, 'recent-0');
    expect(tester.widget<Text>(find.byKey(const Key('find-pickup-name'))).data, 'Sonatubes');
    expect(tester.widget<Text>(find.byKey(const Key('find-dropoff-name'))).data, 'Kacyiru');
    expect(mapOpened, 2, reason: 'no map needed the second time');
  });
}

Future<void> tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}
