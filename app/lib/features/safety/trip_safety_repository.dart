import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/env.dart';
import '../rides/ride_repository.dart' show GeoPoint;

/// Where the car was last seen during a trip (see ride_locations in the database).
class CarPosition {
  const CarPosition({required this.point, required this.at});

  factory CarPosition.fromJson(Map<String, dynamic> r) => CarPosition(
    point: GeoPoint((r['lat'] as num).toDouble(), (r['lng'] as num).toDouble()),
    at: DateTime.parse(r['updated_at'] as String).toUtc(),
  );

  final GeoPoint point;
  final DateTime at; // UTC
}

/// An open SOS alert, for admins (see open_sos_alerts()).
class SosAlert {
  const SosAlert({
    required this.id,
    required this.createdAt,
    required this.firstName,
    this.phone,
    this.rideLabel,
    this.point,
  });

  factory SosAlert.fromJson(Map<String, dynamic> r) => SosAlert(
    id: r['alert_id'] as String,
    createdAt: DateTime.parse(r['created_at'] as String).toUtc(),
    firstName: r['first_name'] as String? ?? '',
    phone: _withPlus(r['phone'] as String?),
    rideLabel: r['ride_label'] as String?,
    point: r['lat'] == null || r['lng'] == null
        ? null
        : GeoPoint((r['lat'] as num).toDouble(), (r['lng'] as num).toDouble()),
  );

  /// Supabase keeps sign-in numbers without the "+" (250780000001): add it back, so the
  /// number reads as international and dials from any phone.
  static String? _withPlus(String? phone) =>
      phone == null || phone.isEmpty || phone.startsWith('+')
      ? phone
      : '+$phone';

  final String id;
  final DateTime createdAt; // UTC
  final String firstName;
  final String? phone; // shown to admins only, to call back
  final String? rideLabel;
  final GeoPoint? point;
}

/// Live car position, SOS and trip-sharing links. Who may see or do what is decided by the
/// database functions (update_ride_location, raise_sos, share_trip).
class TripSafetyRepository {
  TripSafetyRepository(this._client);

  final SupabaseClient _client;

  /// The driver's phone sends the car's position during the trip.
  Future<void> sendCarPosition(String rideId, GeoPoint p) => _client.rpc(
    'update_ride_location',
    params: {'ride': rideId, 'lat': p.lat, 'lng': p.lng},
  );

  /// The car's latest position now, then each time it moves (Realtime), for the trip's riders.
  Stream<CarPosition?> carPosition(String rideId) => _client
      .from('ride_locations')
      .stream(primaryKey: ['ride_id'])
      .eq('ride_id', rideId)
      .map((rows) => rows.isEmpty ? null : CarPosition.fromJson(rows.first));

  /// Alerts KAB's admins. Returns normally even if the phone has no position.
  Future<void> raiseSos({String? rideId, GeoPoint? at}) => _client.rpc(
    'raise_sos',
    params: {'ride': rideId, 'lat': at?.lat, 'lng': at?.lng},
  );

  /// A private link to the trip, for family or friends. It stops working when the trip ends.
  Future<String> shareLink(String rideId, {required String language}) async {
    final token =
        await _client.rpc('share_trip', params: {'ride': rideId}) as String;
    // The address the family opens: the project's public address (on an Android
    // emulator this is the computer's local address, which only works on that computer).
    return '${Env.supabaseUrl}/functions/v1/trip-share?t=$token&lang=$language';
  }

  Future<List<SosAlert>> openSosAlerts() async {
    final rows = await _client.rpc('open_sos_alerts') as List;
    return [
      for (final r in rows.cast<Map<String, dynamic>>()) SosAlert.fromJson(r),
    ];
  }

  Future<void> resolveSos(String alertId) =>
      _client.rpc('resolve_sos', params: {'alert': alertId});
}

final tripSafetyRepositoryProvider = Provider<TripSafetyRepository>(
  (ref) => TripSafetyRepository(Supabase.instance.client),
);

final openSosAlertsProvider = FutureProvider.autoDispose<List<SosAlert>>(
  (ref) => ref.watch(tripSafetyRepositoryProvider).openSosAlerts(),
);

/// Follows the driver's phone while a trip is under way. Behind a provider so widget
/// tests can drive the car themselves.
class CarTracker {
  const CarTracker();

  /// Asks for location permission if needed. False if the driver said no or GPS is off.
  Future<bool> ready() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return false;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
    } catch (_) {
      return false;
    }
  }

  /// A new position each time the car has moved about 25 metres.
  Stream<GeoPoint> positions() => Geolocator.getPositionStream(
    locationSettings: defaultTargetPlatform == TargetPlatform.android
        // The phone's own GPS, as in MyLocation (no Google consent popup each time).
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 25,
            forceLocationManager: true,
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 25,
          ),
  ).map((p) => GeoPoint(p.latitude, p.longitude));
}

final carTrackerProvider = Provider<CarTracker>((ref) => const CarTracker());
