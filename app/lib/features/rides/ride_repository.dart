import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A point on the map (WGS84 latitude/longitude).
class GeoPoint {
  const GeoPoint(this.lat, this.lng);

  final double lat;
  final double lng;

  /// How Postgres/PostGIS reads a point: longitude first.
  String get ewkt => 'SRID=4326;POINT($lng $lat)';

  @override
  bool operator ==(Object other) => other is GeoPoint && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);
}

/// The server's answer to "what may this trip cost?" (see fare_quote() in the database).
class FareQuote {
  const FareQuote({
    required this.distanceM,
    required this.suggested,
    required this.min,
    required this.max,
    required this.fare,
    required this.perSeat,
  });

  factory FareQuote.fromJson(Map<String, dynamic> json) => FareQuote(
        distanceM: json['distance_m'] as int,
        suggested: json['suggested'] as int,
        min: json['min'] as int,
        max: json['max'] as int,
        fare: json['fare'] as int,
        perSeat: [for (final p in json['per_seat'] as List) p as int],
      );

  final int distanceM;
  final int suggested;
  final int min; // lowest trip fare the driver may set
  final int max; // highest trip fare the driver may set
  final int fare; // the fare these per-seat prices are for
  final List<int> perSeat; // price per seat with 1, 2, 3 and 4 riders
}

/// One of the driver's cars that can be used for a ride.
class DriverCar {
  const DriverCar({required this.id, required this.plate, required this.makeModel, required this.passengerSeats});

  final String id;
  final String plate;
  final String makeModel;
  final int passengerSeats;
}

/// What the "Post a ride" screen needs before it can start.
class PostRideSetup {
  const PostRideSetup({required this.cars, required this.minNoticeMinutes});

  final List<DriverCar> cars;
  final int minNoticeMinutes;
}

/// Everything the driver fills in.
class RideDraft {
  const RideDraft({
    required this.carId,
    required this.pickup,
    required this.pickupLabel,
    required this.dropoff,
    required this.dropoffLabel,
    required this.departureAt,
    required this.seats,
    required this.tripFare,
  });

  final String carId;
  final GeoPoint pickup;
  final String pickupLabel;
  final GeoPoint dropoff;
  final String dropoffLabel;
  final DateTime departureAt; // UTC
  final int seats;
  final int tripFare;
}

/// A ride that repeats every week on the chosen days (a row in ride_series).
/// The database makes the actual rides from it, for the next 7 days and then every night.
class SeriesDraft {
  const SeriesDraft({
    required this.carId,
    required this.pickup,
    required this.pickupLabel,
    required this.dropoff,
    required this.dropoffLabel,
    required this.days,
    required this.hour,
    required this.minute,
    required this.seats,
    required this.tripFare,
  });

  final String carId;
  final GeoPoint pickup;
  final String pickupLabel;
  final GeoPoint dropoff;
  final String dropoffLabel;
  final Set<int> days; // 1 = Monday ... 7 = Sunday
  final int hour; // Kigali time
  final int minute;
  final int seats;
  final int tripFare;
}

/// One of the driver's upcoming rides, as shown on "Your rides".
class MyRide {
  const MyRide({
    required this.id,
    required this.departureAt,
    required this.pickupLabel,
    required this.dropoffLabel,
    required this.seats,
    required this.carSeats,
    required this.tripFare,
    this.seriesId,
  });

  final String id;
  final DateTime departureAt; // UTC
  final String pickupLabel;
  final String dropoffLabel;
  final int seats;
  final int carSeats; // the most seats this ride's car can offer
  final int tripFare;
  final String? seriesId; // set when the ride comes from a repeating ride

  bool get repeats => seriesId != null;
}

/// One of the driver's active repeating rides (a row in ride_series).
class MySeries {
  const MySeries({
    required this.id,
    required this.pickupLabel,
    required this.dropoffLabel,
    required this.days,
    required this.hour,
    required this.minute,
  });

  final String id;
  final String pickupLabel;
  final String dropoffLabel;
  final Set<int> days; // 1 = Monday ... 7 = Sunday
  final int hour; // Kigali time
  final int minute;
}

/// Everything "Your rides" shows.
class MyRides {
  const MyRides({required this.rides, required this.series, required this.minNoticeMinutes});

  final List<MyRide> rides; // upcoming, soonest first
  final List<MySeries> series;
  final int minNoticeMinutes;

  /// How many of the upcoming rides come from [seriesId].
  int upcomingIn(String seriesId) => rides.where((r) => r.seriesId == seriesId).length;
}

/// Why the database refused a ride, so the screen can say it clearly.
enum PostRideProblem { fareOutOfRange, tooSoon, tooManySeats, notApproved, other }

PostRideProblem postRideProblem(Object error) {
  if (error is! PostgrestException) return PostRideProblem.other;
  final message = error.message;
  // Messages come from the database triggers (see the migrations).
  if (message.contains('outside the allowed range')) return PostRideProblem.fareOutOfRange;
  if (message.contains('minutes from now') || message.contains('must be in the future')) return PostRideProblem.tooSoon;
  if (message.contains('passenger seats')) return PostRideProblem.tooManySeats;
  if (error.code == '42501') return PostRideProblem.notApproved; // row-level security
  return PostRideProblem.other;
}

/// Rides on the server. Prices come from the database, never calculated here.
class RideRepository {
  RideRepository(this._client);

  final SupabaseClient _client;

  String get _userId => _client.auth.currentUser!.id;

  Future<PostRideSetup> loadSetup() async {
    final cars = await _client
        .from('vehicles')
        .select('id, plate, make_model, passenger_seats')
        .eq('driver_id', _userId)
        .eq('is_active', true)
        .order('created_at', ascending: false);
    final settings = await _client.from('settings').select('min_notice_minutes').single();
    return PostRideSetup(
      cars: [
        for (final c in cars)
          DriverCar(
            id: c['id'] as String,
            plate: c['plate'] as String,
            makeModel: c['make_model'] as String,
            passengerSeats: c['passenger_seats'] as int,
          ),
      ],
      minNoticeMinutes: settings['min_notice_minutes'] as int,
    );
  }

  Future<FareQuote> quote(GeoPoint pickup, GeoPoint dropoff, {int? fare}) async {
    final json = await _client.rpc('fare_quote', params: {
      'pickup_lng': pickup.lng,
      'pickup_lat': pickup.lat,
      'dropoff_lng': dropoff.lng,
      'dropoff_lat': dropoff.lat,
      'trip_fare': fare,
    });
    return FareQuote.fromJson(json as Map<String, dynamic>);
  }

  Future<void> post(RideDraft ride) => _client.from('rides').insert({
        'driver_id': _userId,
        'vehicle_id': ride.carId,
        'pickup': ride.pickup.ewkt,
        'pickup_label': ride.pickupLabel.trim(),
        'dropoff': ride.dropoff.ewkt,
        'dropoff_label': ride.dropoffLabel.trim(),
        'departure_at': ride.departureAt.toUtc().toIso8601String(),
        'seats_offered': ride.seats,
        'trip_fare_rwf': ride.tripFare,
      });

  /// Saves a repeating ride and returns how many rides the database made from it.
  Future<int> postSeries(SeriesDraft series) async {
    final row = await _client
        .from('ride_series')
        .insert({
          'driver_id': _userId,
          'vehicle_id': series.carId,
          'pickup': series.pickup.ewkt,
          'pickup_label': series.pickupLabel.trim(),
          'dropoff': series.dropoff.ewkt,
          'dropoff_label': series.dropoffLabel.trim(),
          'departure_time': '${_two(series.hour)}:${_two(series.minute)}',
          'repeat_days': (series.days.toList()..sort()),
          'seats_offered': series.seats,
          'trip_fare_rwf': series.tripFare,
        })
        .select('id')
        .single();
    final rides = await _client.from('rides').select('id').eq('series_id', row['id'] as String);
    return rides.length;
  }

  /// The driver's upcoming rides and active repeating rides.
  Future<MyRides> loadMine() async {
    final now = DateTime.now().toUtc().toIso8601String();
    final rides = await _client
        .from('rides')
        .select('id, departure_at, pickup_label, dropoff_label, seats_offered, trip_fare_rwf, series_id, '
            'vehicles(passenger_seats)')
        .eq('driver_id', _userId)
        .eq('status', 'scheduled')
        .gt('departure_at', now)
        .order('departure_at', ascending: true); // soonest first (the default is newest first)
    final series = await _client
        .from('ride_series')
        .select('id, pickup_label, dropoff_label, repeat_days, departure_time')
        .eq('driver_id', _userId)
        .eq('is_active', true)
        .order('departure_time', ascending: true);
    final settings = await _client.from('settings').select('min_notice_minutes').single();
    return MyRides(
      rides: [
        for (final r in rides)
          MyRide(
            id: r['id'] as String,
            departureAt: DateTime.parse(r['departure_at'] as String).toUtc(),
            pickupLabel: r['pickup_label'] as String,
            dropoffLabel: r['dropoff_label'] as String,
            seats: r['seats_offered'] as int,
            carSeats: (r['vehicles'] as Map<String, dynamic>)['passenger_seats'] as int,
            tripFare: r['trip_fare_rwf'] as int,
            seriesId: r['series_id'] as String?,
          ),
      ],
      series: [
        for (final s in series)
          MySeries(
            id: s['id'] as String,
            pickupLabel: s['pickup_label'] as String,
            dropoffLabel: s['dropoff_label'] as String,
            days: {for (final d in s['repeat_days'] as List) d as int},
            // Postgres sends a time as "07:00:00".
            hour: int.parse((s['departure_time'] as String).substring(0, 2)),
            minute: int.parse((s['departure_time'] as String).substring(3, 5)),
          ),
      ],
      minNoticeMinutes: settings['min_notice_minutes'] as int,
    );
  }

  /// Changes a ride's seats and, for a one-off ride, its departure time.
  /// The database checks the seats against the car and the time against the minimum notice.
  Future<void> updateRide(String rideId, {required int seats, DateTime? departureAt}) =>
      _client.from('rides').update({
        'seats_offered': seats,
        if (departureAt != null) 'departure_at': departureAt.toUtc().toIso8601String(),
      }).eq('id', rideId);

  /// Cancels a ride. A cancelled ride can't be reopened (the database refuses).
  Future<void> cancelRide(String rideId) =>
      _client.from('rides').update({'status': 'cancelled'}).eq('id', rideId);

  /// Stops a repeating ride: no more rides are added at night, and its upcoming
  /// rides are cancelled. Stopping first means the nightly job can't add a new one in between.
  Future<void> stopSeries(String seriesId) async {
    await _client.from('ride_series').update({'is_active': false}).eq('id', seriesId);
    await _client
        .from('rides')
        .update({'status': 'cancelled'})
        .eq('series_id', seriesId)
        .eq('status', 'scheduled')
        .gt('departure_at', DateTime.now().toUtc().toIso8601String());
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
}

final rideRepositoryProvider = Provider<RideRepository>(
  (ref) => RideRepository(Supabase.instance.client),
);
