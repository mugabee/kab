import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import 'ride_repository.dart';

/// Why the phone's location could not be found, so the screen can say what to do.
enum LocationProblem { serviceOff, denied, deniedForever, failed }

/// The phone's current position, or the reason there is none.
class LocationResult {
  const LocationResult.found(GeoPoint this.point) : problem = null;
  const LocationResult.problem(LocationProblem this.problem) : point = null;

  final GeoPoint? point;
  final LocationProblem? problem;
}

/// Finds where the phone is. Asks for permission the first time.
/// A class behind a provider so widget tests can pretend to be anywhere.
class MyLocation {
  const MyLocation();

  Future<LocationResult> find() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult.problem(LocationProblem.serviceOff);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationResult.problem(LocationProblem.deniedForever);
      }
      if (permission == LocationPermission.denied) {
        return const LocationResult.problem(LocationProblem.denied);
      }
      final p = await Geolocator.getCurrentPosition(locationSettings: _settings);
      return LocationResult.found(GeoPoint(p.latitude, p.longitude));
    } catch (_) {
      return const LocationResult.problem(LocationProblem.failed);
    }
  }

  // On Android, read the phone's own GPS. Through Google Play services, high accuracy shows
  // Google's "Location Accuracy" consent on every tap, and fails if the user says no.
  static final LocationSettings _settings = defaultTargetPlatform == TargetPlatform.android
      ? AndroidSettings(
          accuracy: LocationAccuracy.high,
          forceLocationManager: true,
          timeLimit: const Duration(seconds: 15),
        )
      : const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15));

  /// Opens the phone's settings for KAB, after "never allow".
  Future<void> openSettings() => Geolocator.openAppSettings();
}

final myLocationProvider = Provider<MyLocation>((ref) => const MyLocation());
