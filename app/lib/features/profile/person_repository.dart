import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// What any signed-in user may see about someone (see person_profile() in the database):
/// first name, photo, about, preferences, rating and trips. Never the phone number or gender.
class PersonProfile {
  const PersonProfile({
    required this.id,
    required this.firstName,
    this.photoPath,
    this.about,
    this.preferences = const [],
    required this.memberSince,
    this.rating,
    this.ratingCount = 0,
    this.tripsDriven = 0,
    this.tripsRidden = 0,
  });

  factory PersonProfile.fromJson(Map<String, dynamic> r) => PersonProfile(
        id: r['id'] as String,
        firstName: r['first_name'] as String? ?? '',
        photoPath: r['photo_path'] as String?,
        about: r['about'] as String?,
        preferences: List<String>.from(r['preferences'] as List? ?? const []),
        memberSince: DateTime.parse(r['member_since'] as String).toUtc(),
        rating: (r['rating'] as num?)?.toDouble(),
        ratingCount: r['rating_count'] as int? ?? 0,
        tripsDriven: r['trips_driven'] as int? ?? 0,
        tripsRidden: r['trips_ridden'] as int? ?? 0,
      );

  final String id;
  final String firstName;
  final String? photoPath;
  final String? about;
  final List<String> preferences;
  final DateTime memberSince;
  final double? rating;
  final int ratingCount;
  final int tripsDriven;
  final int tripsRidden;
}

class PersonRepository {
  PersonRepository(this._client);

  final SupabaseClient _client;

  /// Null when the person doesn't exist or is suspended.
  Future<PersonProfile?> load(String personId) async {
    final rows = await _client.rpc('person_profile', params: {'person': personId}) as List;
    if (rows.isEmpty) return null;
    return PersonProfile.fromJson(rows.first as Map<String, dynamic>);
  }
}

final personRepositoryProvider = Provider<PersonRepository>(
  (ref) => PersonRepository(Supabase.instance.client),
);

final personProfileProvider = FutureProvider.autoDispose.family<PersonProfile?, String>(
  (ref, personId) => ref.watch(personRepositoryProvider).load(personId),
);
