import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/features/rides/map_picker.dart';
import 'package:kab/features/rides/place_search.dart';
import 'package:kab/l10n/app_localizations.dart';
import 'package:kab/theme/kab_theme.dart';

import 'place_search_test.dart' show FakePlaceSearch;

void main() {
  late List<PickedPlace?> results;

  setUp(() => results = []);

  /// A page with one button that opens the map, like the post-ride screen does.
  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [placeSearchProvider.overrideWithValue(FakePlaceSearch())],
      child: MaterialApp(
        theme: KabTheme.light(),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Consumer(
          builder: (context, ref, _) => Scaffold(
            body: TextButton(
              onPressed: () async => results.add(await ref.read(placePickerProvider)(context, title: 'Pickup')),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  GoogleMap map(WidgetTester tester) => tester.widget<GoogleMap>(find.byType(GoogleMap));

  bool useEnabled(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byKey(const Key('use-this-place'))).onPressed != null;

  testWidgets('"Use this place" waits until the map stops moving', (tester) async {
    await show(tester);
    expect(useEnabled(tester), isTrue);

    // The map starts sliding and passes a point on the way.
    map(tester).onCameraMoveStarted!();
    map(tester).onCameraMove!(const CameraPosition(target: LatLng(-1.9400, 30.0700)));
    await tester.pump();
    expect(useEnabled(tester), isFalse, reason: 'a point on the way is not the chosen place');

    // It stops at the place.
    map(tester).onCameraMove!(const CameraPosition(target: LatLng(-1.9380, 30.0560)));
    map(tester).onCameraIdle!();
    await tester.pump();
    expect(useEnabled(tester), isTrue);

    await tester.tap(find.byKey(const Key('use-this-place')));
    await tester.pumpAndSettle();
    expect(results.single!.point.lat, -1.9380);
    expect(results.single!.point.lng, 30.0560);
  });

  testWidgets('a place picked from search is returned with its name', (tester) async {
    await show(tester);
    await tester.enterText(find.byKey(const Key('place-search')), 'Kimironko Market');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('place-hit-0')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('use-this-place')));
    await tester.pumpAndSettle();
    expect(results.single!.name, 'Kimironko Market');
    expect(results.single!.point.lat, -1.9496);
  });

  testWidgets('the buttons step aside while the keyboard is open', (tester) async {
    await show(tester);
    expect(find.byKey(const Key('use-this-place')), findsOneWidget);

    tester.view.viewInsets = FakeViewPadding(bottom: 300 * tester.view.devicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();
    expect(find.byKey(const Key('use-this-place')), findsNothing);
    expect(find.byKey(const Key('use-my-location')), findsNothing);

    tester.view.resetViewInsets();
    await tester.pump();
    expect(find.byKey(const Key('use-this-place')), findsOneWidget);
  });
}
