import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../driver/fuel.dart';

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

/// The server's answer to "what will this trip's fuel cost, and each person's share?"
/// (see fuel_quote() in the database). The app only shows these numbers.
class FuelQuote {
  const FuelQuote({
    required this.distanceM,
    required this.fuel,
    required this.pricePerLitre,
    required this.fuelCost,
    required this.driverShares,
    required this.tooShort,
    required this.shares,
  });

  factory FuelQuote.fromJson(Map<String, dynamic> json) => FuelQuote(
        distanceM: json['distance_m'] as int,
        fuel: FuelDetails.fromRow(json),
        pricePerLitre: json['price_per_litre'] as int,
        fuelCost: json['fuel_cost'] as int,
        driverShares: json['driver_shares'] as bool,
        tooShort: json['too_short'] as bool,
        shares: [for (final p in json['shares'] as List) p as int],
      );

  final int distanceM;
  final FuelDetails fuel; // the car's fuel the cost was worked out with
  final int pricePerLitre;
  final int fuelCost; // the whole trip
  final bool driverShares; // the driver counts as one of the people sharing
  final bool tooShort; // pickup and destination are too close to post
  final List<int> shares; // each person's share with 1, 2, 3 ... riders

  /// Each person's share with [riders] riders (riders is at least 1).
  int shareWith(int riders) => shares[(riders.clamp(1, shares.length)) - 1];
}

/// One of the driver's cars that can be used for a ride.
class DriverCar {
  const DriverCar({
    required this.id,
    required this.plate,
    required this.makeModel,
    required this.passengerSeats,
    this.fuel = const FuelDetails(),
  });

  final String id;
  final String plate;
  final String makeModel;
  final int passengerSeats;
  final FuelDetails fuel;

  DriverCar withFuel(FuelDetails fuel) =>
      DriverCar(id: id, plate: plate, makeModel: makeModel, passengerSeats: passengerSeats, fuel: fuel);

  @override
  bool operator ==(Object other) => other is DriverCar && other.id == id;

  @override
  int get hashCode => id.hashCode;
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
    this.womenOnly = false,
    this.approveRiders = false,
  });

  final String carId;
  final GeoPoint pickup;
  final String pickupLabel;
  final GeoPoint dropoff;
  final String dropoffLabel;
  final DateTime departureAt; // UTC
  final int seats;
  final bool womenOnly; // only women may join (the driver must be a woman too)
  final bool approveRiders; // riders send a request; the driver accepts or declines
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
    this.womenOnly = false,
    this.approveRiders = false,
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
  final bool womenOnly; // only women may join (the driver must be a woman too)
  final bool approveRiders; // riders send a request; the driver accepts or declines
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
    required this.fuelCost,
    this.seatsBooked = 0,
    this.seriesId,
    this.stage = TripStage.scheduled,
    DateTime? canStartAt,
    this.requestsWaiting = 0,
  }) : canStartAt = canStartAt ?? departureAt;

  /// Riders asking to join (rides where the driver approves each rider).
  final int requestsWaiting;

  final String id;
  final DateTime departureAt; // UTC
  final String pickupLabel;
  final String dropoffLabel;
  final int seats;
  final int carSeats; // the most seats this ride's car can offer
  final int fuelCost; // the whole trip, set by the database
  final int seatsBooked; // riders who have joined
  final String? seriesId; // set when the ride comes from a repeating ride
  final TripStage stage;
  final DateTime canStartAt; // UTC: the driver may start the trip from this time

  bool get repeats => seriesId != null;
  bool get canStart => stage == TripStage.scheduled && !DateTime.now().toUtc().isBefore(canStartAt);
}

/// Where a ride is on the trip day.
enum TripStage { scheduled, inProgress, completed }

TripStage tripStage(String status) => switch (status) {
  'in_progress' => TripStage.inProgress,
  'completed' => TripStage.completed,
  _ => TripStage.scheduled,
};

/// A rider who joined one of the driver's rides: first name, photo and fuel share only.
class RideRider {
  const RideRider({
    required this.bookingId,
    required this.firstName,
    this.photoPath,
    required this.share,
    this.boarded = false,
    this.finalShare,
    this.paidMethod,
    this.pinLocked = false,
    this.riderId = '',
    this.rating,
    this.ratingCount = 0,
    this.myStars,
    this.seats = 1,
    this.riderPaidMethod,
  });

  /// Seats this rider reserved; [share] and [finalShare] are for all of them.
  final int seats;
  final String bookingId;
  final String firstName;
  final String? photoPath;
  final int share; // what they pay now (never more than they were quoted); the final share once the trip ends
  final bool boarded;
  final int? finalShare; // set at the end of the trip for riders on board (0 while rides are free)
  final String? paidMethod; // 'momo' or 'cash' once the driver confirmed it
  final String? riderPaidMethod; // what the rider said they paid with, before the driver confirms
  final bool pinLocked; // 10 wrong PINs: boarding refused
  final String riderId;
  final double? rating; // the rider's average stars, null until rated
  final int ratingCount;
  final int? myStars; // the stars the driver gave this rider for this ride

  bool get owes => (finalShare ?? 0) > 0 && paidMethod == null;
}

/// One of the driver's rides on the trip day (see drive_trip()).
class DriveTrip {
  const DriveTrip({
    required this.rideId,
    required this.stage,
    required this.departureAt,
    required this.pickupLabel,
    required this.dropoffLabel,
    required this.fuelCost,
    required this.canStartAt,
    required this.collectShares,
    required this.riders,
  });

  final String rideId;
  final TripStage stage;
  final DateTime departureAt; // UTC
  final String pickupLabel;
  final String dropoffLabel;
  final int fuelCost;
  final DateTime canStartAt; // UTC
  final bool collectShares; // false during the free beta
  final List<RideRider> riders;

  bool get canStart => stage == TripStage.scheduled && !DateTime.now().toUtc().isBefore(canStartAt);
}

/// What happened when the driver typed a rider's PIN.
enum BoardResult { boarded, wrongPin, locked }

/// A rider asking to join one of the driver's rides (see ride_requests_for()).
class JoinRequest {
  const JoinRequest({
    required this.id,
    required this.riderId,
    required this.firstName,
    this.photoPath,
    this.seats = 1,
    this.rating,
    this.ratingCount = 0,
  });

  final String id;
  final String riderId;
  final String firstName;
  final String? photoPath;
  final int seats;
  final double? rating;
  final int ratingCount;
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
    this.seats = 1,
    this.carSeats = 7,
  });

  final String id;
  final String pickupLabel;
  final String dropoffLabel;
  final Set<int> days; // 1 = Monday ... 7 = Sunday
  final int hour; // Kigali time
  final int minute;
  final int seats;
  final int carSeats; // the car's passenger seats (the most it can offer)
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
enum PostRideProblem { tooClose, tooSoon, tooManySeats, fewerThanBooked, notApproved, other }

PostRideProblem postRideProblem(Object error) {
  if (error is! PostgrestException) return PostRideProblem.other;
  final message = error.message;
  // Messages come from the database triggers (see the migrations).
  if (message.contains('too close')) return PostRideProblem.tooClose;
  if (message.contains('minutes from now') || message.contains('must be in the future')) return PostRideProblem.tooSoon;
  if (message.contains('passenger seats')) return PostRideProblem.tooManySeats;
  if (message.contains('rides_seats_booked_fit')) return PostRideProblem.fewerThanBooked;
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
        .select('id, plate, make_model, passenger_seats, fuel_type, litres_per_100km')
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
            fuel: FuelDetails.fromRow(c),
          ),
      ],
      minNoticeMinutes: settings['min_notice_minutes'] as int,
    );
  }

  Future<FuelQuote> quote(GeoPoint pickup, GeoPoint dropoff, {required String carId}) async {
    final json = await _client.rpc('fuel_quote', params: {
      'pickup_lng': pickup.lng,
      'pickup_lat': pickup.lat,
      'dropoff_lng': dropoff.lng,
      'dropoff_lat': dropoff.lat,
      'vehicle': carId,
    });
    return FuelQuote.fromJson(json as Map<String, dynamic>);
  }

  /// Saves the car's fuel type and fuel use. This doesn't send the driver back to review.
  Future<void> updateCarFuel(String carId, FuelDetails fuel) =>
      _client.from('vehicles').update(fuel.toRow()).eq('id', carId);

  Future<void> post(RideDraft ride) => _client.from('rides').insert({
        'driver_id': _userId,
        'vehicle_id': ride.carId,
        'pickup': ride.pickup.ewkt,
        'pickup_label': ride.pickupLabel.trim(),
        'dropoff': ride.dropoff.ewkt,
        'dropoff_label': ride.dropoffLabel.trim(),
        'departure_at': ride.departureAt.toUtc().toIso8601String(),
        'seats_offered': ride.seats,
        'women_only': ride.womenOnly,
        'approve_riders': ride.approveRiders,
        // No price: the database works out the fuel cost.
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
          'women_only': series.womenOnly,
          'approve_riders': series.approveRiders,
        })
        .select('id')
        .single();
    final rides = await _client.from('rides').select('id').eq('series_id', row['id'] as String);
    return rides.length;
  }

  /// The driver's rides still to drive (or to start, up to 2 hours late), trips in progress,
  /// trips that ended in the last day, and active repeating rides.
  Future<MyRides> loadMine() async {
    final now = DateTime.now().toUtc();
    final lateStart = now.subtract(const Duration(hours: 2)).toIso8601String();
    final dayAgo = now.subtract(const Duration(days: 1)).toIso8601String();
    final rides = await _client
        .from('rides')
        .select('id, status, departure_at, pickup_label, dropoff_label, seats_offered, seats_booked, fuel_cost_rwf, '
            'series_id, vehicles(passenger_seats)')
        .eq('driver_id', _userId)
        .or('and(status.eq.scheduled,departure_at.gt.$lateStart),status.eq.in_progress,'
            'and(status.eq.completed,ended_at.gt.$dayAgo)')
        .order('departure_at', ascending: true); // soonest first (the default is newest first)
    final series = await _client
        .from('ride_series')
        .select('id, pickup_label, dropoff_label, repeat_days, departure_time, seats_offered, vehicles(passenger_seats)')
        .eq('driver_id', _userId)
        .eq('is_active', true)
        .order('departure_time', ascending: true);
    final settings = await _client.from('settings').select('min_notice_minutes, trip_start_early_minutes').single();
    final waiting = {
      for (final w in (await _client.rpc('my_pending_requests') as List).cast<Map<String, dynamic>>())
        w['ride_id'] as String: w['waiting'] as int,
    };
    final early = Duration(minutes: settings['trip_start_early_minutes'] as int);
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
            fuelCost: r['fuel_cost_rwf'] as int,
            seatsBooked: r['seats_booked'] as int,
            seriesId: r['series_id'] as String?,
            requestsWaiting: waiting[r['id']] ?? 0,
            stage: tripStage(r['status'] as String),
            canStartAt: DateTime.parse(r['departure_at'] as String).toUtc().subtract(early),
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
            seats: s['seats_offered'] as int,
            carSeats: (s['vehicles'] as Map<String, dynamic>)['passenger_seats'] as int,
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

  /// The riders who joined one of the driver's rides (the database leaves out their PINs).
  Future<List<RideRider>> ridersOf(String rideId) async {
    final rows = await _client.rpc('ride_riders', params: {'ride': rideId}) as List;
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        RideRider(
          bookingId: r['booking_id'] as String,
          firstName: r['first_name'] as String? ?? '',
          photoPath: r['photo_path'] as String?,
          share: r['share_rwf'] as int,
          boarded: r['boarded'] as bool? ?? false,
          finalShare: r['final_share_rwf'] as int?,
          paidMethod: r['paid_method'] as String?,
          pinLocked: r['pin_locked'] as bool? ?? false,
          riderId: r['rider_id'] as String? ?? '',
          rating: (r['rating'] as num?)?.toDouble(),
          ratingCount: r['rating_count'] as int? ?? 0,
          myStars: r['my_stars'] as int?,
          seats: r['seats'] as int? ?? 1,
          riderPaidMethod: r['rider_paid_method'] as String?,
        ),
    ];
  }

  /// One ride's trip screen: its stage and riders.
  Future<DriveTrip> driveTrip(String rideId) async {
    final rows = await _client.rpc('drive_trip', params: {'ride': rideId}) as List;
    final r = rows.single as Map<String, dynamic>;
    return DriveTrip(
      rideId: r['ride_id'] as String,
      stage: tripStage(r['status'] as String),
      departureAt: DateTime.parse(r['departure_at'] as String).toUtc(),
      pickupLabel: r['pickup_label'] as String,
      dropoffLabel: r['dropoff_label'] as String,
      fuelCost: r['fuel_cost_rwf'] as int,
      canStartAt: DateTime.parse(r['can_start_at'] as String).toUtc(),
      collectShares: r['collect_fuel_shares'] as bool,
      riders: await ridersOf(rideId),
    );
  }

  Future<void> startRide(String rideId) => _client.rpc('start_ride', params: {'ride': rideId});

  /// Checks the PIN the rider shows. The database counts wrong tries and locks after 10.
  Future<BoardResult> boardRider(String bookingId, String pin) async {
    final result = await _client.rpc('board_rider', params: {'booking': bookingId, 'pin': pin}) as String;
    return switch (result) {
      'boarded' => BoardResult.boarded,
      'locked' => BoardResult.locked,
      _ => BoardResult.wrongPin,
    };
  }

  Future<void> endRide(String rideId) => _client.rpc('end_ride', params: {'ride': rideId});

  /// [method] is 'momo' or 'cash'.
  Future<void> confirmPayment(String bookingId, String method) =>
      _client.rpc('confirm_payment', params: {'booking': bookingId, 'method': method});

  /// Cancels a ride. A cancelled ride can't be reopened (the database refuses).
  Future<void> cancelRide(String rideId) =>
      _client.from('rides').update({'status': 'cancelled'}).eq('id', rideId);

  /// Changes a repeating ride's days, time (Kigali) and seats (see update_series() in the
  /// database). Upcoming rides nobody joined move to the new schedule; rides riders have
  /// joined keep their time. Returns how many joined rides kept their old day or time.
  Future<int> updateSeries(String seriesId, {required Set<int> days, required int hour, required int minute, required int seats}) async {
    final kept = await _client.rpc('update_series', params: {
      'series': seriesId,
      'new_time': '${_two(hour)}:${_two(minute)}',
      'new_days': days.toList()..sort(),
      'new_seats': seats,
    });
    return kept as int;
  }

  /// Riders asking to join one of the driver's rides.
  Future<List<JoinRequest>> requestsFor(String rideId) async {
    final rows = await _client.rpc('ride_requests_for', params: {'ride': rideId}) as List;
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        JoinRequest(
          id: r['request_id'] as String,
          riderId: r['rider_id'] as String,
          firstName: r['first_name'] as String? ?? '',
          photoPath: r['photo_path'] as String?,
          seats: r['seats'] as int,
          rating: (r['rating'] as num?)?.toDouble(),
          ratingCount: r['rating_count'] as int? ?? 0,
        ),
    ];
  }

  /// Accepts (the rider gets a booking and a PIN) or declines a request.
  Future<void> decideRequest(String requestId, {required bool accept}) =>
      _client.rpc('decide_request', params: {'request': requestId, 'accept': accept});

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
