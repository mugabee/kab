import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../notifications/notification_repository.dart';
import '../rides/ride_repository.dart' show GeoPoint;

/// What a rider is looking for: from where, to where, leaving around when.
class RideSearch {
  const RideSearch({
    required this.pickup,
    required this.pickupName,
    required this.dropoff,
    required this.dropoffName,
    required this.leaveAt,
  });

  final GeoPoint pickup;
  final String pickupName;
  final GeoPoint dropoff;
  final String dropoffName;
  final DateTime leaveAt; // UTC

  @override
  bool operator ==(Object other) =>
      other is RideSearch && other.pickup == pickup && other.dropoff == dropoff && other.leaveAt == leaveAt;

  @override
  int get hashCode => Object.hash(pickup, dropoff, leaveAt);
}

/// A ride found by the search (see search_rides() in the database). Everything a rider may
/// see before joining: the driver's first name and photo and the car, but no plate or phone number.
class RideMatch {
  const RideMatch({
    required this.rideId,
    required this.departureAt,
    required this.pickupLabel,
    required this.dropoffLabel,
    required this.pickup,
    required this.dropoff,
    required this.seatsOffered,
    required this.seatsLeft,
    required this.fuelCost,
    required this.shareIfJoin,
    required this.womenOnly,
    required this.alreadyJoined,
    required this.pickupWalkM,
    required this.dropoffWalkM,
    required this.driverFirstName,
    this.driverPhotoPath,
    required this.carMakeModel,
    required this.carColour,
    this.driverRating,
    this.driverRatingCount = 0,
    this.driverId,
    this.driverPreferences = const [],
    this.approveRiders = false,
    this.alreadyRequested = false,
  });

  factory RideMatch.fromJson(Map<String, dynamic> r) => RideMatch(
        rideId: r['ride_id'] as String,
        departureAt: DateTime.parse(r['departure_at'] as String).toUtc(),
        pickupLabel: r['pickup_label'] as String,
        dropoffLabel: r['dropoff_label'] as String,
        pickup: GeoPoint((r['pickup_lat'] as num).toDouble(), (r['pickup_lng'] as num).toDouble()),
        dropoff: GeoPoint((r['dropoff_lat'] as num).toDouble(), (r['dropoff_lng'] as num).toDouble()),
        seatsOffered: r['seats_offered'] as int,
        seatsLeft: r['seats_left'] as int,
        fuelCost: r['fuel_cost_rwf'] as int,
        shareIfJoin: r['share_if_join_rwf'] as int,
        womenOnly: r['women_only'] as bool,
        alreadyJoined: r['already_joined'] as bool,
        pickupWalkM: r['pickup_walk_m'] as int,
        dropoffWalkM: r['dropoff_walk_m'] as int,
        driverFirstName: r['driver_first_name'] as String? ?? '',
        driverPhotoPath: r['driver_photo_path'] as String?,
        carMakeModel: r['car_make_model'] as String,
        carColour: r['car_colour'] as String,
        driverRating: (r['driver_rating'] as num?)?.toDouble(),
        driverRatingCount: r['driver_rating_count'] as int? ?? 0,
        driverId: r['driver_id'] as String?,
        driverPreferences: List<String>.from(r['driver_preferences'] as List? ?? const []),
        approveRiders: r['approve_riders'] as bool? ?? false,
        alreadyRequested: r['already_requested'] as bool? ?? false,
      );

  final String rideId;
  final DateTime departureAt; // UTC
  final String pickupLabel;
  final String dropoffLabel;
  final GeoPoint pickup;
  final GeoPoint dropoff;
  final int seatsOffered;
  final int seatsLeft;
  final int fuelCost;
  final int shareIfJoin; // what this rider would pay if they joined now (at most)
  final bool womenOnly;
  final bool alreadyJoined;
  final int pickupWalkM; // from the rider's pickup to the driver's route
  final int dropoffWalkM;
  final String driverFirstName;
  final String? driverPhotoPath;
  final String carMakeModel;
  final String carColour;
  final double? driverRating; // average stars, null until the driver has a rating
  final int driverRatingCount;

  /// Opens the driver's profile page; null in old results.
  final String? driverId;

  /// The driver's ride preferences (no smoking, quiet ride…).
  final List<String> driverPreferences;

  /// The driver accepts each rider: riders send a request instead of reserving at once.
  final bool approveRiders;

  /// This rider has a request waiting on this ride.
  final bool alreadyRequested;
}

/// What joining with some seats would cost (see join_quote() in the database).
class JoinQuote {
  const JoinQuote({required this.perSeat, required this.total, required this.seatsLeft});

  final int perSeat;
  final int total;
  final int seatsLeft;
}

/// The quote for joining a ride with a number of seats.
final joinQuoteProvider = FutureProvider.autoDispose.family<JoinQuote?, (String, int)>(
  (ref, key) => ref.watch(tripRepositoryProvider).joinQuote(key.$1, key.$2),
);

enum RequestStatus { pending, declined, closed }

/// One of the rider's requests to join a ride that needs the driver's approval
/// (see my_requests() in the database). Accepted requests become bookings.
class RideRequest {
  const RideRequest({
    required this.id,
    required this.status,
    required this.seats,
    required this.quotedTotal,
    required this.rideId,
    required this.departureAt,
    required this.pickupLabel,
    required this.dropoffLabel,
    required this.driverFirstName,
    this.driverPhotoPath,
    this.driverId = '',
  });

  factory RideRequest.fromJson(Map<String, dynamic> r) => RideRequest(
        id: r['request_id'] as String,
        // A pending request on a ride that has left or was cancelled is shown as closed.
        status: r['ride_status'] != 'scheduled' && r['status'] == 'pending'
            ? RequestStatus.closed
            : RequestStatus.values.byName(r['status'] as String),
        seats: r['seats'] as int,
        quotedTotal: r['quoted_total_rwf'] as int,
        rideId: r['ride_id'] as String,
        departureAt: DateTime.parse(r['departure_at'] as String).toUtc(),
        pickupLabel: r['pickup_label'] as String,
        dropoffLabel: r['dropoff_label'] as String,
        driverFirstName: r['driver_first_name'] as String? ?? '',
        driverPhotoPath: r['driver_photo_path'] as String?,
        driverId: r['driver_id'] as String? ?? '',
      );

  final String id;
  final RequestStatus status;
  final int seats;
  final int quotedTotal; // the most the rider will pay if accepted (all seats)
  final String rideId;
  final DateTime departureAt;
  final String pickupLabel;
  final String dropoffLabel;
  final String driverFirstName;
  final String? driverPhotoPath;
  final String driverId;
}

/// What joining gives the rider (see book_ride() in the database).
class Booked {
  const Booked({required this.bookingId, required this.pin, required this.quotedShare});

  final String bookingId;
  final String pin;
  final int quotedShare;
}

enum BookingStatus { booked, cancelled }

enum RideStatus { scheduled, inProgress, completed, cancelled }

/// One of the rider's bookings (see my_bookings() in the database).
class MyBooking {
  const MyBooking({
    required this.bookingId,
    required this.status,
    required this.pin,
    required this.share,
    required this.quotedShare,
    required this.rideId,
    required this.rideStatus,
    required this.departureAt,
    required this.pickupLabel,
    required this.dropoffLabel,
    required this.womenOnly,
    required this.driverFirstName,
    this.driverPhotoPath,
    required this.carMakeModel,
    required this.carColour,
    required this.carPlate,
    this.boarded = false,
    this.finalShare,
    this.paidMethod,
    this.riderPaidMethod,
    this.pickup,
    this.dropoff,
    this.collectShares = false,
    this.driverId = '',
    this.driverRating,
    this.driverRatingCount = 0,
    this.myStars,
    this.seats = 1,
  });

  factory MyBooking.fromJson(Map<String, dynamic> r) => MyBooking(
        bookingId: r['booking_id'] as String,
        status: BookingStatus.values.byName(r['status'] as String),
        pin: r['pin'] as String,
        share: r['share_rwf'] as int,
        quotedShare: r['quoted_share_rwf'] as int,
        rideId: r['ride_id'] as String,
        rideStatus: switch (r['ride_status'] as String) {
          'in_progress' => RideStatus.inProgress,
          final s => RideStatus.values.byName(s),
        },
        departureAt: DateTime.parse(r['departure_at'] as String).toUtc(),
        pickupLabel: r['pickup_label'] as String,
        dropoffLabel: r['dropoff_label'] as String,
        womenOnly: r['women_only'] as bool,
        driverFirstName: r['driver_first_name'] as String? ?? '',
        driverPhotoPath: r['driver_photo_path'] as String?,
        carMakeModel: r['car_make_model'] as String,
        carColour: r['car_colour'] as String,
        carPlate: r['car_plate'] as String,
        boarded: r['boarded'] as bool? ?? false,
        finalShare: r['final_share_rwf'] as int?,
        paidMethod: r['paid_method'] as String?,
        riderPaidMethod: r['rider_paid_method'] as String?,
        pickup: r['pickup_lat'] == null
            ? null
            : GeoPoint((r['pickup_lat'] as num).toDouble(), (r['pickup_lng'] as num).toDouble()),
        dropoff: r['dropoff_lat'] == null
            ? null
            : GeoPoint((r['dropoff_lat'] as num).toDouble(), (r['dropoff_lng'] as num).toDouble()),
        collectShares: r['collect_fuel_shares'] as bool? ?? false,
        driverId: r['driver_id'] as String? ?? '',
        driverRating: (r['driver_rating'] as num?)?.toDouble(),
        driverRatingCount: r['driver_rating_count'] as int? ?? 0,
        myStars: r['my_stars'] as int?,
        seats: r['seats'] as int? ?? 1,
      );

  /// Seats reserved; [share], [quotedShare] and [finalShare] are totals for all of them.
  final int seats;
  final String bookingId;
  final BookingStatus status;
  final String pin;
  final int share; // what the rider pays now: never more than quotedShare
  final int quotedShare;
  final String rideId;
  final RideStatus rideStatus;
  final DateTime departureAt; // UTC
  final String pickupLabel;
  final String dropoffLabel;
  final bool womenOnly;
  final String driverFirstName;
  final String? driverPhotoPath;
  final String carMakeModel;
  final String carColour;
  final String carPlate;

  final bool boarded; // the driver checked the rider's PIN
  final int? finalShare; // set when the trip ends, for riders who boarded (0 while rides are free)
  final String? paidMethod; // 'momo' or 'cash', once the driver confirmed the payment
  final String? riderPaidMethod; // what the rider said they paid with ("I've paid"), before the driver confirms
  final GeoPoint? pickup; // the ride's points, for "Find this trip again"
  final GeoPoint? dropoff;
  final bool collectShares; // false during the free beta: nobody pays
  final String driverId;
  final double? driverRating; // average stars, null until the driver has a rating
  final int driverRatingCount;
  final int? myStars; // the stars this rider gave the driver for this trip

  /// The trip ended with this rider on board and they have not rated the driver yet.
  bool get canRate => rideStatus == RideStatus.completed && boarded && myStars == null;

  /// Still going ahead, and the rider is on it.
  bool get active => status == BookingStatus.booked && rideStatus != RideStatus.cancelled;

  /// Shown under "Coming up", with the PIN: not left or cancelled, and not over yet.
  /// A trip whose driver is late stays here: the rider still needs the PIN to get in.
  /// (The database cancels rides that are never started, so they don't stay for good.)
  bool get upcoming =>
      active && (rideStatus == RideStatus.inProgress || rideStatus == RideStatus.scheduled);

  /// The departure time has passed and the driver hasn't started the trip yet.
  bool get waitingForDriver =>
      active && rideStatus == RideStatus.scheduled && !departureAt.isAfter(DateTime.now());

  bool get started => rideStatus == RideStatus.inProgress;

  /// The trip ended and the rider still owes their share.
  bool get owes => rideStatus == RideStatus.completed && (finalShare ?? 0) > 0 && paidMethod == null;
}

/// Why the database refused to let the rider join, so the screen can say it clearly.
enum JoinProblem { full, notEnoughSeats, gone, alreadyJoined, womenOnly, other }

JoinProblem joinProblem(Object error) {
  if (error is! PostgrestException) return JoinProblem.other;
  final message = error.message;
  // Messages come from book_ride() (see the migrations).
  if (message.contains('is full')) return JoinProblem.full;
  if (message.contains('seats left')) return JoinProblem.notEnoughSeats;
  if (message.contains('no longer available')) return JoinProblem.gone;
  if (message.contains('already joined')) return JoinProblem.alreadyJoined;
  if (message.contains('women only')) return JoinProblem.womenOnly;
  if (message.contains('already asked')) return JoinProblem.alreadyJoined;
  return JoinProblem.other;
}

/// Finding and joining rides. Money and seats are decided by the database functions.
class TripRepository {
  TripRepository(this._client);

  final SupabaseClient _client;

  Future<List<RideMatch>> search(RideSearch search) async {
    final rows = await _client.rpc('search_rides', params: {
      'pickup_lng': search.pickup.lng,
      'pickup_lat': search.pickup.lat,
      'dropoff_lng': search.dropoff.lng,
      'dropoff_lat': search.dropoff.lat,
      'leave_at': search.leaveAt.toUtc().toIso8601String(),
    }) as List;
    return [for (final r in rows.cast<Map<String, dynamic>>()) RideMatch.fromJson(r)];
  }

  /// Joins with [seats] seats (one PIN for all of them).
  Future<Booked> join(String rideId, {int seats = 1}) async {
    final rows = await _client.rpc('book_ride', params: {'ride': rideId, 'seats': seats});
    // A function with OUT parameters answers with one row.
    final r = (rows is List ? rows.first : rows) as Map<String, dynamic>;
    return Booked(
      bookingId: r['booking_id'] as String,
      pin: r['pin'] as String,
      quotedShare: r['quoted_share_rwf'] as int,
    );
  }

  /// What joining with [seats] seats would cost now (worked out by the database).
  Future<JoinQuote?> joinQuote(String rideId, int seats) async {
    final rows = await _client.rpc('join_quote', params: {'ride': rideId, 'seats': seats}) as List;
    if (rows.isEmpty) return null;
    final r = rows.first as Map<String, dynamic>;
    return JoinQuote(perSeat: r['per_seat_rwf'] as int, total: r['total_rwf'] as int, seatsLeft: r['seats_left'] as int);
  }

  /// Asks to join a ride whose driver approves each rider. No seat is taken yet.
  Future<void> request(String rideId, {int seats = 1}) =>
      _client.rpc('request_ride', params: {'ride': rideId, 'seats': seats});

  Future<void> withdrawRequest(String requestId) =>
      _client.rpc('withdraw_request', params: {'request': requestId});

  Future<List<RideRequest>> myRequests() async {
    final rows = await _client.rpc('my_requests') as List;
    return [for (final r in rows.cast<Map<String, dynamic>>()) RideRequest.fromJson(r)];
  }

  /// "I've paid": tells the driver. It counts as paid only once the driver confirms.
  Future<void> riderPaid(String bookingId, String method) =>
      _client.rpc('rider_paid', params: {'booking': bookingId, 'method': method});

  Future<void> leave(String bookingId) => _client.rpc('cancel_booking', params: {'booking': bookingId});

  /// Whether riders pay their fuel share yet. Off during the free beta.
  Future<bool> collectFuelShares() async {
    final row = await _client.from('settings').select('collect_fuel_shares').single();
    return row['collect_fuel_shares'] as bool? ?? false;
  }

  Future<List<MyBooking>> myBookings() async {
    final rows = await _client.rpc('my_bookings') as List;
    return [for (final r in rows.cast<Map<String, dynamic>>()) MyBooking.fromJson(r)];
  }
}

final tripRepositoryProvider = Provider<TripRepository>(
  (ref) => TripRepository(Supabase.instance.client),
);

/// Whether riders pay their fuel share yet (admins switch it on after the beta).
final collectFuelSharesProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(tripRepositoryProvider).collectFuelShares(),
);

/// The results of a search. Searched again when the screen reopens.
final rideSearchProvider = FutureProvider.autoDispose.family<List<RideMatch>, RideSearch>(
  (ref, search) => ref.watch(tripRepositoryProvider).search(search),
);

/// The rider's bookings, newest ride first.
final myBookingsProvider = FutureProvider.autoDispose<List<MyBooking>>((ref) {
  // A new notification (trip started or ended, ride cancelled, share dropped) means
  // one of these trips changed, so load them again. Without this, a rider whose
  // driver had just started the trip still saw "Leave this ride".
  ref.listen(notificationsProvider, (previous, next) {
    if (previous is AsyncData && next is AsyncData) ref.invalidateSelf();
  });
  return ref.watch(tripRepositoryProvider).myBookings();
});

/// The rider's requests that are waiting, declined or closed (reloaded on each notification,
/// so an accepted request moves to the bookings at once).
final myRequestsProvider = FutureProvider.autoDispose<List<RideRequest>>((ref) {
  ref.listen(notificationsProvider, (previous, next) {
    if (previous is AsyncData && next is AsyncData) ref.invalidateSelf();
  });
  return ref.watch(tripRepositoryProvider).myRequests();
});
