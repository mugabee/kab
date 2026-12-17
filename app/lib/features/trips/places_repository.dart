import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../rides/ride_repository.dart' show GeoPoint;

enum SavedPlaceKind { home, work, other }

/// A place the person saved (Home, Work or a named one). Private to them.
class SavedPlace {
  const SavedPlace({
    required this.id,
    required this.kind,
    required this.label,
    required this.placeName,
    required this.point,
  });

  final String id;
  final SavedPlaceKind kind;
  final String label; // "Home", "Work" or the person's own name for it
  final String placeName; // the place's name from search, e.g. "Kigali Heights"
  final GeoPoint point;
}

/// A route the person searched recently, newest first.
class RecentSearch {
  const RecentSearch({
    required this.pickupName,
    required this.pickup,
    required this.dropoffName,
    required this.dropoff,
  });

  final String pickupName;
  final GeoPoint pickup;
  final String dropoffName;
  final GeoPoint dropoff;
}

/// Saved places and recent searches, kept in the database so they follow the
/// account to any phone. Only their owner can read them.
class PlacesRepository {
  PlacesRepository(this._client);

  final SupabaseClient _client;

  Future<List<SavedPlace>> saved() async {
    final rows = await _client.rpc('my_saved_places') as List;
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        SavedPlace(
          id: r['id'] as String,
          kind: SavedPlaceKind.values.byName(r['kind'] as String),
          label: r['label'] as String,
          placeName: r['place_name'] as String,
          point: GeoPoint((r['lat'] as num).toDouble(), (r['lng'] as num).toDouble()),
        ),
    ];
  }

  /// Saving Home or Work again replaces the old one. Up to 10 places.
  Future<void> save(SavedPlaceKind kind, String label, String placeName, GeoPoint point) =>
      _client.rpc('save_place', params: {
        'kind': kind.name,
        'label': label,
        'place_name': placeName,
        'lat': point.lat,
        'lng': point.lng,
      });

  Future<void> remove(String id) => _client.from('saved_places').delete().eq('id', id);

  Future<List<RecentSearch>> recent() async {
    final rows = await _client.rpc('my_recent_searches') as List;
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        RecentSearch(
          pickupName: r['pickup_name'] as String,
          pickup: GeoPoint((r['pickup_lat'] as num).toDouble(), (r['pickup_lng'] as num).toDouble()),
          dropoffName: r['dropoff_name'] as String,
          dropoff: GeoPoint((r['dropoff_lat'] as num).toDouble(), (r['dropoff_lng'] as num).toDouble()),
        ),
    ];
  }

  Future<void> recordSearch(String pickupName, GeoPoint pickup, String dropoffName, GeoPoint dropoff) =>
      _client.rpc('record_search', params: {
        'pickup_name': pickupName,
        'pickup_lat': pickup.lat,
        'pickup_lng': pickup.lng,
        'dropoff_name': dropoffName,
        'dropoff_lat': dropoff.lat,
        'dropoff_lng': dropoff.lng,
      });
}

final placesRepositoryProvider = Provider<PlacesRepository>(
  (ref) => PlacesRepository(Supabase.instance.client),
);

final savedPlacesProvider = FutureProvider.autoDispose<List<SavedPlace>>(
  (ref) => ref.watch(placesRepositoryProvider).saved(),
);

final recentSearchesProvider = FutureProvider.autoDispose<List<RecentSearch>>(
  (ref) => ref.watch(placesRepositoryProvider).recent(),
);
