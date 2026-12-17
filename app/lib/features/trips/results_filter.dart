import 'trip_repository.dart';

/// How search results are ordered. "Best match" keeps the database's order (closest to the
/// time the rider asked for). Idea from MOTIS's search sorting, rewritten.
enum ResultsSort { bestMatch, earliest, lowestCost, bestRated }

/// What the rider filters the results by. Only changes what the phone shows: who may see or
/// join a ride is still decided by the database.
class ResultsFilter {
  const ResultsFilter({
    this.sort = ResultsSort.bestMatch,
    this.womenOnly = false,
    this.minRating4 = false,
    this.preferences = const {},
  });

  final ResultsSort sort;

  /// Only women-only rides (offered to women only).
  final bool womenOnly;

  /// Only drivers rated 4 stars or more (drivers without ratings yet are left out).
  final bool minRating4;

  /// Ride preferences the driver must have, e.g. {'no_smoking'}.
  final Set<String> preferences;

  /// How many filters are on (not counting the order), for the "Filters (2)" button.
  int get activeCount => (womenOnly ? 1 : 0) + (minRating4 ? 1 : 0) + preferences.length;

  ResultsFilter copyWith({ResultsSort? sort, bool? womenOnly, bool? minRating4, Set<String>? preferences}) =>
      ResultsFilter(
        sort: sort ?? this.sort,
        womenOnly: womenOnly ?? this.womenOnly,
        minRating4: minRating4 ?? this.minRating4,
        preferences: preferences ?? this.preferences,
      );

  /// Keeps the matching rides, in the chosen order. Ties keep the database's order.
  List<RideMatch> apply(List<RideMatch> matches) {
    final kept = [
      for (final (i, m) in matches.indexed)
        if ((!womenOnly || m.womenOnly) &&
            (!minRating4 || (m.driverRatingCount > 0 && (m.driverRating ?? 0) >= 4)) &&
            preferences.every(m.driverPreferences.contains))
          (i, m),
    ];
    int byIndex((int, RideMatch) a, (int, RideMatch) b) => a.$1.compareTo(b.$1);
    int compare((int, RideMatch) a, (int, RideMatch) b) {
      final x = a.$2, y = b.$2;
      final c = switch (sort) {
        ResultsSort.bestMatch => 0,
        ResultsSort.earliest => x.departureAt.compareTo(y.departureAt),
        ResultsSort.lowestCost => x.shareIfJoin.compareTo(y.shareIfJoin),
        ResultsSort.bestRated => _byRating(x, y),
      };
      return c != 0 ? c : byIndex(a, b);
    }

    kept.sort(compare);
    return [for (final (_, m) in kept) m];
  }
}

/// Rated drivers first, highest average first; for equal averages, more ratings first.
int _byRating(RideMatch x, RideMatch y) {
  double score(RideMatch m) => m.driverRatingCount > 0 ? m.driverRating ?? 0 : -1;
  final c = score(y).compareTo(score(x));
  return c != 0 ? c : y.driverRatingCount.compareTo(x.driverRatingCount);
}
