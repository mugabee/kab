import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Ratings after a trip. The database (rate_trip) checks that both people travelled
/// together, that the trip has ended, and that each person rates the other only once.
class RatingRepository {
  RatingRepository(this._client);

  final SupabaseClient _client;

  Future<void> rate({
    required String rideId,
    required String personId,
    required int stars,
    String? comment,
  }) => _client.rpc(
    'rate_trip',
    params: {
      'ride': rideId,
      'person': personId,
      'stars': stars,
      'comment': comment,
    },
  );
}

final ratingRepositoryProvider = Provider<RatingRepository>(
  (ref) => RatingRepository(Supabase.instance.client),
);
