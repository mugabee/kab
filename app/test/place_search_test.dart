import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/features/rides/place_search.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/l10n/app_localizations.dart';
import 'package:kab/theme/kab_theme.dart';

/// Pretend place search: answers from a fixed list, remembers what was asked.
class FakePlaceSearch implements PlaceSearch {
  final asked = <String>[];
  bool fail = false;

  static const places = [
    PlaceHit(name: 'Kimironko Market', address: 'KG 11 Ave, Kigali', point: GeoPoint(-1.9496, 30.1260)),
    PlaceHit(name: 'Kimironko Bus Park', address: 'Kigali', point: GeoPoint(-1.9490, 30.1270)),
  ];

  @override
  Future<List<PlaceHit>> search(String query, {GeoPoint? near}) async {
    asked.add(query);
    if (fail) throw Exception('offline');
    return [for (final p in places) if (p.name.toLowerCase().contains(query.toLowerCase())) p];
  }
}

void main() {
  late FakePlaceSearch search;
  late List<PlaceHit> picked;

  setUp(() {
    search = FakePlaceSearch();
    picked = [];
  });

  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [placeSearchProvider.overrideWithValue(search)],
      child: MaterialApp(
        theme: KabTheme.light(),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: PlaceSearchBox(near: () => const GeoPoint(-1.9441, 30.0619), onPicked: picked.add),
        ),
      ),
    ));
  }

  testWidgets('the phone does not "correct" place names', (tester) async {
    await show(tester);
    final field = tester.widget<TextField>(find.byKey(const Key('place-search')));
    expect(field.autocorrect, isFalse);
    expect(field.enableSuggestions, isFalse);
  });

  testWidgets('searches once, after typing stops, from 3 letters', (tester) async {
    await show(tester);
    await tester.enterText(find.byKey(const Key('place-search')), 'Ki');
    await tester.pump(const Duration(seconds: 1));
    expect(search.asked, isEmpty, reason: 'too short');

    await tester.enterText(find.byKey(const Key('place-search')), 'Kim');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(find.byKey(const Key('place-search')), 'Kimironko');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(search.asked, ['Kimironko'], reason: 'only the last text is searched');
    expect(find.text('Kimironko Market'), findsOneWidget);
    expect(find.text('Kimironko Bus Park'), findsOneWidget);
  });

  testWidgets('picking a place passes it on and closes the list', (tester) async {
    await show(tester);
    await tester.enterText(find.byKey(const Key('place-search')), 'Market');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place-hit-0')));
    await tester.pumpAndSettle();
    expect(picked.single.name, 'Kimironko Market');
    expect(find.byKey(const Key('place-hit-0')), findsNothing);
  });

  testWidgets('says so when nothing is found or search fails', (tester) async {
    await show(tester);
    await tester.enterText(find.byKey(const Key('place-search')), 'Nowhere');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('place-search-nothing')), findsOneWidget);

    search.fail = true;
    await tester.enterText(find.byKey(const Key('place-search')), 'Kimironko');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('place-search-failed')), findsOneWidget);
  });
}
