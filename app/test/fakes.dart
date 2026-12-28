// Pretend versions of the server, so app tests run without Supabase.
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException, PostgrestException;
import 'package:kab/features/profile/delete_account.dart';
import 'package:kab/features/wallet/wallet_repository.dart';
import 'package:kab/features/trips/places_repository.dart';
import 'package:kab/features/auth/intro_screen.dart';
import 'package:kab/features/about/about_screen.dart';
import 'package:kab/features/driver/commission_repository.dart';
import 'package:kab/features/driver/payout_repository.dart';
import 'package:kab/features/admin/admin_repository.dart';
import 'package:kab/features/admin/settings_repository.dart';
import 'package:kab/features/auth/auth_repository.dart';
import 'package:kab/features/driver/driver_repository.dart';
import 'package:kab/features/home/server_status.dart';
import 'package:kab/features/profile/profile_repository.dart';
import 'package:kab/features/driver/fuel.dart';
import 'package:kab/features/ratings/rating_repository.dart';
import 'package:kab/features/rides/my_location.dart';
import 'package:kab/features/rides/ride_repository.dart';
import 'package:kab/features/trips/trip_repository.dart';
import 'package:kab/features/notifications/notification_repository.dart';
import 'package:kab/features/chat/chat_repository.dart';
import 'package:kab/features/safety/phone_actions.dart';
import 'package:kab/features/safety/trip_safety_repository.dart';
import 'package:kab/features/safety/safety_repository.dart';
import 'package:kab/features/profile/person_repository.dart';
import 'package:kab/l10n/language.dart';

/// Sign-in: the code 123456 always works, nothing else does.
class FakeAuthRepository implements AuthRepository {
  /// Whether SMS codes work; false means email sign-in only.
  bool smsOn = true;

  @override
  Future<bool> smsCodesOn() async => smsOn;

  FakeAuthRepository({bool signedIn = false, this.phone = '250780000002', this.email}) : isSignedIn = signedIn;

  /// The account's phone and email (a phone by default, like most KAB accounts).
  String? phone;
  String? email;

  /// Phones or emails a code was sent to for adding to the account.
  final addRequests = <String>[];

  final _changes = StreamController<bool>.broadcast();
  final sentTo = <String>[];

  @override
  bool isSignedIn;

  @override
  Future<void> Function()? get beforeSignOut => null;

  @override
  Stream<bool> get signedInChanges => _changes.stream;

  @override
  Future<void> sendCode(String phone) async {
    if (sendError != null) throw sendError!;
    sentTo.add(phone);
  }

  /// Asking for a code fails with this.
  Object? sendError;

  @override
  Future<void> verifyCode(String phone, String code) async {
    if (code != '123456') {
      throw const AuthException('bad code', code: 'otp_expired');
    }
    isSignedIn = true;
    _changes.add(true);
  }

  @override
  Future<void> signOut() async {
    isSignedIn = false;
    _changes.add(false);
  }

  @override
  ({String? phone, String? email}) get contacts => (phone: phone, email: email);

  @override
  Future<void> addContact(String to) async {
    if (sendError != null) throw sendError!;
    addRequests.add(to);
  }

  @override
  Future<void> confirmContact(String to, String code) async {
    if (code != '123456') {
      throw const AuthException('bad code', code: 'otp_expired');
    }
    if (to.contains('@')) {
      email = to;
    } else {
      phone = to.replaceFirst('+', '');
    }
  }
}

/// Profile kept in memory. Starts with [firstName] (null = brand-new user).
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({
    this.firstName,
    this.photoPath,
    this.language = 'en',
    this.isAdmin = false,
    this.gender,
    this.about,
    List<String>? preferences,
    this.contactPhone = '+250780000002',
  }) : preferences = preferences ?? [];

  /// null: this person never gave a phone number.
  String? contactPhone;

  String? firstName;
  String? photoPath;
  String language;
  bool isAdmin;
  String? gender;
  String? about;
  List<String> preferences;

  @override
  Future<Profile> loadMine() async {
    // A real phone waits for the server; tests can set a delay to copy that.
    if (loadDelay > Duration.zero) await Future<void>.delayed(loadDelay);
    if (gone) throw const AccountGoneException();
    if (loadError != null) throw loadError!;
    return _profile();
  }

  /// How long loading the profile takes (zero: instantly).
  Duration loadDelay = Duration.zero;

  /// Loading the profile fails with this (for example, no internet).
  Object? loadError;

  /// True when the account was deleted (or no longer exists) on the server.
  bool gone = false;

  Profile _profile() => Profile(
        id: 'user-1',
        firstName: firstName,
        photoPath: photoPath,
        language: language,
        isAdmin: isAdmin,
        gender: gender,
        about: about,
        preferences: List.of(preferences),
        contactPhone: contactPhone,
      );

  @override
  Future<void> saveContactPhone(String phone) async => contactPhone = phone;

  @override
  Future<void> saveAbout(String value) async => about = value.trim().isEmpty ? null : value.trim();

  @override
  Future<void> savePreferences(List<String> value) async => preferences = List.of(value);

  @override
  Future<void> saveGender(String? value) async => gender = value;

  @override
  Future<void> saveLanguage(String code) async => language = code;

  @override
  Future<void> saveFirstName(String name) async => firstName = name.trim();

  @override
  Future<String> uploadPhoto(Uint8List jpegBytes) async => photoPath = 'user-1/photo.jpg';

  @override
  Future<void> removePhoto(String path) async => photoPath = null;

  // Never answers, so tests don't try to download a real image.
  @override
  Future<String> photoUrl(String path) => Completer<String>().future;
}

/// Driver applications kept in memory. [plateTaken] pretends the plate is
/// already registered.
class FakeDriverRepository implements DriverRepository {
  FakeDriverRepository({this.application});

  DriverApplication? application;
  bool plateTaken = false;

  /// True to act as if drivers give a number for an admin to call (no SMS code).
  bool phoneByCall = false;

  @override
  Future<bool> phoneCheckedByCall() async => phoneByCall;
  final uploaded = <DriverDocument>[];
  DriverApplicationForm? lastSubmit;

  @override
  Future<DriverApplication?> loadMine() async => application;

  @override
  Future<String> uploadDocument(DriverDocument doc, Uint8List jpegBytes) async {
    uploaded.add(doc);
    return 'user-1/${doc.fileName}';
  }

  @override
  Future<void> submit(DriverApplicationForm form) async {
    if (plateTaken) {
      throw const PostgrestException(message: 'duplicate', code: '23505');
    }
    lastSubmit = form;
    application = DriverApplication(
      status: DriverStatus.pending,
      licenceNumber: form.licenceNumber,
      idDocumentPath: form.documentPaths[DriverDocument.nationalId],
      licenceDocPath: form.documentPaths[DriverDocument.licence],
      contactPhone: form.contactPhone,
      vehicle: Vehicle(
        plate: form.plate,
        makeModel: form.makeModel,
        colour: form.colour,
        passengerSeats: form.passengerSeats,
        registrationDocPath: form.documentPaths[DriverDocument.registration],
      ),
    );
  }

  // Never answers, so tests don't try to download a real image.
  @override
  Future<String> documentUrl(String path) => Completer<String>().future;
}

/// Admin actions kept in memory: a list of waiting applications, and the
/// decisions taken.
class FakeAdminRepository implements AdminRepository {
  FakeAdminRepository([List<PendingApplication>? pending]) : pending = pending ?? [];

  final List<PendingApplication> pending;
  final decisions = <({String userId, bool approve, String? reason})>[];
  final phonesChecked = <String>[];

  @override
  Future<void> markPhoneChecked(String userId) async {
    phonesChecked.add(userId);
    final i = pending.indexWhere((a) => a.userId == userId);
    final a = pending[i];
    pending[i] = PendingApplication(
      userId: a.userId,
      firstName: a.firstName,
      licenceNumber: a.licenceNumber,
      submittedAt: a.submittedAt,
      photoPath: a.photoPath,
      idDocumentPath: a.idDocumentPath,
      licenceDocPath: a.licenceDocPath,
      vehicle: a.vehicle,
      contactPhone: a.contactPhone,
      phoneCheckedAt: DateTime.now(),
      phoneConfirmedBySms: a.phoneConfirmedBySms,
    );
  }

  @override
  Future<List<PendingApplication>> listPending() async => List.of(pending);

  @override
  Future<void> decide(String userId, {required bool approve, String? reason}) async {
    decisions.add((userId: userId, approve: approve, reason: reason));
    pending.removeWhere((a) => a.userId == userId);
  }
}

/// Rides kept in memory. The quote imitates the database: each person's share is the
/// fuel cost ÷ (riders + the driver), rounded down to 50. Tests can make post() fail
/// with a database message.
class FakeRideRepository implements RideRepository {
  FakeRideRepository({List<DriverCar>? cars, this.minNoticeMinutes = 30, this.fuelCost = 3000})
      : cars = List.of(cars ?? const [DriverCar(id: 'car-1', plate: 'RAD512B', makeModel: 'Toyota Corolla', passengerSeats: 4)]);

  final List<DriverCar> cars;
  final int minNoticeMinutes;
  int fuelCost;
  int distanceM = 4000;
  final posted = <RideDraft>[];
  final postedSeries = <SeriesDraft>[];
  final quotes = <String>[]; // the car asked about in each quote
  final fuelUpdates = <({String carId, FuelDetails fuel})>[];
  PostgrestException? postError;

  static int share(int cost, int riders) => (cost / (riders + 1) / 50).floor() * 50;

  @override
  Future<PostRideSetup> loadSetup() async => PostRideSetup(cars: cars, minNoticeMinutes: minNoticeMinutes);

  @override
  Future<FuelQuote> quote(GeoPoint pickup, GeoPoint dropoff, {required String carId}) async {
    quotes.add(carId);
    final car = cars.firstWhere((c) => c.id == carId);
    return FuelQuote(
      distanceM: distanceM,
      fuel: car.fuel,
      pricePerLitre: 2938,
      fuelCost: fuelCost,
      driverShares: true,
      tooShort: distanceM < 500,
      shares: [for (var n = 1; n <= car.passengerSeats; n++) share(fuelCost, n)],
    );
  }

  @override
  Future<void> updateCarFuel(String carId, FuelDetails fuel) async {
    fuelUpdates.add((carId: carId, fuel: fuel));
    final i = cars.indexWhere((c) => c.id == carId);
    cars[i] = cars[i].withFuel(fuel);
  }

  @override
  Future<void> post(RideDraft ride) async {
    if (postError != null) throw postError!;
    posted.add(ride);
  }

  @override
  Future<int> postSeries(SeriesDraft series) async {
    if (postError != null) throw postError!;
    postedSeries.add(series);
    return series.days.length; // one ride per chosen day in the next week
  }

  // --- Your rides ---------------------------------------------------------------------
  final riders = <String, List<RideRider>>{}; // ride id -> riders who joined

  @override
  Future<List<RideRider>> ridersOf(String rideId) async => riders[rideId] ?? const [];

  final myRides = <MyRide>[];
  final mySeries = <MySeries>[];
  final updates = <({String id, int seats, DateTime? departureAt})>[];
  final cancelled = <String>[];
  final stopped = <String>[];

  /// Riders asking to join, by ride id; decisions made (request id, accepted?).
  final joinRequests = <String, List<JoinRequest>>{};
  final decisions = <(String, bool)>[];

  @override
  Future<List<JoinRequest>> requestsFor(String rideId) async => List.of(joinRequests[rideId] ?? const []);

  @override
  Future<void> decideRequest(String requestId, {required bool accept}) async {
    decisions.add((requestId, accept));
    for (final list in joinRequests.values) {
      list.removeWhere((q) => q.id == requestId);
    }
  }
  final seriesUpdates = <({String id, Set<int> days, int hour, int minute, int seats})>[];
  int keptAfterSeriesUpdate = 0;
  Object? updateSeriesError;
  PostgrestException? updateError; // makes updateRide() fail like the database would

  @override
  Future<MyRides> loadMine() async => MyRides(
        rides: [
          for (final r in myRides)
            MyRide(
              id: r.id,
              departureAt: r.departureAt,
              pickupLabel: r.pickupLabel,
              dropoffLabel: r.dropoffLabel,
              seats: r.seats,
              carSeats: r.carSeats,
              fuelCost: r.fuelCost,
              seatsBooked: r.seatsBooked,
              seriesId: r.seriesId,
              stage: stages[r.id] ?? r.stage,
              canStartAt: r.canStartAt,
              requestsWaiting: r.requestsWaiting,
            ),
        ],
        series: List.of(mySeries),
        minNoticeMinutes: minNoticeMinutes,
      );

  // --- Trip day (in memory, following the database rules) ------------------------------
  final pins = <String, String>{}; // booking id -> PIN
  bool collectShares = false;
  final stages = <String, TripStage>{};
  final boarded = <String>{};
  final paid = <String, String>{}; // booking id -> 'momo' or 'cash'
  final finalShares = <String, int>{};

  @override
  Future<DriveTrip> driveTrip(String rideId) async {
    final ride = myRides.firstWhere((r) => r.id == rideId);
    return DriveTrip(
      rideId: rideId,
      stage: stages[rideId] ?? ride.stage,
      departureAt: ride.departureAt,
      pickupLabel: ride.pickupLabel,
      dropoffLabel: ride.dropoffLabel,
      fuelCost: ride.fuelCost,
      canStartAt: ride.canStartAt,
      collectShares: collectShares,
      riders: [
        for (final r in riders[rideId] ?? const <RideRider>[])
          RideRider(
            bookingId: r.bookingId,
            firstName: r.firstName,
            photoPath: r.photoPath,
            share: finalShares[r.bookingId] ?? r.share,
            boarded: boarded.contains(r.bookingId),
            finalShare: finalShares[r.bookingId],
            paidMethod: paid[r.bookingId],
            riderId: r.riderId,
            rating: r.rating,
            ratingCount: r.ratingCount,
            myStars: r.myStars,
            riderPaidMethod: r.riderPaidMethod,
          ),
      ],
    );
  }

  @override
  Future<void> startRide(String rideId) async => stages[rideId] = TripStage.inProgress;

  @override
  Future<BoardResult> boardRider(String bookingId, String pin) async {
    if (pins[bookingId] != pin) return BoardResult.wrongPin;
    boarded.add(bookingId);
    return BoardResult.boarded;
  }

  @override
  Future<void> endRide(String rideId) async {
    stages[rideId] = TripStage.completed;
    for (final r in riders[rideId] ?? const <RideRider>[]) {
      if (boarded.contains(r.bookingId)) finalShares[r.bookingId] = collectShares ? r.share : 0;
    }
  }

  @override
  Future<void> confirmPayment(String bookingId, String method) async => paid[bookingId] = method;

  @override
  Future<void> updateRide(String rideId, {required int seats, DateTime? departureAt}) async {
    if (updateError != null) throw updateError!;
    updates.add((id: rideId, seats: seats, departureAt: departureAt));
    final i = myRides.indexWhere((r) => r.id == rideId);
    final r = myRides[i];
    myRides[i] = MyRide(
      id: r.id,
      departureAt: departureAt ?? r.departureAt,
      pickupLabel: r.pickupLabel,
      dropoffLabel: r.dropoffLabel,
      seats: seats,
      carSeats: r.carSeats,
      fuelCost: r.fuelCost,
      seatsBooked: r.seatsBooked,
      seriesId: r.seriesId,
    );
  }

  @override
  Future<void> cancelRide(String rideId) async {
    cancelled.add(rideId);
    myRides.removeWhere((r) => r.id == rideId);
  }

  @override
  Future<int> updateSeries(String seriesId, {required Set<int> days, required int hour, required int minute, required int seats}) async {
    if (updateSeriesError != null) throw updateSeriesError!;
    seriesUpdates.add((id: seriesId, days: days, hour: hour, minute: minute, seats: seats));
    return keptAfterSeriesUpdate;
  }

  @override
  Future<void> stopSeries(String seriesId) async {
    stopped.add(seriesId);
    mySeries.removeWhere((s) => s.id == seriesId);
    myRides.removeWhere((r) => r.seriesId == seriesId);
  }
}

/// Finding and joining rides. [matches] are what every search returns; joining one makes a
/// booking with PIN 4821 (or fails with [joinError]).
class FakeTripRepository implements TripRepository {
  FakeTripRepository({List<RideMatch>? matches}) : matches = matches ?? [];

  final List<RideMatch> matches;
  final List<RideSearch> searches = [];
  final List<MyBooking> bookings = [];
  final List<String> left = [];
  Object? joinError;
  bool collectShares = false;

  @override
  Future<bool> collectFuelShares() async => collectShares;

  @override
  Future<List<RideMatch>> search(RideSearch search) async {
    searches.add(search);
    return matches;
  }

  @override
  Future<Booked> join(String rideId, {int seats = 1}) async {
    if (joinError != null) throw joinError!;
    final m = matches.firstWhere((m) => m.rideId == rideId);
    joinedSeats.add(seats);
    final id = 'booking-${bookings.length + 1}';
    final quote = _quote(m, seats);
    bookings.add(MyBooking(
      bookingId: id,
      status: BookingStatus.booked,
      pin: '4821',
      share: quote.total,
      quotedShare: quote.total,
      seats: seats,
      rideId: rideId,
      rideStatus: RideStatus.scheduled,
      departureAt: m.departureAt,
      pickupLabel: m.pickupLabel,
      dropoffLabel: m.dropoffLabel,
      womenOnly: m.womenOnly,
      driverFirstName: m.driverFirstName,
      carMakeModel: m.carMakeModel,
      carColour: m.carColour,
      carPlate: 'RAD 512 B',
    ));
    return Booked(bookingId: id, pin: '4821', quotedShare: quote.perSeat);
  }

  /// Like join_quote(): one seat is the search's share; more seats share the cost with
  /// everyone already on board and the driver, rounded down to 50 RWF.
  JoinQuote _quote(RideMatch m, int seats) {
    if (seats == 1) return JoinQuote(perSeat: m.shareIfJoin, total: m.shareIfJoin, seatsLeft: m.seatsLeft);
    final people = (m.seatsOffered - m.seatsLeft) + seats + 1;
    final perSeat = m.fuelCost ~/ people ~/ 50 * 50;
    return JoinQuote(perSeat: perSeat, total: perSeat * seats, seatsLeft: m.seatsLeft);
  }

  final joinedSeats = <int>[];

  /// Requests sent (ride id, seats) and the rider's requests shown in Your trips.
  final requested = <(String, int)>[];
  final requests = <RideRequest>[];
  final withdrawn = <String>[];

  @override
  Future<void> request(String rideId, {int seats = 1}) async {
    if (joinError != null) throw joinError!;
    requested.add((rideId, seats));
  }

  /// "I've paid" taps: (booking id, method).
  final saidPaid = <(String, String)>[];

  @override
  Future<void> riderPaid(String bookingId, String method) async => saidPaid.add((bookingId, method));

  @override
  Future<void> withdrawRequest(String requestId) async {
    withdrawn.add(requestId);
    requests.removeWhere((r) => r.id == requestId);
  }

  @override
  Future<List<RideRequest>> myRequests() async => List.of(requests);

  @override
  Future<JoinQuote?> joinQuote(String rideId, int seats) async {
    final m = matches.where((m) => m.rideId == rideId).firstOrNull;
    return m == null ? null : _quote(m, seats);
  }

  @override
  Future<void> leave(String bookingId) async {
    left.add(bookingId);
    bookings.removeWhere((b) => b.bookingId == bookingId);
  }

  @override
  Future<List<MyBooking>> myBookings() async => List.of(bookings);
}

/// A ride's group chat in memory. Sending adds the message and tells listeners, like Realtime.
/// [incoming] imitates someone else writing.
class FakeNotificationRepository implements NotificationRepository {
  final List<KabNotification> list = [];
  final _arrivals = StreamController<void>.broadcast();
  int markedRead = 0;

  /// A new notification arrives (as Realtime would announce it).
  /// [aboutRide] false: not about a ride (an application, for example).
  void arrive(NotificationKind kind, {String? actorName, int? amountRwf, bool aboutRide = true}) {
    list.insert(0, KabNotification(
      id: 'n${list.length + 1}',
      kind: kind,
      rideId: aboutRide ? 'r' : null,
      pickupLabel: aboutRide ? 'Kicukiro' : null,
      dropoffLabel: aboutRide ? 'Kacyiru' : null,
      departureAt: aboutRide ? DateTime.utc(2026, 12, 15, 5) : null,
      actorName: actorName,
      amountRwf: amountRwf,
      createdAt: DateTime.now().toUtc(),
      isRead: false,
    ));
    _arrivals.add(null);
  }

  @override
  Future<List<KabNotification>> mine() async => List.of(list);

  @override
  Future<void> markAllRead() async {
    markedRead++;
    for (var i = 0; i < list.length; i++) {
      final n = list[i];
      list[i] = KabNotification(
        id: n.id, kind: n.kind, rideId: n.rideId, pickupLabel: n.pickupLabel,
        dropoffLabel: n.dropoffLabel, departureAt: n.departureAt, actorName: n.actorName,
        amountRwf: n.amountRwf, createdAt: n.createdAt, isRead: true,
      );
    }
  }

  @override
  Stream<void> arrivals() => _arrivals.stream;
}

class FakeChatRepository implements ChatRepository {
  FakeChatRepository({List<RideMember>? members}) : membersList = members ?? [];

  final List<ChatMessage> messagesList = [];
  final List<RideMember> membersList;
  final _changes = StreamController<void>.broadcast();
  bool failSend = false;
  bool badWord = false;

  void incoming(String senderId, String firstName, String body, {bool isDriver = false}) {
    messagesList.add(ChatMessage(
      id: 'm${messagesList.length + 1}',
      senderId: senderId,
      firstName: firstName,
      isDriver: isDriver,
      mine: false,
      body: body,
      sentAt: DateTime.now().toUtc(),
    ));
    _changes.add(null);
  }

  @override
  Future<List<ChatMessage>> messages(String rideId) async => List.of(messagesList);

  @override
  Future<void> send(String rideId, String body) async {
    if (failSend) throw Exception('offline');
    if (badWord) throw const PostgrestException(message: 'not allowed', code: 'KB005');
    messagesList.add(ChatMessage(
      id: 'm${messagesList.length + 1}',
      senderId: 'user-1',
      firstName: 'Me',
      isDriver: false,
      mine: true,
      body: body,
      sentAt: DateTime.now().toUtc(),
    ));
    _changes.add(null);
  }

  @override
  Future<List<RideMember>> members(String rideId) async => List.of(membersList);

  /// Unread messages per ride; opening a chat clears its count.
  final unreadCounts = <String, int>{};
  final readRides = <String>[];

  @override
  Future<Map<String, int>> unread() async => Map.of(unreadCounts);

  @override
  Future<void> markRead(String rideId) async {
    readRides.add(rideId);
    unreadCounts.remove(rideId);
  }

  @override
  Stream<void> changes(String rideId) => _changes.stream;
}

/// Reports in memory.
class FakeSafetyRepository implements SafetyRepository {
  FakeSafetyRepository([List<OpenReport>? open]) : open = open ?? [];

  final List<OpenReport> open;
  final reports = <({String userId, String rideId, ReportReason reason, String? details})>[];
  final resolved = <String>[];
  final suspended = <String>[];

  @override
  Future<void> report({required String userId, required String rideId, required ReportReason reason, String? details}) async =>
      reports.add((userId: userId, rideId: rideId, reason: reason, details: details));

  @override
  Future<List<OpenReport>> openReports() async => List.of(open);

  @override
  Future<void> resolve(String reportId, {String? note}) async {
    resolved.add(reportId);
    open.removeWhere((r) => r.id == reportId);
  }

  @override
  Future<void> setSuspended(String userId, bool suspended) async {
    if (suspended) {
      this.suspended.add(userId);
    } else {
      lifted.add(userId);
    }
    people.removeWhere((p) => p.id == userId);
    if (suspended) people.add(SuspendedPerson(id: userId, firstName: 'Jean'));
  }

  /// People blocked, and the coming rides [block] says are shared.
  final blocked = <BlockedPerson>[];
  List<SharedRide> sharedRides = [];

  @override
  Future<List<SharedRide>> block(String userId) async {
    blocked.add(BlockedPerson(id: userId, firstName: 'Jean'));
    return sharedRides;
  }

  @override
  Future<void> unblock(String userId) async => blocked.removeWhere((p) => p.id == userId);

  @override
  Future<List<BlockedPerson>> blockedPeople() async => List.of(blocked);

  /// Everyone suspended now, and whose suspension was lifted.
  final people = <SuspendedPerson>[];
  final lifted = <String>[];

  @override
  Future<List<SuspendedPerson>> suspendedPeople() async => List.of(people);
}

/// Overrides that swap the real server for the fakes above.
/// [signedOutLanguage] is the language picked on the sign-in screen: most
/// tests use English so they can look for English text; null = the real default.
/// Other people's profile pages, kept in memory by id.
class FakePersonRepository implements PersonRepository {
  FakePersonRepository([Map<String, PersonProfile>? people]) : people = people ?? {};

  final Map<String, PersonProfile> people;

  @override
  Future<PersonProfile?> load(String personId) async => people[personId];
}

List<Override> fakeServer(
  FakeAuthRepository auth,
  FakeProfileRepository profile, {
  bool reachable = true,
  String? signedOutLanguage = 'en',
  bool introSeen = true, // most tests start at the phone screen
  FakeDriverRepository? driver,
  FakeAdminRepository? admin,
  FakeRideRepository? rides,
  FakeTripRepository? trips,
  FakeChatRepository? chat,
  FakeSafetyRepository? safety,
  FakeNotificationRepository? notifications,
  FakeRatingRepository? ratings,
  FakeTripSafetyRepository? safetyTrips,
  FakeCarTracker? tracker,
  FakePhoneActions? phone,
  FakeMyLocation? location,
  FakePayoutRepository? payouts,
  FakeCommissionRepository? commission,
  FakeSettingsRepository? settings,
  FakePersonRepository? people,
  FakeWalletRepository? wallet,
  FakePlacesRepository? places,
  FakeAccountDeletion? deletion,
}) =>
    [
      commissionPctProvider.overrideWith((ref) async => 10),
      personRepositoryProvider.overrideWithValue(people ?? FakePersonRepository()),
      walletRepositoryProvider.overrideWithValue(wallet ?? FakeWalletRepository()),
      placesRepositoryProvider.overrideWithValue(places ?? FakePlacesRepository()),
      accountDeletionProvider.overrideWithValue(deletion ?? FakeAccountDeletion(auth)),
      commissionRepositoryProvider.overrideWithValue(commission ?? FakeCommissionRepository()),
      settingsRepositoryProvider.overrideWithValue(settings ?? FakeSettingsRepository()),
      payoutRepositoryProvider.overrideWithValue(payouts ?? FakePayoutRepository()),
      myLocationProvider.overrideWithValue(location ?? FakeMyLocation()),
      tripSafetyRepositoryProvider.overrideWithValue(safetyTrips ?? FakeTripSafetyRepository()),
      carTrackerProvider.overrideWithValue(tracker ?? FakeCarTracker()),
      phoneActionsProvider.overrideWithValue(phone ?? FakePhoneActions()),
      ratingRepositoryProvider.overrideWithValue(ratings ?? FakeRatingRepository()),
      notificationRepositoryProvider.overrideWithValue(notifications ?? FakeNotificationRepository()),
      chatRepositoryProvider.overrideWithValue(chat ?? FakeChatRepository()),
      safetyRepositoryProvider.overrideWithValue(safety ?? FakeSafetyRepository()),
      tripRepositoryProvider.overrideWithValue(trips ?? FakeTripRepository()),
      rideRepositoryProvider.overrideWithValue(rides ?? FakeRideRepository()),
      adminRepositoryProvider.overrideWithValue(admin ?? FakeAdminRepository()),
      driverRepositoryProvider.overrideWithValue(driver ?? FakeDriverRepository()),
      authRepositoryProvider.overrideWithValue(auth),
      profileRepositoryProvider.overrideWithValue(profile),
      serverReachableProvider.overrideWith((ref) async => reachable),
      signedOutLanguageProvider.overrideWith(() => SignedOutLanguage(initial: signedOutLanguage)),
      introSeenProvider.overrideWith(() => IntroSeen(initial: introSeen)),
    ];

/// The admin settings, in memory. Keeps a history, as the database does.
class FakeSettingsRepository implements SettingsRepository {
  final values = {
    KabSetting.petrolPrice: 2938,
    KabSetting.dieselPrice: 2927,
    KabSetting.commissionPct: 10,
    KabSetting.commissionCollectAt: 25000,
  };
  final wordList = ['zzbad', 'zzworse'];
  final changes = <SettingChange>[];

  @override
  Future<AdminSettings> load() async => AdminSettings(values: Map.of(values), paidRides: false, phoneBySms: true);

  @override
  Future<void> change(KabSetting setting, {required int expected, required int value}) async {
    if (values[setting] != expected) throw const PostgrestException(message: 'changed meanwhile', code: 'KB006');
    _record(setting.column, '$expected', '$value');
    values[setting] = value;
  }

  void _record(String item, String? before, String? after) => changes.insert(
      0, SettingChange(item: item, oldValue: before, newValue: after, changedBy: 'Alice', changedAt: DateTime.utc(2026, 12, 28, 8)));

  @override
  Future<List<String>> words() async => List.of(wordList)..sort();

  @override
  Future<bool> addWord(String word) async {
    if (wordList.contains(word.toLowerCase())) return false;
    wordList.add(word.toLowerCase());
    _record('blocked_word', null, word.toLowerCase());
    return true;
  }

  @override
  Future<void> removeWord(String word) async {
    wordList.remove(word);
    _record('blocked_word', word, null);
  }

  @override
  Future<List<SettingChange>> history() async => List.of(changes);
}

/// What drivers owe KAB, in memory. [status] null = not a driver.
class FakeCommissionRepository implements CommissionRepository {
  CommissionStatus? status = const CommissionStatus(owed: 0, collectAt: 25000, pct: 10, blocked: false);
  final balanceList = <CommissionBalance>[];
  final recorded = <({String driverId, int amount, String method})>[];

  @override
  Future<CommissionStatus?> mine() async => status;

  @override
  Future<List<CommissionBalance>> balances() async => List.of(balanceList);

  @override
  Future<void> recordPayment(String driverId, int amount, String method) async {
    recorded.add((driverId: driverId, amount: amount, method: method));
    balanceList.removeWhere((b) => b.driverId == driverId && b.owed == amount);
  }
}

/// Payment accounts in memory. [options] is what riders see after a trip, by booking id.
class FakePayoutRepository implements PayoutRepository {
  final accounts = <PayoutAccount>[];
  final options = <String, List<PayoutAccount>>{};
  bool cash = true;
  int _next = 0;

  @override
  Future<List<PayoutAccount>> mine() async => List.of(accounts);

  @override
  Future<void> add({
    required PayoutKind kind,
    String? bankName,
    required String accountName,
    required String accountNumber,
  }) async => accounts.add(
    PayoutAccount(
      id: 'a${_next++}',
      kind: kind,
      bankName: bankName,
      accountName: accountName,
      accountNumber: accountNumber,
    ),
  );

  @override
  Future<void> delete(String id) async => accounts.removeWhere((a) => a.id == id);

  @override
  Future<bool> acceptsCash() async => cash;

  @override
  Future<void> setAcceptsCash(bool accepts) async => cash = accepts;

  @override
  Future<List<PayoutAccount>> tripOptions(String bookingId) async => options[bookingId] ?? const [];
}

/// Ratings in memory: remembers what was sent.
class FakeRatingRepository implements RatingRepository {
  final List<({String rideId, String personId, int stars, String? comment})> sent = [];

  @override
  Future<void> rate({required String rideId, required String personId, required int stars, String? comment}) async =>
      sent.add((rideId: rideId, personId: personId, stars: stars, comment: comment));
}

/// Live position, SOS and share links in memory.
class FakeTripSafetyRepository implements TripSafetyRepository {
  final sent = <GeoPoint>[];
  final sos = <({String? rideId, GeoPoint? at})>[];
  final alerts = <SosAlert>[];
  final resolved = <String>[];
  final cars = StreamController<CarPosition?>.broadcast();
  CarPosition? car;
  Object? sosError;

  @override
  Future<void> sendCarPosition(String rideId, GeoPoint p) async => sent.add(p);

  @override
  Stream<CarPosition?> carPosition(String rideId) async* {
    yield car;
    yield* cars.stream;
  }

  @override
  Future<void> raiseSos({String? rideId, GeoPoint? at}) async {
    if (sosError != null) throw sosError!;
    sos.add((rideId: rideId, at: at));
  }

  @override
  Future<String> shareLink(String rideId, {required String language}) async =>
      'https://kab.example/trip-share?t=abc&lang=$language';

  @override
  Future<List<SosAlert>> openSosAlerts() async => [for (final a in alerts) if (!resolved.contains(a.id)) a];

  @override
  Future<void> resolveSos(String alertId) async => resolved.add(alertId);
}

/// The driver's GPS: tests push positions into [moves].
class FakeCarTracker implements CarTracker {
  FakeCarTracker({this.allowed = true});

  bool allowed;
  final moves = StreamController<GeoPoint>.broadcast();

  @override
  Future<bool> ready() async => allowed;

  @override
  Stream<GeoPoint> positions() => moves.stream;
}

/// Calling, opening links and sharing, remembered instead of done.
class FakePhoneActions implements PhoneActions {
  int calls112 = 0;
  final opened = <Uri>[];
  final shared = <String>[];

  @override
  Future<bool> call112() async {
    calls112++;
    return true;
  }

  @override
  Future<bool> open(Uri url) async {
    opened.add(url);
    return true;
  }

  @override
  Future<void> share(String text, {Rect? origin}) async => shared.add(text);
}

/// Where the phone is, in tests: Kigali city centre unless a test says otherwise.
class FakeMyLocation implements MyLocation {
  FakeMyLocation({this.point = const GeoPoint(-1.9441, 30.0619)});

  GeoPoint? point;

  @override
  Future<LocationResult> find() async =>
      point == null ? const LocationResult.problem(LocationProblem.denied) : LocationResult.found(point!);

  @override
  Future<void> openSettings() async {}
}

/// A wallet kept in memory (empty unless a test fills it).
class FakeWalletRepository implements WalletRepository {
  FakeWalletRepository([this.wallet = const Wallet()]);

  Wallet wallet;

  @override
  Future<Wallet> load() async => wallet;
}

/// Saved places and recent searches kept in memory, with the database's rules
/// (one Home, one Work; the same route once; the last 5).
class FakePlacesRepository implements PlacesRepository {
  final places = <SavedPlace>[];
  final searches = <RecentSearch>[];
  var _next = 0;

  @override
  Future<List<SavedPlace>> saved() async => List.of(places);

  @override
  Future<void> save(SavedPlaceKind kind, String label, String placeName, GeoPoint point) async {
    if (kind != SavedPlaceKind.other) places.removeWhere((p) => p.kind == kind);
    places.add(SavedPlace(id: 'p${_next++}', kind: kind, label: label, placeName: placeName, point: point));
  }

  @override
  Future<void> remove(String id) async => places.removeWhere((p) => p.id == id);

  @override
  Future<List<RecentSearch>> recent() async => List.of(searches);

  final alertsList = <RideAlert>[];
  final createdAlerts = <RideSearch>[];
  RideSearch? alertSearch; // what a ride alert notification opens

  @override
  Future<List<RideAlert>> alerts() async => List.of(alertsList);

  @override
  Future<void> createAlert(RideSearch search) async {
    createdAlerts.add(search);
    alertsList.add(RideAlert(
      id: 'a${alertsList.length}',
      pickupName: search.pickupName,
      dropoffName: search.dropoffName,
      leaveMinute: 450,
    ));
  }

  @override
  Future<void> removeAlert(String id) async => alertsList.removeWhere((a) => a.id == id);

  @override
  Future<RideSearch?> alertSearchFor(String rideId) async => alertSearch;

  @override
  Future<void> recordSearch(String pickupName, GeoPoint pickup, String dropoffName, GeoPoint dropoff) async {
    searches.removeWhere((s) => s.pickup == pickup && s.dropoff == dropoff);
    searches.insert(0, RecentSearch(pickupName: pickupName, pickup: pickup, dropoffName: dropoffName, dropoff: dropoff));
    if (searches.length > 5) searches.removeLast();
  }
}

/// "Delete my account" in memory: signs out like the real one, or fails during a trip.
class FakeAccountDeletion implements AccountDeletion {
  FakeAccountDeletion(this.auth);

  final FakeAuthRepository auth;
  int deleted = 0;
  bool duringTrip = false;

  @override
  Future<void> deleteMyAccount() async {
    if (duringTrip) throw const PostgrestException(message: 'Finish your trip', code: 'KB003');
    deleted++;
    await auth.signOut();
  }
}
