// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get phoneTitle => 'Enter your phone number';

  @override
  String get phoneSubtitle => 'We will send you a 6-digit code by SMS.';

  @override
  String get phoneFormatError =>
      'Enter a Rwandan mobile number, for example 078 123 4567';

  @override
  String get sendCode => 'Send code';

  @override
  String get codeTitle => 'Enter the code';

  @override
  String codeSentTo(String phone) {
    return 'We sent a 6-digit code to $phone.';
  }

  @override
  String get continueButton => 'Continue';

  @override
  String resendIn(int seconds) {
    return 'Resend code in $seconds s';
  }

  @override
  String get resendCode => 'Resend code';

  @override
  String get newCodeSent => 'A new code is on its way.';

  @override
  String get changePhone => 'Change phone number';

  @override
  String get errorNoConnection =>
      'Cannot reach the server. Check your internet connection and try again.';

  @override
  String get errorWrongCode =>
      'That code is wrong or has expired. Check it or ask for a new one.';

  @override
  String get errorTooManyTries =>
      'Too many tries. Please wait a few minutes and try again.';

  @override
  String get errorSmsFailed =>
      'We could not send the SMS. Try again in a few minutes. You can also sign in by email.';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get errorCouldNotSave =>
      'Could not save. Check your connection and try again.';

  @override
  String get welcomeTitle => 'Welcome to KAB';

  @override
  String get welcomeSubtitle =>
      'Other riders and drivers will see your first name and photo.';

  @override
  String get addPhotoOptional => 'Add a photo (optional)';

  @override
  String get addPhoto => 'Add photo';

  @override
  String get changePhoto => 'Change photo';

  @override
  String get removePhoto => 'Remove';

  @override
  String get takePhoto => 'Take a photo';

  @override
  String get chooseFromGallery => 'Choose from gallery';

  @override
  String get firstName => 'First name';

  @override
  String get nameEmpty => 'Please enter your first name.';

  @override
  String get nameTooLong => 'Please use 50 characters or fewer.';

  @override
  String get profileTitle => 'Profile';

  @override
  String get saveName => 'Save name';

  @override
  String get nameSaved => 'Name saved';

  @override
  String get photoSaved => 'Photo saved';

  @override
  String get photoRemoved => 'Photo removed';

  @override
  String get language => 'Language';

  @override
  String get signOut => 'Sign out';

  @override
  String helloName(String name) {
    return 'Hello, $name';
  }

  @override
  String get profileLoadError =>
      'Could not load your profile. Check your connection.';

  @override
  String get tryAgain => 'Try again';

  @override
  String get driverCardTitle => 'Drive with KAB';

  @override
  String get driverCardBody =>
      'Share the empty seats in your car and split the cost of your trips.';

  @override
  String get becomeDriver => 'Become a driver';

  @override
  String get driverPendingTitle => 'Application sent';

  @override
  String get driverPendingBody => 'We are checking your documents.';

  @override
  String get editApplication => 'Edit application';

  @override
  String get driverApprovedTitle => 'You are a KAB driver';

  @override
  String get driverApprovedBody =>
      'You can now post rides and share your empty seats.';

  @override
  String get driverRejectedTitle => 'Your application was not approved';

  @override
  String driverRejectedReason(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get fixAndResend => 'Fix and send again';

  @override
  String get documentsSection => '1. Your documents';

  @override
  String get documentsPrivate => 'Only the KAB team can see these photos.';

  @override
  String get licenceNumber => 'Driving licence number';

  @override
  String get nationalIdPhoto => 'National ID';

  @override
  String get licencePhoto => 'Driving licence';

  @override
  String get carSection => '2. Your car';

  @override
  String get plate => 'Plate number';

  @override
  String get makeModel => 'Make and model';

  @override
  String get makeModelHint => 'For example Toyota Corolla';

  @override
  String get colour => 'Colour';

  @override
  String get passengerSeats => 'Seats for passengers';

  @override
  String get registrationPhoto => 'Registration card (carte jaune)';

  @override
  String get sendApplication => 'Send application';

  @override
  String get fieldRequired => 'Please fill this in.';

  @override
  String get licenceInvalid =>
      'Enter the number exactly as it is written on your licence.';

  @override
  String get plateInvalid =>
      'Enter a valid plate number, for example RAB 123 C.';

  @override
  String get plateTaken => 'This plate is already registered with KAB.';

  @override
  String get photoRequired => 'Please add this photo.';

  @override
  String get adminCardTitle => 'Driver applications';

  @override
  String adminWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count applications waiting',
      one: '1 application waiting',
      zero: 'No applications waiting',
    );
    return '$_temp0';
  }

  @override
  String get adminReview => 'Review';

  @override
  String get adminNoPending => 'No applications are waiting.';

  @override
  String adminSentAt(String time) {
    return 'Sent $time';
  }

  @override
  String get adminNoCar => 'No car added';

  @override
  String get adminApprove => 'Approve';

  @override
  String get adminReject => 'Reject';

  @override
  String adminApproveConfirm(String name) {
    return 'Approve $name as a driver?';
  }

  @override
  String get adminRejectTitle => 'Why are you rejecting this application?';

  @override
  String get adminRejectHint => 'The driver will see this reason.';

  @override
  String get cancel => 'Cancel';

  @override
  String adminApproved(String name) {
    return '$name is now a driver.';
  }

  @override
  String get adminRejected => 'Application rejected.';

  @override
  String get adminDocuments => 'Documents';

  @override
  String get adminCar => 'Car';

  @override
  String get adminOwnApplication =>
      'This is your own application. Another admin must review it.';

  @override
  String get postRide => 'Post a ride';

  @override
  String get whereSection => 'Where';

  @override
  String get pickupPlace => 'Pickup';

  @override
  String get destinationPlace => 'Destination';

  @override
  String get chooseOnMap => 'Choose on map';

  @override
  String get changePlace => 'Change';

  @override
  String get placeChosen => 'Chosen on the map';

  @override
  String get placeNotChosen => 'Not chosen yet';

  @override
  String get placeName => 'Name of the place';

  @override
  String get placeNameHint => 'e.g. Kimironko market';

  @override
  String get placeRequired => 'Choose this place on the map.';

  @override
  String get placeNameRequired => 'Write a name riders will recognise.';

  @override
  String get placesTooClose => 'Pickup and destination are too close together.';

  @override
  String get useThisPlace => 'Use this place';

  @override
  String get whenSection => 'When';

  @override
  String get chooseDate => 'Choose a date';

  @override
  String get chooseTime => 'Choose a time';

  @override
  String get whenRequired => 'Choose the date and time of departure.';

  @override
  String kigaliTimeNote(int minutes) {
    return 'Kigali time. At least $minutes minutes from now.';
  }

  @override
  String departureTooSoon(int minutes) {
    return 'Choose a time at least $minutes minutes from now.';
  }

  @override
  String get carAndSeats => 'Car and seats';

  @override
  String get seatsOffered => 'Seats for riders';

  @override
  String get noCar => 'Add your car in your driver application first.';

  @override
  String ridersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'With $count riders',
      one: 'With 1 rider',
    );
    return '$_temp0';
  }

  @override
  String tooManySeats(int seats) {
    return 'Your car has only $seats seats for passengers.';
  }

  @override
  String get notApprovedDriver => 'Only approved drivers can post rides.';

  @override
  String get postRideButton => 'Post ride';

  @override
  String get ridePosted => 'Ride posted';

  @override
  String get checkMarkedItems => 'Check the items marked in red above.';

  @override
  String get repeatOnce => 'Once';

  @override
  String get repeatWeekly => 'Every week';

  @override
  String get weekdaysShort => 'Mon,Tue,Wed,Thu,Fri,Sat,Sun';

  @override
  String get daysRequired => 'Choose at least one day.';

  @override
  String get timeRequired => 'Choose the time of departure.';

  @override
  String get repeatNote =>
      'Kigali time. Rides are added for the next 7 days, then every night.';

  @override
  String seriesSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Repeating ride saved. $count rides added for the next 7 days.',
      one: 'Repeating ride saved. 1 ride added for the next 7 days.',
    );
    return '$_temp0';
  }

  @override
  String get myRides => 'Your rides';

  @override
  String get noRidesYet => 'No upcoming rides. Rides you post appear here.';

  @override
  String get repeatingRides => 'Repeating rides';

  @override
  String get everyDay => 'Every day';

  @override
  String everyDays(String days) {
    return 'Every $days';
  }

  @override
  String seatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seats',
      one: '1 seat',
    );
    return '$_temp0';
  }

  @override
  String get seriesTimeNote =>
      'This ride repeats every week. To change its time or days, use Edit under Repeating rides.';

  @override
  String get saveChanges => 'Save changes';

  @override
  String get rideSaved => 'Changes saved';

  @override
  String get cancelRide => 'Cancel ride';

  @override
  String get cancelRideQuestion => 'Cancel this ride?';

  @override
  String get cancelRideBody =>
      'Riders will no longer see it. A cancelled ride can\'t be reopened.';

  @override
  String get keepRide => 'Keep ride';

  @override
  String get rideCancelled => 'Ride cancelled';

  @override
  String get stopSeries => 'Stop';

  @override
  String get stopSeriesQuestion => 'Stop this repeating ride?';

  @override
  String stopSeriesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'No new rides will be added, and its $count upcoming rides will be cancelled.',
      one: 'No new rides will be added, and its upcoming ride will be cancelled.',
      zero: 'No new rides will be added.',
    );
    return '$_temp0';
  }

  @override
  String get keepSeries => 'Keep it';

  @override
  String get seriesStopped => 'Repeating ride stopped';

  @override
  String get searchPlaceHint => 'Search a place';

  @override
  String get clearSearch => 'Clear';

  @override
  String get noPlacesFound =>
      'No places found. Try another name, or move the map.';

  @override
  String get placeSearchFailed =>
      'Search isn\'t working right now. Move the map to the place instead.';

  @override
  String get useMyLocation => 'Use my location';

  @override
  String get locationOff =>
      'Location is off. Turn it on in your phone\'s settings.';

  @override
  String get locationDenied =>
      'KAB needs your permission to find your location.';

  @override
  String get locationDeniedForever =>
      'Location is blocked for KAB. Allow it in Settings.';

  @override
  String get locationFailed =>
      'Your location couldn\'t be found. Move the map instead.';

  @override
  String get openSettings => 'Settings';

  @override
  String get fuelSection => 'Sharing the cost';

  @override
  String get fuelAfterPlaces =>
      'Choose the pickup and destination to see the trip cost.';

  @override
  String fuelTripLine(String cost, String km) {
    return 'Trip cost $cost · $km km';
  }

  @override
  String fuelCarLine(String fuel, String litres) {
    return '$fuel, $litres L per 100 km';
  }

  @override
  String get changeFuel => 'Change';

  @override
  String fuelShareFull(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Each person\'s share with $count riders',
      one: 'Each person\'s share with 1 rider',
    );
    return '$_temp0';
  }

  @override
  String get perSeatTitle => 'Each person pays';

  @override
  String get fuelExplainShared =>
      'You and your riders share the cost of the trip. Riders pay you their part directly after the ride. Amounts are rounded down, so you never make a profit.';

  @override
  String get fuelExplainRiders =>
      'Your riders share the cost of the trip. They pay you their part directly after the ride. Amounts are rounded down, so you never make a profit.';

  @override
  String get fuelType => 'Fuel';

  @override
  String get petrol => 'Petrol';

  @override
  String get diesel => 'Diesel';

  @override
  String get litresPer100km => 'Fuel use (litres per 100 km)';

  @override
  String get litresHint => 'Most small cars use 6 to 9 litres.';

  @override
  String get litresInvalid => 'Enter a number between 3 and 30.';

  @override
  String get carFuelTitle => 'Your car\'s fuel';

  @override
  String get save => 'Save';

  @override
  String myRideFuel(String amount) {
    return 'Trip cost $amount';
  }

  @override
  String seatsTaken(int taken, int total) {
    return '$taken of $total seats taken';
  }

  @override
  String get ridersJoined => 'Riders who joined';

  @override
  String get noRidersYet => 'No riders yet.';

  @override
  String riderShare(String amount) {
    return 'Travel cost $amount';
  }

  @override
  String fewerSeatsThanRiders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count riders have joined. You can\'t offer fewer seats.',
      one: '1 rider has joined. You can\'t offer fewer seats.',
    );
    return '$_temp0';
  }

  @override
  String get cancelRideRidersNote =>
      'The riders who joined will see that the ride is cancelled.';

  @override
  String get findRideTitle => 'Need a ride?';

  @override
  String get findRideBody => 'Find a driver going your way and share the cost.';

  @override
  String get whereTo => 'Where to?';

  @override
  String get yourTrips => 'Your trips';

  @override
  String get leaveAround => 'Leave around';

  @override
  String get findRides => 'Find rides';

  @override
  String get searchNeedsPlaces =>
      'Choose where you start and where you are going.';

  @override
  String ridesFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rides along your way',
      one: '1 ride along your way',
      zero: 'No rides found',
    );
    return '$_temp0';
  }

  @override
  String get noRidesFound =>
      'No rides along your way at that time. Try another time, or check again later.';

  @override
  String get listView => 'List';

  @override
  String get mapView => 'Map';

  @override
  String leavesAt(String time) {
    return 'Leaves $time';
  }

  @override
  String seatsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seats left',
      one: '1 seat left',
    );
    return '$_temp0';
  }

  @override
  String walkToRoute(int metres) {
    return '$metres m from your pickup';
  }

  @override
  String get womenOnly => 'Women only';

  @override
  String get joinedLabel => 'Joined';

  @override
  String carLine(String model, String colour) {
    return '$model · $colour';
  }

  @override
  String get yourFuelShare => 'Your travel cost';

  @override
  String get shareNote =>
      'It goes down if more riders join. You never pay more than this.';

  @override
  String payDriverDirectly(String name) {
    return 'Pay $name directly after the ride.';
  }

  @override
  String tripFuelTotal(String amount) {
    return 'Cost of the whole trip: $amount';
  }

  @override
  String get reserveSeat => 'Reserve seat';

  @override
  String seatReserved(String pin) {
    return 'Seat reserved. Your boarding PIN is $pin.';
  }

  @override
  String get alreadyJoinedNote =>
      'You have joined this ride. See it in Your trips.';

  @override
  String get openYourTrips => 'Open your trips';

  @override
  String get joinFull => 'This ride is full.';

  @override
  String get joinGone => 'This ride is no longer available.';

  @override
  String get joinWomenOnly => 'This ride is for women only.';

  @override
  String get noTripsYet => 'You haven\'t joined a ride yet.';

  @override
  String get upcomingTrips => 'Coming up';

  @override
  String get pastTrips => 'Earlier';

  @override
  String get boardingPin => 'Boarding PIN';

  @override
  String get pinNote => 'Tell the driver this PIN when you get in.';

  @override
  String plateLine(String plate) {
    return 'Plate $plate';
  }

  @override
  String get leaveRide => 'Leave this ride';

  @override
  String get leaveRideQuestion => 'Leave this ride?';

  @override
  String get leaveRideBody => 'Your seat goes back to other riders.';

  @override
  String get keepSeat => 'Keep my seat';

  @override
  String get rideLeft => 'You left the ride';

  @override
  String tripWaitingForDriver(String name) {
    return 'Waiting for $name to start the trip';
  }

  @override
  String get tripCancelledByDriver => 'This ride was cancelled.';

  @override
  String get tripYouLeft => 'You left this ride.';

  @override
  String get changeSearch => 'Change';

  @override
  String get groupChat => 'Group chat';

  @override
  String get chatEmpty =>
      'No messages yet. Say where you will wait, or ask a question.';

  @override
  String get chatHint => 'Message';

  @override
  String get chatSend => 'Send';

  @override
  String get chatDriverTag => 'Driver';

  @override
  String get block => 'Block';

  @override
  String get unblock => 'Unblock';

  @override
  String blockPerson(String name) {
    return 'Block $name';
  }

  @override
  String reportOrBlock(String name) {
    return 'Report or block $name';
  }

  @override
  String blockQuestion(String name) {
    return 'Block $name?';
  }

  @override
  String blockBody(String name) {
    return 'You won\'t see each other\'s rides or join the same ones, and you won\'t see $name\'s chat messages. $name is not told. You can unblock in Profile.';
  }

  @override
  String personBlocked(String name) {
    return '$name is blocked';
  }

  @override
  String blockSharedTitle(String name) {
    return 'You share a ride with $name';
  }

  @override
  String get blockSharedRider =>
      'This ride still goes ahead. Do you want to leave it?';

  @override
  String get blockSharedDriver =>
      'This ride still goes ahead. You can cancel it in Your rides.';

  @override
  String get blockedPeople => 'People you blocked';

  @override
  String get chatBadWord =>
      'Message not sent: it has a word that isn\'t allowed. Please change it.';

  @override
  String get chatNotSent =>
      'Message not sent. Check your connection and try again.';

  @override
  String get chatNotMember => 'Only people in this ride can read its chat.';

  @override
  String get peopleInRide => 'People in this ride';

  @override
  String reportPerson(String name) {
    return 'Report $name';
  }

  @override
  String reportIntro(String name) {
    return 'Tell us what happened. $name will not see who reported them.';
  }

  @override
  String get reasonUnsafeDriving => 'Unsafe driving';

  @override
  String get reasonHarassment => 'Harassment or threats';

  @override
  String get reasonInappropriateMessages => 'Inappropriate messages';

  @override
  String get reasonNoShow => 'Did not show up';

  @override
  String get reasonOther => 'Something else';

  @override
  String get reportDetails => 'What happened (optional)';

  @override
  String get sendReport => 'Send report';

  @override
  String get reportSent =>
      'Report sent. Thank you, the KAB team will look at it.';

  @override
  String get reportsTitle => 'Reports';

  @override
  String reportsWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open reports',
      one: '1 open report',
      zero: 'No open reports',
    );
    return '$_temp0';
  }

  @override
  String get noOpenReports => 'No open reports.';

  @override
  String reportLine(String reporter, String reported) {
    return '$reporter reported $reported';
  }

  @override
  String get markResolved => 'Mark as resolved';

  @override
  String suspendUser(String name) {
    return 'Suspend $name';
  }

  @override
  String get suspendedPeople => 'Suspended people';

  @override
  String get liftSuspension => 'Lift suspension';

  @override
  String liftSuspensionQuestion(String name) {
    return 'Lift $name\'s suspension?';
  }

  @override
  String liftSuspensionBody(String name) {
    return '$name will be able to use KAB again. Rides that were cancelled stay cancelled.';
  }

  @override
  String get userSuspended => 'Suspended';

  @override
  String suspendQuestion(String name) {
    return 'Suspend $name?';
  }

  @override
  String suspendBody(String name) {
    return '$name will not be able to post, join or write in chats until an admin lifts the suspension. If $name drives, their coming rides are cancelled and the riders are told.';
  }

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get noNotifications =>
      'Nothing new. You will see here when someone joins or leaves your ride, when your travel cost drops, or when a ride is cancelled.';

  @override
  String notifRiderJoined(String name) {
    return '$name joined your ride';
  }

  @override
  String notifRiderLeft(String name) {
    return '$name left your ride';
  }

  @override
  String notifShareDropped(String amount) {
    return 'Your travel cost dropped to $amount';
  }

  @override
  String get notifDriverApproved =>
      'You are approved as a driver. You can now post rides.';

  @override
  String get notifDriverRejected =>
      'Your driver application needs changes. See the reason in KAB.';

  @override
  String notifNewApplication(String name) {
    return '$name applied to be a driver';
  }

  @override
  String get notifNewReport => 'There is a new report to review';

  @override
  String notifChatMessage(String name) {
    return '$name wrote in your ride\'s chat';
  }

  @override
  String notifReminder(String time) {
    return 'Your ride leaves at $time';
  }

  @override
  String get notifOther => 'You have a new notification on KAB';

  @override
  String get notifRideNotStarted =>
      'Your ride was cancelled because the driver didn\'t start it';

  @override
  String get notifMyRideNotStarted =>
      'Your ride was cancelled because it wasn\'t started. Your riders were told.';

  @override
  String get notifTripNotEnded =>
      'Is your trip over? Open it and tap End trip.';

  @override
  String get notifTripAutoEnded =>
      'KAB ended your trip because it was still open';

  @override
  String get notifRideCancelled => 'The driver cancelled this ride';

  @override
  String get notifNew => 'New';

  @override
  String get gender => 'Gender';

  @override
  String get genderNote =>
      'Only women can offer or join women-only rides. Other people don\'t see this.';

  @override
  String get genderFemale => 'Woman';

  @override
  String get genderMale => 'Man';

  @override
  String get genderNotSaid => 'Prefer not to say';

  @override
  String get genderSaved => 'Saved';

  @override
  String get womenOnlySwitch => 'Women only';

  @override
  String get womenOnlySwitchNote =>
      'Only women riders can see and join this ride.';

  @override
  String get notifTripStarted =>
      'Your trip has started. Show your PIN when you get in.';

  @override
  String notifTripEndedPay(String amount) {
    return 'You have arrived. Your travel cost is $amount.';
  }

  @override
  String get notifTripEndedFree =>
      'You have arrived. Nothing to pay during the beta.';

  @override
  String get tripOnBoard => 'You are on board';

  @override
  String tripStartedShowPin(String name) {
    return 'Your trip has started. Show $name your PIN.';
  }

  @override
  String get freeDuringBeta => 'Free during the beta: nothing to pay.';

  @override
  String get tripNoShow => 'You did not board. Nothing to pay.';

  @override
  String tripPaid(String amount, String method) {
    return 'Paid $amount · $method';
  }

  @override
  String tripPayNow(String name, String amount) {
    return 'Pay $name $amount directly.';
  }

  @override
  String get payMomo => 'MoMo';

  @override
  String get payCash => 'Cash';

  @override
  String get tripTitle => 'Your trip';

  @override
  String get startTrip => 'Start trip';

  @override
  String get openTrip => 'Open trip';

  @override
  String startFrom(String time) {
    return 'You can start the trip from $time.';
  }

  @override
  String get tripStageScheduled => 'Ready to go';

  @override
  String get tripStageInProgress => 'On the way';

  @override
  String get tripStageCompleted => 'Trip ended';

  @override
  String get boardRider => 'Board';

  @override
  String get onBoard => 'On board';

  @override
  String get pinLocked => 'PIN locked';

  @override
  String get notBoarded => 'Did not board';

  @override
  String boardTitle(String name) {
    return '$name\'s PIN';
  }

  @override
  String boardHint(String name) {
    return 'Ask $name for the 4-digit PIN in their Your trips.';
  }

  @override
  String get pinField => 'PIN';

  @override
  String wrongPin(String name) {
    return 'Wrong PIN. Check it with $name.';
  }

  @override
  String pinLockedNote(String name) {
    return 'Too many wrong PINs. $name cannot be boarded on this trip.';
  }

  @override
  String get endTrip => 'End trip';

  @override
  String get endTripQuestion => 'End the trip?';

  @override
  String get endTripBody => 'Riders not on board are no-shows and owe nothing.';

  @override
  String get keepDriving => 'Not yet';

  @override
  String get tripEndedNote =>
      'Riders on board pay you their share directly. Mark each payment when you receive it.';

  @override
  String paidBy(String method) {
    return 'Paid · $method';
  }

  @override
  String get markPaidMomo => 'Paid by MoMo';

  @override
  String get markPaidCash => 'Paid in cash';

  @override
  String get inProgressChip => 'In progress';

  @override
  String get endedChip => 'Ended';

  @override
  String get canStartChip => 'Ready to start';

  @override
  String get noRidersOnTrip => 'No riders on this trip.';

  @override
  String get ratingNew => 'New';

  @override
  String ratingAverage(String average, int count) {
    return '$average · $count';
  }

  @override
  String starsLabel(int count) {
    return '$count stars';
  }

  @override
  String ratePerson(String name) {
    return 'Rate $name';
  }

  @override
  String get rateIntro =>
      'How was the trip? People see only the average of all ratings, never who gave which stars.';

  @override
  String get rateComment => 'Comment (optional, read only by KAB)';

  @override
  String get sendRating => 'Send rating';

  @override
  String get ratingSent => 'Thank you. Your rating was saved.';

  @override
  String youRated(int count) {
    return 'You gave $count stars';
  }

  @override
  String get sos => 'SOS';

  @override
  String get sosSemantics => 'SOS: call 112 and alert KAB';

  @override
  String get sosTitle => 'Call 112 and alert KAB?';

  @override
  String get sosBody =>
      'KAB’s team gets your position and this trip at once. Then your phone opens the call to 112, Rwanda’s emergency number.';

  @override
  String get sosCall => 'Call 112';

  @override
  String get notNow => 'Not now';

  @override
  String get sosSent => 'KAB’s team has been alerted.';

  @override
  String get sosNotSent =>
      'KAB could not be alerted. Call 112 if you have not.';

  @override
  String get sosNote => 'SOS calls 112 and tells KAB’s team where you are.';

  @override
  String get followTitle => 'Your trip';

  @override
  String get followGone => 'This trip is no longer under way.';

  @override
  String followWaiting(String name) {
    return 'Waiting for $name’s phone to share the car’s position.';
  }

  @override
  String get followNotStarted =>
      'You will see the car here once the trip starts.';

  @override
  String followSeenAt(String time) {
    return 'Car seen at $time';
  }

  @override
  String get followCar => 'Follow the car';

  @override
  String get shareTrip => 'Share trip';

  @override
  String get shareTripNote =>
      'Family or friends can follow the car with the link until the trip ends.';

  @override
  String shareTripMessage(String link) {
    return 'I am on a KAB trip. Follow it here until I arrive: $link';
  }

  @override
  String get carSharingOn =>
      'Riders on this trip see the car’s position until you end the trip. Keep this screen open.';

  @override
  String get carSharingOff =>
      'Turn on location for KAB so riders can see the car.';

  @override
  String get sosAlertsTitle => 'SOS alerts';

  @override
  String sosWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count SOS alerts',
      one: '1 SOS alert',
    );
    return '$_temp0';
  }

  @override
  String sosFrom(String name, String time) {
    return 'SOS from $name · $time';
  }

  @override
  String get sosNoPosition => 'No position was available.';

  @override
  String get openMap => 'Open map';

  @override
  String get callBack => 'Call back';

  @override
  String notifSos(String name) {
    return '$name pressed SOS';
  }

  @override
  String get leaveApplicationQuestion => 'Leave without sending?';

  @override
  String get leaveApplicationBody =>
      'What you typed and the photos you added will be lost.';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get discardApplication => 'Leave';

  @override
  String get payoutTitle => 'How riders pay you';

  @override
  String get payoutIntro =>
      'Riders who travelled with you see these after the trip, to pay you directly. Nobody else sees them.';

  @override
  String get payoutNone =>
      'Add a MoMo number or a bank account, or accept cash, so riders know how to pay you.';

  @override
  String get payoutAcceptsCash => 'I accept cash';

  @override
  String get payoutAdd => 'Add MoMo or bank account';

  @override
  String get payBank => 'Bank';

  @override
  String get markPaidBank => 'Paid by bank';

  @override
  String get payoutMomoNumber => 'MoMo number';

  @override
  String get payoutBankName => 'Bank name';

  @override
  String get payoutAccountName => 'Name on the account';

  @override
  String get payoutAccountNumber => 'Account number';

  @override
  String get payoutMomoInvalid =>
      'Enter a Rwandan mobile number, like 078 123 4567.';

  @override
  String get payoutBankInvalid =>
      'Enter the account number: letters, digits and dashes only.';

  @override
  String get payoutNameInvalid => 'Enter the name on the account.';

  @override
  String get payoutBankNameInvalid => 'Enter the bank\'s name.';

  @override
  String get payoutRemove => 'Remove';

  @override
  String get payoutRemoveQuestion => 'Remove this account?';

  @override
  String get payoutLimit => 'You can add up to 5 accounts.';

  @override
  String get payoutDuplicate => 'This account is already on your list.';

  @override
  String tripPayWays(String name) {
    return 'Ways to pay $name';
  }

  @override
  String get copyNumber => 'Copy number';

  @override
  String get numberCopied => 'Number copied';

  @override
  String commissionOwed(String amount, String collectAt) {
    return 'You owe KAB $amount. KAB collects it when it reaches $collectAt.';
  }

  @override
  String commissionBlocked(String amount) {
    return 'You owe KAB $amount. Pay it to post new rides. Rides you already posted still go ahead.';
  }

  @override
  String commissionExplain(int pct) {
    return 'KAB earns $pct% of what each rider who boarded pays you.';
  }

  @override
  String notifCommissionDue(String amount) {
    return 'You owe KAB $amount. Pay it to keep posting rides.';
  }

  @override
  String get adminCommissionTitle => 'What drivers owe';

  @override
  String get adminCommissionNone => 'No driver owes KAB anything.';

  @override
  String adminCommissionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count drivers owe KAB',
      one: '1 driver owes KAB',
    );
    return '$_temp0';
  }

  @override
  String get adminBlocked => 'Can\'t post rides';

  @override
  String get adminRecordPayment => 'Record payment';

  @override
  String adminRecordPaymentFor(String name) {
    return 'Payment from $name';
  }

  @override
  String get adminAmount => 'Amount (RWF)';

  @override
  String adminAmountInvalid(String max) {
    return 'Enter an amount from 1 to $max.';
  }

  @override
  String get adminPaymentRecorded => 'Payment recorded';

  @override
  String get aboutTitle => 'About and help';

  @override
  String get aboutIntro =>
      'KAB is carpooling: drivers share the empty seats on trips they already make, and everyone in the car shares the cost of the trip.';

  @override
  String get faqTitle => 'Questions';

  @override
  String get faqCostQ => 'How is the travel cost worked out?';

  @override
  String get faqCostA =>
      'From the trip\'s distance, the car\'s fuel use and the pump price. Everyone in the car shares it, the driver too, and amounts are rounded down, so drivers never make a profit.';

  @override
  String get faqDropQ => 'Why did my travel cost drop?';

  @override
  String get faqDropA =>
      'When more riders join, everyone pays less. It never goes above what you were shown when you reserved your seat.';

  @override
  String get faqPayQ => 'How do I pay?';

  @override
  String get faqPayA =>
      'Pay the driver directly after the ride, by MoMo, bank or cash, using the ways the driver added. KAB never holds your money. During the free beta there is nothing to pay.';

  @override
  String get faqPinQ => 'What is the boarding PIN?';

  @override
  String get faqPinA =>
      'Tell it to the driver when you get in. If you don\'t board, you owe nothing.';

  @override
  String get faqEarnQ => 'How does KAB earn money?';

  @override
  String faqEarnA(int pct) {
    return 'Riders use KAB for free. Drivers owe KAB $pct% of what riders pay them.';
  }

  @override
  String get faqEarnAGeneric =>
      'Riders use KAB for free. Drivers owe KAB a small part of what riders pay them.';

  @override
  String get faqPrivacyQ => 'Who sees my phone number?';

  @override
  String get faqPrivacyA =>
      'The KAB team, to reach you about your trips or safety. Other riders and drivers never see it: they see your first name, photo and rating. A driver\'s payment accounts are shown only to riders of a trip they still have to pay.';

  @override
  String get helpTitle => 'Something went wrong?';

  @override
  String get helpBody =>
      'For a problem with a person or a trip, open the trip and use Report. In danger, use SOS: it calls 112 and alerts KAB.';

  @override
  String get licencesButton => 'Open-source licences';

  @override
  String get prefNoSmoking => 'No smoking';

  @override
  String get prefPetsOk => 'Pets OK';

  @override
  String get prefQuiet => 'Quiet ride';

  @override
  String get prefMusic => 'Music';

  @override
  String get prefChildrenOk => 'Children OK';

  @override
  String get prefLuggage => 'Room for luggage';

  @override
  String get ridePreferencesTitle => 'Ride preferences';

  @override
  String get ridePreferencesNote =>
      'Others see these on your profile and your rides.';

  @override
  String get preferencesSaved => 'Preferences saved';

  @override
  String get aboutYou => 'About you';

  @override
  String get aboutYouNote =>
      'A sentence or two others see on your profile. No phone numbers.';

  @override
  String get aboutSaved => 'Saved';

  @override
  String get aboutPerson => 'About';

  @override
  String memberSince(String date) {
    return 'On KAB since $date';
  }

  @override
  String personTrips(int driven, int ridden) {
    return '$driven trips driven · $ridden trips taken';
  }

  @override
  String get personNotFound => 'This profile is not available.';

  @override
  String get errorCouldNotLoad =>
      'Could not load. Check your connection and try again.';

  @override
  String get monthsLong =>
      'January,February,March,April,May,June,July,August,September,October,November,December';

  @override
  String get sortBestMatch => 'Best match';

  @override
  String get sortEarliest => 'Earliest';

  @override
  String get sortLowestCost => 'Lowest travel cost';

  @override
  String get sortBestRated => 'Best-rated driver';

  @override
  String get filters => 'Filters';

  @override
  String filtersOn(int count) {
    return 'Filters ($count)';
  }

  @override
  String get filterWomenOnly => 'Women-only rides';

  @override
  String get filterRating4 => 'Drivers rated 4 stars or more';

  @override
  String get noRidesMatchFilters => 'No rides match your filters.';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String get showRides => 'Show rides';

  @override
  String get editSeries => 'Edit';

  @override
  String get repeatOn => 'Repeat on';

  @override
  String get departureTimeLabel => 'Leaves at (Kigali time)';

  @override
  String get seriesEditNote =>
      'Upcoming rides nobody has joined move to the new days and time. Rides riders have joined keep their time.';

  @override
  String get seriesUpdated => 'Repeating ride saved';

  @override
  String seriesUpdatedKept(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Saved. $count rides riders joined keep their old time.',
      one: 'Saved. 1 ride riders joined keeps its old time.',
    );
    return '$_temp0';
  }

  @override
  String get seatsToReserve => 'Seats';

  @override
  String seatsEach(int seats, String amount) {
    return 'For $seats seats · $amount each';
  }

  @override
  String get joinNotEnoughSeats =>
      'Not that many seats are left. Choose fewer.';

  @override
  String riderWithSeats(String name, int seats) {
    return '$name · $seats seats';
  }

  @override
  String forSeats(int seats) {
    return 'For $seats seats';
  }

  @override
  String get approveRidersSwitch => 'I approve each rider';

  @override
  String get approveRidersNote =>
      'Riders send a request; you accept or decline it. Off: riders reserve at once.';

  @override
  String get requestSeat => 'Request seat';

  @override
  String requestSent(String name) {
    return 'Request sent. $name will accept or decline it.';
  }

  @override
  String approvesRidersNote(String name) {
    return '$name accepts each rider. Send a request; you get your PIN once $name accepts.';
  }

  @override
  String alreadyRequestedNote(String name) {
    return 'You asked to join. Waiting for $name.';
  }

  @override
  String get yourRequests => 'Requests';

  @override
  String requestWaiting(String name) {
    return 'Waiting for $name to accept';
  }

  @override
  String requestDeclinedNote(String name) {
    return '$name can\'t take you on this ride.';
  }

  @override
  String get requestClosedNote => 'This ride is no longer available.';

  @override
  String requestAtMost(String amount) {
    return 'Your travel cost: at most $amount';
  }

  @override
  String requestAtMostSeats(String amount, int seats) {
    return 'Your travel cost: at most $amount for $seats seats';
  }

  @override
  String get withdrawRequest => 'Withdraw request';

  @override
  String get requestWithdrawn => 'Request withdrawn';

  @override
  String requestsWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count requests',
      one: '1 request',
    );
    return '$_temp0';
  }

  @override
  String get askingToJoin => 'Asking to join';

  @override
  String get acceptRequest => 'Accept';

  @override
  String get declineRequest => 'Decline';

  @override
  String requestAcceptedNote(String name) {
    return '$name can join. They get their PIN in Your trips.';
  }

  @override
  String requestDeclinedDone(String name) {
    return '$name is told you can\'t take them.';
  }

  @override
  String get requestNoSeats => 'Not enough seats left for this request.';

  @override
  String notifRideRequested(String name) {
    return '$name asks to join your ride';
  }

  @override
  String get notifRequestAccepted =>
      'Your request was accepted. Your PIN is in Your trips.';

  @override
  String get notifRequestDeclined => 'The driver can\'t take you on this ride.';

  @override
  String get emailTitle => 'What\'s your email?';

  @override
  String get emailSubtitle =>
      'We\'ll email you a 6-digit code. No password needed.';

  @override
  String get useEmailInstead => 'Use email instead';

  @override
  String get usePhoneInstead => 'Use phone number instead';

  @override
  String get changeEmail => 'Change email';

  @override
  String get errorEmailInvalid => 'This email address doesn\'t look right.';

  @override
  String get errorContactTaken =>
      'This is already used by another KAB account.';

  @override
  String get contactAdded => 'Added. You can now sign in with it too.';

  @override
  String get signInMethods => 'Sign-in';

  @override
  String get signInMethodsNote =>
      'Either one opens this account. Other people never see them.';

  @override
  String get noPhoneYet => 'No phone number';

  @override
  String get noEmailYet => 'No email';

  @override
  String get addContact => 'Add';

  @override
  String get addPhoneTitle => 'Add a phone number';

  @override
  String get addEmailTitle => 'Add an email';

  @override
  String get driverNeedsPhone =>
      'Drivers need a phone number on their account: KAB uses it to reach you about your documents and payments. Other people never see it.';

  @override
  String get introShareTitle => 'Share the cost of the trip';

  @override
  String get introShareText =>
      'Drivers offer the empty seats in their car on trips they already make. Everyone in the car shares the travel cost, and the driver never makes a profit.';

  @override
  String get introPinTitle => 'Your boarding PIN';

  @override
  String get introPinText =>
      'When you reserve a seat you get a 4-digit PIN. Tell it to the driver when you get in, so only the right people board.';

  @override
  String get introPayTitle => 'Pay the driver directly';

  @override
  String get introPayText =>
      'After the ride, pay your share to the driver by MoMo, bank or cash. Riders use KAB for free.';

  @override
  String get introNext => 'Next';

  @override
  String get introStart => 'Get started';

  @override
  String get introSkip => 'Skip';

  @override
  String get walletTitle => 'Wallet';

  @override
  String get walletNote =>
      'KAB never holds your money: riders pay their driver directly. This is what your trips recorded.';

  @override
  String get walletOweNow => 'You owe now';

  @override
  String get walletPaidThisMonth => 'Paid this month';

  @override
  String get walletHowToPay => 'How to pay: open Your trips';

  @override
  String get walletPayments => 'Your payments';

  @override
  String get walletNoPayments =>
      'No travel costs yet. Trips during the free beta cost nothing.';

  @override
  String walletToPay(String name) {
    return 'To pay $name';
  }

  @override
  String get walletAsDriver => 'As a driver';

  @override
  String get walletReceivedThisMonth => 'Received from riders this month';

  @override
  String get walletStillDue => 'Riders still owe you';

  @override
  String get walletOweKab => 'You owe KAB';

  @override
  String get walletTrips => 'Your trips with riders';

  @override
  String get walletNoTrips => 'No finished trips with riders yet.';

  @override
  String walletTripLine(int seats, String received, String commission) {
    String _temp0 = intl.Intl.pluralLogic(
      seats,
      locale: localeName,
      other: '$seats riders',
      one: '1 rider',
    );
    return '$_temp0 · received $received · KAB $commission';
  }

  @override
  String get walletPaidToKab => 'Your payments to KAB';

  @override
  String get payWithMomo => 'Pay with MoMo';

  @override
  String momoCodeCopied(String code) {
    return 'MoMo code copied: $code. Open the Phone app, paste it and call.';
  }

  @override
  String get iPaid => 'I\'ve paid';

  @override
  String get iPaidChange => 'Change how I paid';

  @override
  String get iPaidHow => 'How did you pay?';

  @override
  String iPaidSent(String name) {
    return '$name was told. They confirm it when they see the money.';
  }

  @override
  String iPaidWaiting(String method, String name) {
    return 'You said you paid by $method. Waiting for $name to confirm.';
  }

  @override
  String riderSaysPaid(String name, String method) {
    return '$name says they paid by $method. Check, then confirm below.';
  }

  @override
  String notifRiderPaid(String name, String amount) {
    return '$name says they paid you $amount';
  }

  @override
  String get recentSearches => 'Recent';

  @override
  String get savePlaceTitle => 'Save this place';

  @override
  String get placeHome => 'Home';

  @override
  String get placeWork => 'Work';

  @override
  String get placeOther => 'Other';

  @override
  String placeSaved(String name) {
    return 'Saved as $name';
  }

  @override
  String get placesFull => 'You can save up to 10 places. Remove one first.';

  @override
  String get removePlace => 'Remove';

  @override
  String get findTripAgain => 'Find this trip again';

  @override
  String get alertNoneYet =>
      'No ride at that time yet. KAB can tell you when a driver posts one.';

  @override
  String get alertNoneSuit =>
      'None suit you? KAB can tell you when a driver posts another.';

  @override
  String get alertCreate => 'Tell me when a ride is posted';

  @override
  String get alertCreated =>
      'Done. You\'ll get a notification for the next 30 days.';

  @override
  String get alertsFull =>
      'You can have up to 5 ride alerts. Remove one on Where to? first.';

  @override
  String get alertsTitle => 'Ride alerts';

  @override
  String alertAround(String time) {
    return 'Around $time, any day';
  }

  @override
  String notifRideAlert(String name, String amount) {
    return '$name posted a ride on your route ($amount each)';
  }

  @override
  String get alertOn =>
      'KAB will tell you when a driver posts a ride on this route.';

  @override
  String get deleteAccountButton => 'Delete my account';

  @override
  String get deleteAccountTitle => 'Delete your account?';

  @override
  String get deleteAccountBody =>
      'This can\'t be undone.\n\nDeleted: your name, photo, About, ride preferences, phone number and email, payment accounts, driver documents, saved places, alerts, chat messages and rating comments. Your upcoming bookings and rides are cancelled.\n\nKept without your name, because others\' records need them: past trips and their amounts, what a driver owes KAB, star ratings, and safety reports.\n\nYou can sign up again later with the same phone or email, as a new account.';

  @override
  String get deleteAccountConfirm => 'Delete my account';

  @override
  String get accountDeleted => 'Your account was deleted.';

  @override
  String get deleteAccountDuringTrip =>
      'Finish your trip first, then delete your account.';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get termsOfUse => 'Terms of use';

  @override
  String get agreeToTerms =>
      'By continuing, you agree to KAB\'s terms of use and privacy policy.';

  @override
  String get legalEnglishOnly =>
      'This document is in English for now. A Kinyarwanda version is coming.';

  @override
  String get driverPhoneSection => 'Your phone number';

  @override
  String get driverPhoneLabel => 'Phone number';

  @override
  String get driverPhoneCallNote =>
      'KAB will call you on this number to check it before approving you. Riders never see it.';

  @override
  String get phoneMobileInvalid =>
      'Enter a Rwandan mobile number, for example 078 123 4567';

  @override
  String get adminPhoneToCall => 'Phone to check';

  @override
  String get adminCall => 'Call';

  @override
  String get adminPhoneCheckButton => 'I called and this number is correct';

  @override
  String get adminPhoneChecked => 'Phone checked by a call';

  @override
  String get adminPhoneBySms => 'Phone confirmed by SMS';

  @override
  String get adminCallFirst =>
      'Call the driver to check their phone number before approving.';

  @override
  String get welcomePhoneSubtitle =>
      'One more thing: KAB now needs a phone number for every account.';

  @override
  String get contactPhoneNote =>
      'Only the KAB team sees it, to reach you about your trips or safety. Other riders and drivers never do.';

  @override
  String get signInEmailNote =>
      'Your email opens this account. Other people never see it.';

  @override
  String callPerson(String name, String phone) {
    return 'Call $name: $phone';
  }

  @override
  String get change => 'Change';

  @override
  String get crashReportsTitle => 'Send crash reports';

  @override
  String get crashReportsNote =>
      'Tells the KAB team when the app fails, so they can fix it. Your name, phone number, email and location are never included.';

  @override
  String get adminSettingsTitle => 'Settings';

  @override
  String get adminSettingsNote => 'Fuel prices, commission, chat words';

  @override
  String get settingFuelPrices => 'Fuel prices';

  @override
  String get settingFuelNote =>
      'A new price counts for new rides. Rides already posted keep their cost.';

  @override
  String pricePerLitre(String price) {
    return '$price per litre';
  }

  @override
  String get settingCommission => 'Commission';

  @override
  String get settingCommissionNote =>
      'A new percentage counts for trips that end after the change.';

  @override
  String get settingCommissionPct => 'KAB\'s share of what riders pay';

  @override
  String get settingCollectAt => 'Drivers must pay when they owe';

  @override
  String get settingChat => 'Chat';

  @override
  String get wordsTitle => 'Words not allowed in chat';

  @override
  String get settingFixed => 'Not changed here';

  @override
  String get settingFixedNote => 'Paid rides need approval from RURA first.';

  @override
  String get settingPaidRides => 'Paid rides';

  @override
  String get settingPhoneCheck => 'Drivers\' phone check';

  @override
  String get settingOn => 'On';

  @override
  String get settingOff => 'Off (free beta)';

  @override
  String get settingBySms => 'By SMS code';

  @override
  String get settingByCall => 'An admin calls';

  @override
  String get settingHistory => 'Latest changes';

  @override
  String get settingHistoryNone => 'No changes yet.';

  @override
  String settingNow(String value) {
    return 'Now: $value';
  }

  @override
  String get settingNewValue => 'New value';

  @override
  String get settingTermsNote =>
      'The terms of use tell drivers about this. Update them and tell drivers before you change it.';

  @override
  String settingRange(String min, String max) {
    return 'Enter a value from $min to $max.';
  }

  @override
  String settingConfirm(String from, String to) {
    return 'Change from $from to $to?';
  }

  @override
  String get settingSaved => 'Saved';

  @override
  String get settingChangedMeanwhile =>
      'Someone changed this meanwhile. Look at the new value and try again.';

  @override
  String historyWordAdded(String word) {
    return 'Chat word added: $word';
  }

  @override
  String historyWordRemoved(String word) {
    return 'Chat word removed: $word';
  }

  @override
  String get historyOutsideApp => 'Outside the app';

  @override
  String get wordsNote =>
      'A message with one of these words is not sent. Only whole words count, one word at a time.';

  @override
  String get wordNew => 'New word';

  @override
  String get wordAdd => 'Add word';

  @override
  String get wordInvalid => 'Enter one word of 2 to 40 letters.';

  @override
  String wordAdded(String word) {
    return 'Added: $word';
  }

  @override
  String get wordAlready => 'This word is already in the list';

  @override
  String get wordRemove => 'Remove';

  @override
  String wordRemoved(String word) {
    return 'Removed: $word';
  }

  @override
  String wordRemoveAsk(String word) {
    return 'Remove \"$word\" from the list?';
  }
}
