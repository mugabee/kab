import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_rw.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('rw'),
  ];

  /// No description provided for @phoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your phone number'**
  String get phoneTitle;

  /// No description provided for @phoneSubtitle.
  ///
  /// In en, this message translates to:
  /// **'We will send you a 6-digit code by SMS.'**
  String get phoneSubtitle;

  /// No description provided for @phoneFormatError.
  ///
  /// In en, this message translates to:
  /// **'Enter a Rwandan mobile number, for example 078 123 4567'**
  String get phoneFormatError;

  /// No description provided for @sendCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get sendCode;

  /// No description provided for @codeTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the code'**
  String get codeTitle;

  /// No description provided for @codeSentTo.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit code to {phone}.'**
  String codeSentTo(String phone);

  /// No description provided for @continueButton.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueButton;

  /// No description provided for @resendIn.
  ///
  /// In en, this message translates to:
  /// **'Resend code in {seconds} s'**
  String resendIn(int seconds);

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get resendCode;

  /// No description provided for @newCodeSent.
  ///
  /// In en, this message translates to:
  /// **'A new code is on its way.'**
  String get newCodeSent;

  /// No description provided for @changePhone.
  ///
  /// In en, this message translates to:
  /// **'Change phone number'**
  String get changePhone;

  /// No description provided for @errorNoConnection.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the server. Check your internet connection and try again.'**
  String get errorNoConnection;

  /// No description provided for @errorWrongCode.
  ///
  /// In en, this message translates to:
  /// **'That code is wrong or has expired. Check it or ask for a new one.'**
  String get errorWrongCode;

  /// No description provided for @errorTooManyTries.
  ///
  /// In en, this message translates to:
  /// **'Too many tries. Please wait a few minutes and try again.'**
  String get errorTooManyTries;

  /// No description provided for @errorSmsFailed.
  ///
  /// In en, this message translates to:
  /// **'We could not send the SMS. Try again in a few minutes. You can also sign in by email.'**
  String get errorSmsFailed;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @errorCouldNotSave.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Check your connection and try again.'**
  String get errorCouldNotSave;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to KAB'**
  String get welcomeTitle;

  /// No description provided for @welcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Other riders and drivers will see your first name and photo.'**
  String get welcomeSubtitle;

  /// No description provided for @addPhotoOptional.
  ///
  /// In en, this message translates to:
  /// **'Add a photo (optional)'**
  String get addPhotoOptional;

  /// No description provided for @addPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get addPhoto;

  /// No description provided for @changePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get changePhoto;

  /// No description provided for @removePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removePhoto;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get takePhoto;

  /// No description provided for @chooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get chooseFromGallery;

  /// No description provided for @firstName.
  ///
  /// In en, this message translates to:
  /// **'First name'**
  String get firstName;

  /// No description provided for @nameEmpty.
  ///
  /// In en, this message translates to:
  /// **'Please enter your first name.'**
  String get nameEmpty;

  /// No description provided for @nameTooLong.
  ///
  /// In en, this message translates to:
  /// **'Please use 50 characters or fewer.'**
  String get nameTooLong;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @saveName.
  ///
  /// In en, this message translates to:
  /// **'Save name'**
  String get saveName;

  /// No description provided for @nameSaved.
  ///
  /// In en, this message translates to:
  /// **'Name saved'**
  String get nameSaved;

  /// No description provided for @photoSaved.
  ///
  /// In en, this message translates to:
  /// **'Photo saved'**
  String get photoSaved;

  /// No description provided for @photoRemoved.
  ///
  /// In en, this message translates to:
  /// **'Photo removed'**
  String get photoRemoved;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @helloName.
  ///
  /// In en, this message translates to:
  /// **'Hello, {name}'**
  String helloName(String name);

  /// No description provided for @profileLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load your profile. Check your connection.'**
  String get profileLoadError;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @driverCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Drive with KAB'**
  String get driverCardTitle;

  /// No description provided for @driverCardBody.
  ///
  /// In en, this message translates to:
  /// **'Share the empty seats in your car and split the cost of your trips.'**
  String get driverCardBody;

  /// No description provided for @becomeDriver.
  ///
  /// In en, this message translates to:
  /// **'Become a driver'**
  String get becomeDriver;

  /// No description provided for @driverPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Application sent'**
  String get driverPendingTitle;

  /// No description provided for @driverPendingBody.
  ///
  /// In en, this message translates to:
  /// **'We are checking your documents.'**
  String get driverPendingBody;

  /// No description provided for @editApplication.
  ///
  /// In en, this message translates to:
  /// **'Edit application'**
  String get editApplication;

  /// No description provided for @driverApprovedTitle.
  ///
  /// In en, this message translates to:
  /// **'You are a KAB driver'**
  String get driverApprovedTitle;

  /// No description provided for @driverApprovedBody.
  ///
  /// In en, this message translates to:
  /// **'You can now post rides and share your empty seats.'**
  String get driverApprovedBody;

  /// No description provided for @driverRejectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your application was not approved'**
  String get driverRejectedTitle;

  /// No description provided for @driverRejectedReason.
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String driverRejectedReason(String reason);

  /// No description provided for @fixAndResend.
  ///
  /// In en, this message translates to:
  /// **'Fix and send again'**
  String get fixAndResend;

  /// No description provided for @documentsSection.
  ///
  /// In en, this message translates to:
  /// **'1. Your documents'**
  String get documentsSection;

  /// No description provided for @documentsPrivate.
  ///
  /// In en, this message translates to:
  /// **'Only the KAB team can see these photos.'**
  String get documentsPrivate;

  /// No description provided for @licenceNumber.
  ///
  /// In en, this message translates to:
  /// **'Driving licence number'**
  String get licenceNumber;

  /// No description provided for @nationalIdPhoto.
  ///
  /// In en, this message translates to:
  /// **'National ID'**
  String get nationalIdPhoto;

  /// No description provided for @licencePhoto.
  ///
  /// In en, this message translates to:
  /// **'Driving licence'**
  String get licencePhoto;

  /// No description provided for @carSection.
  ///
  /// In en, this message translates to:
  /// **'2. Your car'**
  String get carSection;

  /// No description provided for @plate.
  ///
  /// In en, this message translates to:
  /// **'Plate number'**
  String get plate;

  /// No description provided for @makeModel.
  ///
  /// In en, this message translates to:
  /// **'Make and model'**
  String get makeModel;

  /// No description provided for @makeModelHint.
  ///
  /// In en, this message translates to:
  /// **'For example Toyota Corolla'**
  String get makeModelHint;

  /// No description provided for @colour.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get colour;

  /// No description provided for @passengerSeats.
  ///
  /// In en, this message translates to:
  /// **'Seats for passengers'**
  String get passengerSeats;

  /// No description provided for @registrationPhoto.
  ///
  /// In en, this message translates to:
  /// **'Registration card (carte jaune)'**
  String get registrationPhoto;

  /// No description provided for @sendApplication.
  ///
  /// In en, this message translates to:
  /// **'Send application'**
  String get sendApplication;

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'Please fill this in.'**
  String get fieldRequired;

  /// No description provided for @licenceInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the number exactly as it is written on your licence.'**
  String get licenceInvalid;

  /// No description provided for @plateInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid plate number, for example RAB 123 C.'**
  String get plateInvalid;

  /// No description provided for @plateTaken.
  ///
  /// In en, this message translates to:
  /// **'This plate is already registered with KAB.'**
  String get plateTaken;

  /// No description provided for @photoRequired.
  ///
  /// In en, this message translates to:
  /// **'Please add this photo.'**
  String get photoRequired;

  /// No description provided for @adminCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Driver applications'**
  String get adminCardTitle;

  /// No description provided for @adminWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No applications waiting} =1{1 application waiting} other{{count} applications waiting}}'**
  String adminWaiting(int count);

  /// No description provided for @adminReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get adminReview;

  /// No description provided for @adminNoPending.
  ///
  /// In en, this message translates to:
  /// **'No applications are waiting.'**
  String get adminNoPending;

  /// No description provided for @adminSentAt.
  ///
  /// In en, this message translates to:
  /// **'Sent {time}'**
  String adminSentAt(String time);

  /// No description provided for @adminNoCar.
  ///
  /// In en, this message translates to:
  /// **'No car added'**
  String get adminNoCar;

  /// No description provided for @adminApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get adminApprove;

  /// No description provided for @adminReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get adminReject;

  /// No description provided for @adminApproveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Approve {name} as a driver?'**
  String adminApproveConfirm(String name);

  /// No description provided for @adminRejectTitle.
  ///
  /// In en, this message translates to:
  /// **'Why are you rejecting this application?'**
  String get adminRejectTitle;

  /// No description provided for @adminRejectHint.
  ///
  /// In en, this message translates to:
  /// **'The driver will see this reason.'**
  String get adminRejectHint;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @adminApproved.
  ///
  /// In en, this message translates to:
  /// **'{name} is now a driver.'**
  String adminApproved(String name);

  /// No description provided for @adminRejected.
  ///
  /// In en, this message translates to:
  /// **'Application rejected.'**
  String get adminRejected;

  /// No description provided for @adminDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get adminDocuments;

  /// No description provided for @adminCar.
  ///
  /// In en, this message translates to:
  /// **'Car'**
  String get adminCar;

  /// No description provided for @adminOwnApplication.
  ///
  /// In en, this message translates to:
  /// **'This is your own application. Another admin must review it.'**
  String get adminOwnApplication;

  /// No description provided for @postRide.
  ///
  /// In en, this message translates to:
  /// **'Post a ride'**
  String get postRide;

  /// No description provided for @whereSection.
  ///
  /// In en, this message translates to:
  /// **'Where'**
  String get whereSection;

  /// No description provided for @pickupPlace.
  ///
  /// In en, this message translates to:
  /// **'Pickup'**
  String get pickupPlace;

  /// No description provided for @destinationPlace.
  ///
  /// In en, this message translates to:
  /// **'Destination'**
  String get destinationPlace;

  /// No description provided for @chooseOnMap.
  ///
  /// In en, this message translates to:
  /// **'Choose on map'**
  String get chooseOnMap;

  /// No description provided for @changePlace.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changePlace;

  /// No description provided for @placeChosen.
  ///
  /// In en, this message translates to:
  /// **'Chosen on the map'**
  String get placeChosen;

  /// No description provided for @placeNotChosen.
  ///
  /// In en, this message translates to:
  /// **'Not chosen yet'**
  String get placeNotChosen;

  /// No description provided for @placeName.
  ///
  /// In en, this message translates to:
  /// **'Name of the place'**
  String get placeName;

  /// No description provided for @placeNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Kimironko market'**
  String get placeNameHint;

  /// No description provided for @placeRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose this place on the map.'**
  String get placeRequired;

  /// No description provided for @placeNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Write a name riders will recognise.'**
  String get placeNameRequired;

  /// No description provided for @placesTooClose.
  ///
  /// In en, this message translates to:
  /// **'Pickup and destination are too close together.'**
  String get placesTooClose;

  /// No description provided for @useThisPlace.
  ///
  /// In en, this message translates to:
  /// **'Use this place'**
  String get useThisPlace;

  /// No description provided for @whenSection.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get whenSection;

  /// No description provided for @chooseDate.
  ///
  /// In en, this message translates to:
  /// **'Choose a date'**
  String get chooseDate;

  /// No description provided for @chooseTime.
  ///
  /// In en, this message translates to:
  /// **'Choose a time'**
  String get chooseTime;

  /// No description provided for @whenRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose the date and time of departure.'**
  String get whenRequired;

  /// No description provided for @kigaliTimeNote.
  ///
  /// In en, this message translates to:
  /// **'Kigali time. At least {minutes} minutes from now.'**
  String kigaliTimeNote(int minutes);

  /// No description provided for @departureTooSoon.
  ///
  /// In en, this message translates to:
  /// **'Choose a time at least {minutes} minutes from now.'**
  String departureTooSoon(int minutes);

  /// No description provided for @carAndSeats.
  ///
  /// In en, this message translates to:
  /// **'Car and seats'**
  String get carAndSeats;

  /// No description provided for @seatsOffered.
  ///
  /// In en, this message translates to:
  /// **'Seats for riders'**
  String get seatsOffered;

  /// No description provided for @noCar.
  ///
  /// In en, this message translates to:
  /// **'Add your car in your driver application first.'**
  String get noCar;

  /// No description provided for @ridersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{With 1 rider} other{With {count} riders}}'**
  String ridersCount(int count);

  /// No description provided for @tooManySeats.
  ///
  /// In en, this message translates to:
  /// **'Your car has only {seats} seats for passengers.'**
  String tooManySeats(int seats);

  /// No description provided for @notApprovedDriver.
  ///
  /// In en, this message translates to:
  /// **'Only approved drivers can post rides.'**
  String get notApprovedDriver;

  /// No description provided for @postRideButton.
  ///
  /// In en, this message translates to:
  /// **'Post ride'**
  String get postRideButton;

  /// No description provided for @ridePosted.
  ///
  /// In en, this message translates to:
  /// **'Ride posted'**
  String get ridePosted;

  /// No description provided for @checkMarkedItems.
  ///
  /// In en, this message translates to:
  /// **'Check the items marked in red above.'**
  String get checkMarkedItems;

  /// No description provided for @repeatOnce.
  ///
  /// In en, this message translates to:
  /// **'Once'**
  String get repeatOnce;

  /// No description provided for @repeatWeekly.
  ///
  /// In en, this message translates to:
  /// **'Every week'**
  String get repeatWeekly;

  /// Short day names, Monday first, separated by commas
  ///
  /// In en, this message translates to:
  /// **'Mon,Tue,Wed,Thu,Fri,Sat,Sun'**
  String get weekdaysShort;

  /// No description provided for @daysRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one day.'**
  String get daysRequired;

  /// No description provided for @timeRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose the time of departure.'**
  String get timeRequired;

  /// No description provided for @repeatNote.
  ///
  /// In en, this message translates to:
  /// **'Kigali time. Rides are added for the next 7 days, then every night.'**
  String get repeatNote;

  /// No description provided for @seriesSaved.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Repeating ride saved. 1 ride added for the next 7 days.} other{Repeating ride saved. {count} rides added for the next 7 days.}}'**
  String seriesSaved(int count);

  /// No description provided for @myRides.
  ///
  /// In en, this message translates to:
  /// **'Your rides'**
  String get myRides;

  /// No description provided for @noRidesYet.
  ///
  /// In en, this message translates to:
  /// **'No upcoming rides. Rides you post appear here.'**
  String get noRidesYet;

  /// No description provided for @repeatingRides.
  ///
  /// In en, this message translates to:
  /// **'Repeating rides'**
  String get repeatingRides;

  /// No description provided for @everyDay.
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get everyDay;

  /// No description provided for @everyDays.
  ///
  /// In en, this message translates to:
  /// **'Every {days}'**
  String everyDays(String days);

  /// No description provided for @seatsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 seat} other{{count} seats}}'**
  String seatsCount(int count);

  /// No description provided for @seriesTimeNote.
  ///
  /// In en, this message translates to:
  /// **'This ride repeats every week. To change its time or days, use Edit under Repeating rides.'**
  String get seriesTimeNote;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges;

  /// No description provided for @rideSaved.
  ///
  /// In en, this message translates to:
  /// **'Changes saved'**
  String get rideSaved;

  /// No description provided for @cancelRide.
  ///
  /// In en, this message translates to:
  /// **'Cancel ride'**
  String get cancelRide;

  /// No description provided for @cancelRideQuestion.
  ///
  /// In en, this message translates to:
  /// **'Cancel this ride?'**
  String get cancelRideQuestion;

  /// No description provided for @cancelRideBody.
  ///
  /// In en, this message translates to:
  /// **'Riders will no longer see it. A cancelled ride can\'t be reopened.'**
  String get cancelRideBody;

  /// No description provided for @keepRide.
  ///
  /// In en, this message translates to:
  /// **'Keep ride'**
  String get keepRide;

  /// No description provided for @rideCancelled.
  ///
  /// In en, this message translates to:
  /// **'Ride cancelled'**
  String get rideCancelled;

  /// No description provided for @stopSeries.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stopSeries;

  /// No description provided for @stopSeriesQuestion.
  ///
  /// In en, this message translates to:
  /// **'Stop this repeating ride?'**
  String get stopSeriesQuestion;

  /// No description provided for @stopSeriesBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No new rides will be added.} =1{No new rides will be added, and its upcoming ride will be cancelled.} other{No new rides will be added, and its {count} upcoming rides will be cancelled.}}'**
  String stopSeriesBody(int count);

  /// No description provided for @keepSeries.
  ///
  /// In en, this message translates to:
  /// **'Keep it'**
  String get keepSeries;

  /// No description provided for @seriesStopped.
  ///
  /// In en, this message translates to:
  /// **'Repeating ride stopped'**
  String get seriesStopped;

  /// No description provided for @searchPlaceHint.
  ///
  /// In en, this message translates to:
  /// **'Search a place'**
  String get searchPlaceHint;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearSearch;

  /// No description provided for @noPlacesFound.
  ///
  /// In en, this message translates to:
  /// **'No places found. Try another name, or move the map.'**
  String get noPlacesFound;

  /// No description provided for @placeSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Search isn\'t working right now. Move the map to the place instead.'**
  String get placeSearchFailed;

  /// No description provided for @useMyLocation.
  ///
  /// In en, this message translates to:
  /// **'Use my location'**
  String get useMyLocation;

  /// No description provided for @locationOff.
  ///
  /// In en, this message translates to:
  /// **'Location is off. Turn it on in your phone\'s settings.'**
  String get locationOff;

  /// No description provided for @locationDenied.
  ///
  /// In en, this message translates to:
  /// **'KAB needs your permission to find your location.'**
  String get locationDenied;

  /// No description provided for @locationDeniedForever.
  ///
  /// In en, this message translates to:
  /// **'Location is blocked for KAB. Allow it in Settings.'**
  String get locationDeniedForever;

  /// No description provided for @locationFailed.
  ///
  /// In en, this message translates to:
  /// **'Your location couldn\'t be found. Move the map instead.'**
  String get locationFailed;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get openSettings;

  /// No description provided for @fuelSection.
  ///
  /// In en, this message translates to:
  /// **'Sharing the cost'**
  String get fuelSection;

  /// No description provided for @fuelAfterPlaces.
  ///
  /// In en, this message translates to:
  /// **'Choose the pickup and destination to see the trip cost.'**
  String get fuelAfterPlaces;

  /// No description provided for @fuelTripLine.
  ///
  /// In en, this message translates to:
  /// **'Trip cost {cost} · {km} km'**
  String fuelTripLine(String cost, String km);

  /// No description provided for @fuelCarLine.
  ///
  /// In en, this message translates to:
  /// **'{fuel}, {litres} L per 100 km'**
  String fuelCarLine(String fuel, String litres);

  /// No description provided for @changeFuel.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changeFuel;

  /// No description provided for @fuelShareFull.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Each person\'s share with 1 rider} other{Each person\'s share with {count} riders}}'**
  String fuelShareFull(int count);

  /// No description provided for @perSeatTitle.
  ///
  /// In en, this message translates to:
  /// **'Each person pays'**
  String get perSeatTitle;

  /// No description provided for @fuelExplainShared.
  ///
  /// In en, this message translates to:
  /// **'You and your riders share the cost of the trip. Riders pay you their part directly after the ride. Amounts are rounded down, so you never make a profit.'**
  String get fuelExplainShared;

  /// No description provided for @fuelExplainRiders.
  ///
  /// In en, this message translates to:
  /// **'Your riders share the cost of the trip. They pay you their part directly after the ride. Amounts are rounded down, so you never make a profit.'**
  String get fuelExplainRiders;

  /// No description provided for @fuelType.
  ///
  /// In en, this message translates to:
  /// **'Fuel'**
  String get fuelType;

  /// No description provided for @petrol.
  ///
  /// In en, this message translates to:
  /// **'Petrol'**
  String get petrol;

  /// No description provided for @diesel.
  ///
  /// In en, this message translates to:
  /// **'Diesel'**
  String get diesel;

  /// No description provided for @litresPer100km.
  ///
  /// In en, this message translates to:
  /// **'Fuel use (litres per 100 km)'**
  String get litresPer100km;

  /// No description provided for @litresHint.
  ///
  /// In en, this message translates to:
  /// **'Most small cars use 6 to 9 litres.'**
  String get litresHint;

  /// No description provided for @litresInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a number between 3 and 30.'**
  String get litresInvalid;

  /// No description provided for @carFuelTitle.
  ///
  /// In en, this message translates to:
  /// **'Your car\'s fuel'**
  String get carFuelTitle;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @myRideFuel.
  ///
  /// In en, this message translates to:
  /// **'Trip cost {amount}'**
  String myRideFuel(String amount);

  /// No description provided for @seatsTaken.
  ///
  /// In en, this message translates to:
  /// **'{taken} of {total} seats taken'**
  String seatsTaken(int taken, int total);

  /// No description provided for @ridersJoined.
  ///
  /// In en, this message translates to:
  /// **'Riders who joined'**
  String get ridersJoined;

  /// No description provided for @noRidersYet.
  ///
  /// In en, this message translates to:
  /// **'No riders yet.'**
  String get noRidersYet;

  /// No description provided for @riderShare.
  ///
  /// In en, this message translates to:
  /// **'Travel cost {amount}'**
  String riderShare(String amount);

  /// No description provided for @fewerSeatsThanRiders.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 rider has joined. You can\'t offer fewer seats.} other{{count} riders have joined. You can\'t offer fewer seats.}}'**
  String fewerSeatsThanRiders(int count);

  /// No description provided for @cancelRideRidersNote.
  ///
  /// In en, this message translates to:
  /// **'The riders who joined will see that the ride is cancelled.'**
  String get cancelRideRidersNote;

  /// No description provided for @findRideTitle.
  ///
  /// In en, this message translates to:
  /// **'Need a ride?'**
  String get findRideTitle;

  /// No description provided for @findRideBody.
  ///
  /// In en, this message translates to:
  /// **'Find a driver going your way and share the cost.'**
  String get findRideBody;

  /// No description provided for @whereTo.
  ///
  /// In en, this message translates to:
  /// **'Where to?'**
  String get whereTo;

  /// No description provided for @yourTrips.
  ///
  /// In en, this message translates to:
  /// **'Your trips'**
  String get yourTrips;

  /// No description provided for @leaveAround.
  ///
  /// In en, this message translates to:
  /// **'Leave around'**
  String get leaveAround;

  /// No description provided for @findRides.
  ///
  /// In en, this message translates to:
  /// **'Find rides'**
  String get findRides;

  /// No description provided for @searchNeedsPlaces.
  ///
  /// In en, this message translates to:
  /// **'Choose where you start and where you are going.'**
  String get searchNeedsPlaces;

  /// No description provided for @ridesFound.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No rides found} =1{1 ride along your way} other{{count} rides along your way}}'**
  String ridesFound(int count);

  /// No description provided for @noRidesFound.
  ///
  /// In en, this message translates to:
  /// **'No rides along your way at that time. Try another time, or check again later.'**
  String get noRidesFound;

  /// No description provided for @listView.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get listView;

  /// No description provided for @mapView.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get mapView;

  /// No description provided for @leavesAt.
  ///
  /// In en, this message translates to:
  /// **'Leaves {time}'**
  String leavesAt(String time);

  /// No description provided for @seatsLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 seat left} other{{count} seats left}}'**
  String seatsLeft(int count);

  /// No description provided for @walkToRoute.
  ///
  /// In en, this message translates to:
  /// **'{metres} m from your pickup'**
  String walkToRoute(int metres);

  /// No description provided for @womenOnly.
  ///
  /// In en, this message translates to:
  /// **'Women only'**
  String get womenOnly;

  /// No description provided for @joinedLabel.
  ///
  /// In en, this message translates to:
  /// **'Joined'**
  String get joinedLabel;

  /// No description provided for @carLine.
  ///
  /// In en, this message translates to:
  /// **'{model} · {colour}'**
  String carLine(String model, String colour);

  /// No description provided for @yourFuelShare.
  ///
  /// In en, this message translates to:
  /// **'Your travel cost'**
  String get yourFuelShare;

  /// No description provided for @shareNote.
  ///
  /// In en, this message translates to:
  /// **'It goes down if more riders join. You never pay more than this.'**
  String get shareNote;

  /// No description provided for @payDriverDirectly.
  ///
  /// In en, this message translates to:
  /// **'Pay {name} directly after the ride.'**
  String payDriverDirectly(String name);

  /// No description provided for @tripFuelTotal.
  ///
  /// In en, this message translates to:
  /// **'Cost of the whole trip: {amount}'**
  String tripFuelTotal(String amount);

  /// No description provided for @reserveSeat.
  ///
  /// In en, this message translates to:
  /// **'Reserve seat'**
  String get reserveSeat;

  /// No description provided for @seatReserved.
  ///
  /// In en, this message translates to:
  /// **'Seat reserved. Your boarding PIN is {pin}.'**
  String seatReserved(String pin);

  /// No description provided for @alreadyJoinedNote.
  ///
  /// In en, this message translates to:
  /// **'You have joined this ride. See it in Your trips.'**
  String get alreadyJoinedNote;

  /// No description provided for @openYourTrips.
  ///
  /// In en, this message translates to:
  /// **'Open your trips'**
  String get openYourTrips;

  /// No description provided for @joinFull.
  ///
  /// In en, this message translates to:
  /// **'This ride is full.'**
  String get joinFull;

  /// No description provided for @joinGone.
  ///
  /// In en, this message translates to:
  /// **'This ride is no longer available.'**
  String get joinGone;

  /// No description provided for @joinWomenOnly.
  ///
  /// In en, this message translates to:
  /// **'This ride is for women only.'**
  String get joinWomenOnly;

  /// No description provided for @noTripsYet.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t joined a ride yet.'**
  String get noTripsYet;

  /// No description provided for @upcomingTrips.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get upcomingTrips;

  /// No description provided for @pastTrips.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get pastTrips;

  /// No description provided for @boardingPin.
  ///
  /// In en, this message translates to:
  /// **'Boarding PIN'**
  String get boardingPin;

  /// No description provided for @pinNote.
  ///
  /// In en, this message translates to:
  /// **'Tell the driver this PIN when you get in.'**
  String get pinNote;

  /// No description provided for @plateLine.
  ///
  /// In en, this message translates to:
  /// **'Plate {plate}'**
  String plateLine(String plate);

  /// No description provided for @leaveRide.
  ///
  /// In en, this message translates to:
  /// **'Leave this ride'**
  String get leaveRide;

  /// No description provided for @leaveRideQuestion.
  ///
  /// In en, this message translates to:
  /// **'Leave this ride?'**
  String get leaveRideQuestion;

  /// No description provided for @leaveRideBody.
  ///
  /// In en, this message translates to:
  /// **'Your seat goes back to other riders.'**
  String get leaveRideBody;

  /// No description provided for @keepSeat.
  ///
  /// In en, this message translates to:
  /// **'Keep my seat'**
  String get keepSeat;

  /// No description provided for @rideLeft.
  ///
  /// In en, this message translates to:
  /// **'You left the ride'**
  String get rideLeft;

  /// No description provided for @tripWaitingForDriver.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {name} to start the trip'**
  String tripWaitingForDriver(String name);

  /// No description provided for @tripCancelledByDriver.
  ///
  /// In en, this message translates to:
  /// **'This ride was cancelled.'**
  String get tripCancelledByDriver;

  /// No description provided for @tripYouLeft.
  ///
  /// In en, this message translates to:
  /// **'You left this ride.'**
  String get tripYouLeft;

  /// No description provided for @changeSearch.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changeSearch;

  /// No description provided for @groupChat.
  ///
  /// In en, this message translates to:
  /// **'Group chat'**
  String get groupChat;

  /// No description provided for @chatEmpty.
  ///
  /// In en, this message translates to:
  /// **'No messages yet. Say where you will wait, or ask a question.'**
  String get chatEmpty;

  /// No description provided for @chatHint.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get chatHint;

  /// No description provided for @chatSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get chatSend;

  /// No description provided for @chatDriverTag.
  ///
  /// In en, this message translates to:
  /// **'Driver'**
  String get chatDriverTag;

  /// No description provided for @block.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get block;

  /// No description provided for @unblock.
  ///
  /// In en, this message translates to:
  /// **'Unblock'**
  String get unblock;

  /// No description provided for @blockPerson.
  ///
  /// In en, this message translates to:
  /// **'Block {name}'**
  String blockPerson(String name);

  /// No description provided for @reportOrBlock.
  ///
  /// In en, this message translates to:
  /// **'Report or block {name}'**
  String reportOrBlock(String name);

  /// No description provided for @blockQuestion.
  ///
  /// In en, this message translates to:
  /// **'Block {name}?'**
  String blockQuestion(String name);

  /// No description provided for @blockBody.
  ///
  /// In en, this message translates to:
  /// **'You won\'t see each other\'s rides or join the same ones, and you won\'t see {name}\'s chat messages. {name} is not told. You can unblock in Profile.'**
  String blockBody(String name);

  /// No description provided for @personBlocked.
  ///
  /// In en, this message translates to:
  /// **'{name} is blocked'**
  String personBlocked(String name);

  /// No description provided for @blockSharedTitle.
  ///
  /// In en, this message translates to:
  /// **'You share a ride with {name}'**
  String blockSharedTitle(String name);

  /// No description provided for @blockSharedRider.
  ///
  /// In en, this message translates to:
  /// **'This ride still goes ahead. Do you want to leave it?'**
  String get blockSharedRider;

  /// No description provided for @blockSharedDriver.
  ///
  /// In en, this message translates to:
  /// **'This ride still goes ahead. You can cancel it in Your rides.'**
  String get blockSharedDriver;

  /// No description provided for @blockedPeople.
  ///
  /// In en, this message translates to:
  /// **'People you blocked'**
  String get blockedPeople;

  /// No description provided for @chatBadWord.
  ///
  /// In en, this message translates to:
  /// **'Message not sent: it has a word that isn\'t allowed. Please change it.'**
  String get chatBadWord;

  /// No description provided for @chatNotSent.
  ///
  /// In en, this message translates to:
  /// **'Message not sent. Check your connection and try again.'**
  String get chatNotSent;

  /// No description provided for @chatNotMember.
  ///
  /// In en, this message translates to:
  /// **'Only people in this ride can read its chat.'**
  String get chatNotMember;

  /// No description provided for @peopleInRide.
  ///
  /// In en, this message translates to:
  /// **'People in this ride'**
  String get peopleInRide;

  /// No description provided for @reportPerson.
  ///
  /// In en, this message translates to:
  /// **'Report {name}'**
  String reportPerson(String name);

  /// No description provided for @reportIntro.
  ///
  /// In en, this message translates to:
  /// **'Tell us what happened. {name} will not see who reported them.'**
  String reportIntro(String name);

  /// No description provided for @reasonUnsafeDriving.
  ///
  /// In en, this message translates to:
  /// **'Unsafe driving'**
  String get reasonUnsafeDriving;

  /// No description provided for @reasonHarassment.
  ///
  /// In en, this message translates to:
  /// **'Harassment or threats'**
  String get reasonHarassment;

  /// No description provided for @reasonInappropriateMessages.
  ///
  /// In en, this message translates to:
  /// **'Inappropriate messages'**
  String get reasonInappropriateMessages;

  /// No description provided for @reasonNoShow.
  ///
  /// In en, this message translates to:
  /// **'Did not show up'**
  String get reasonNoShow;

  /// No description provided for @reasonOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get reasonOther;

  /// No description provided for @reportDetails.
  ///
  /// In en, this message translates to:
  /// **'What happened (optional)'**
  String get reportDetails;

  /// No description provided for @sendReport.
  ///
  /// In en, this message translates to:
  /// **'Send report'**
  String get sendReport;

  /// No description provided for @reportSent.
  ///
  /// In en, this message translates to:
  /// **'Report sent. Thank you, the KAB team will look at it.'**
  String get reportSent;

  /// No description provided for @reportsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get reportsTitle;

  /// No description provided for @reportsWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No open reports} =1{1 open report} other{{count} open reports}}'**
  String reportsWaiting(int count);

  /// No description provided for @noOpenReports.
  ///
  /// In en, this message translates to:
  /// **'No open reports.'**
  String get noOpenReports;

  /// No description provided for @reportLine.
  ///
  /// In en, this message translates to:
  /// **'{reporter} reported {reported}'**
  String reportLine(String reporter, String reported);

  /// No description provided for @markResolved.
  ///
  /// In en, this message translates to:
  /// **'Mark as resolved'**
  String get markResolved;

  /// No description provided for @suspendUser.
  ///
  /// In en, this message translates to:
  /// **'Suspend {name}'**
  String suspendUser(String name);

  /// No description provided for @suspendedPeople.
  ///
  /// In en, this message translates to:
  /// **'Suspended people'**
  String get suspendedPeople;

  /// No description provided for @liftSuspension.
  ///
  /// In en, this message translates to:
  /// **'Lift suspension'**
  String get liftSuspension;

  /// No description provided for @liftSuspensionQuestion.
  ///
  /// In en, this message translates to:
  /// **'Lift {name}\'s suspension?'**
  String liftSuspensionQuestion(String name);

  /// No description provided for @liftSuspensionBody.
  ///
  /// In en, this message translates to:
  /// **'{name} will be able to use KAB again. Rides that were cancelled stay cancelled.'**
  String liftSuspensionBody(String name);

  /// No description provided for @userSuspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get userSuspended;

  /// No description provided for @suspendQuestion.
  ///
  /// In en, this message translates to:
  /// **'Suspend {name}?'**
  String suspendQuestion(String name);

  /// No description provided for @suspendBody.
  ///
  /// In en, this message translates to:
  /// **'{name} will not be able to post, join or write in chats until an admin lifts the suspension. If {name} drives, their coming rides are cancelled and the riders are told.'**
  String suspendBody(String name);

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @noNotifications.
  ///
  /// In en, this message translates to:
  /// **'Nothing new. You will see here when someone joins or leaves your ride, when your travel cost drops, or when a ride is cancelled.'**
  String get noNotifications;

  /// No description provided for @notifRiderJoined.
  ///
  /// In en, this message translates to:
  /// **'{name} joined your ride'**
  String notifRiderJoined(String name);

  /// No description provided for @notifRiderLeft.
  ///
  /// In en, this message translates to:
  /// **'{name} left your ride'**
  String notifRiderLeft(String name);

  /// No description provided for @notifShareDropped.
  ///
  /// In en, this message translates to:
  /// **'Your travel cost dropped to {amount}'**
  String notifShareDropped(String amount);

  /// No description provided for @notifDriverApproved.
  ///
  /// In en, this message translates to:
  /// **'You are approved as a driver. You can now post rides.'**
  String get notifDriverApproved;

  /// No description provided for @notifDriverRejected.
  ///
  /// In en, this message translates to:
  /// **'Your driver application needs changes. See the reason in KAB.'**
  String get notifDriverRejected;

  /// No description provided for @notifNewApplication.
  ///
  /// In en, this message translates to:
  /// **'{name} applied to be a driver'**
  String notifNewApplication(String name);

  /// No description provided for @notifNewReport.
  ///
  /// In en, this message translates to:
  /// **'There is a new report to review'**
  String get notifNewReport;

  /// No description provided for @notifChatMessage.
  ///
  /// In en, this message translates to:
  /// **'{name} wrote in your ride\'s chat'**
  String notifChatMessage(String name);

  /// No description provided for @notifReminder.
  ///
  /// In en, this message translates to:
  /// **'Your ride leaves at {time}'**
  String notifReminder(String time);

  /// No description provided for @notifOther.
  ///
  /// In en, this message translates to:
  /// **'You have a new notification on KAB'**
  String get notifOther;

  /// No description provided for @notifRideNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Your ride was cancelled because the driver didn\'t start it'**
  String get notifRideNotStarted;

  /// No description provided for @notifMyRideNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Your ride was cancelled because it wasn\'t started. Your riders were told.'**
  String get notifMyRideNotStarted;

  /// No description provided for @notifTripNotEnded.
  ///
  /// In en, this message translates to:
  /// **'Is your trip over? Open it and tap End trip.'**
  String get notifTripNotEnded;

  /// No description provided for @notifTripAutoEnded.
  ///
  /// In en, this message translates to:
  /// **'KAB ended your trip because it was still open'**
  String get notifTripAutoEnded;

  /// No description provided for @notifRideCancelled.
  ///
  /// In en, this message translates to:
  /// **'The driver cancelled this ride'**
  String get notifRideCancelled;

  /// No description provided for @notifNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get notifNew;

  /// No description provided for @gender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get gender;

  /// No description provided for @genderNote.
  ///
  /// In en, this message translates to:
  /// **'Only women can offer or join women-only rides. Other people don\'t see this.'**
  String get genderNote;

  /// No description provided for @genderFemale.
  ///
  /// In en, this message translates to:
  /// **'Woman'**
  String get genderFemale;

  /// No description provided for @genderMale.
  ///
  /// In en, this message translates to:
  /// **'Man'**
  String get genderMale;

  /// No description provided for @genderNotSaid.
  ///
  /// In en, this message translates to:
  /// **'Prefer not to say'**
  String get genderNotSaid;

  /// No description provided for @genderSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get genderSaved;

  /// No description provided for @womenOnlySwitch.
  ///
  /// In en, this message translates to:
  /// **'Women only'**
  String get womenOnlySwitch;

  /// No description provided for @womenOnlySwitchNote.
  ///
  /// In en, this message translates to:
  /// **'Only women riders can see and join this ride.'**
  String get womenOnlySwitchNote;

  /// No description provided for @notifTripStarted.
  ///
  /// In en, this message translates to:
  /// **'Your trip has started. Show your PIN when you get in.'**
  String get notifTripStarted;

  /// No description provided for @notifTripEndedPay.
  ///
  /// In en, this message translates to:
  /// **'You have arrived. Your travel cost is {amount}.'**
  String notifTripEndedPay(String amount);

  /// No description provided for @notifTripEndedFree.
  ///
  /// In en, this message translates to:
  /// **'You have arrived. Nothing to pay during the beta.'**
  String get notifTripEndedFree;

  /// No description provided for @tripOnBoard.
  ///
  /// In en, this message translates to:
  /// **'You are on board'**
  String get tripOnBoard;

  /// No description provided for @tripStartedShowPin.
  ///
  /// In en, this message translates to:
  /// **'Your trip has started. Show {name} your PIN.'**
  String tripStartedShowPin(String name);

  /// No description provided for @freeDuringBeta.
  ///
  /// In en, this message translates to:
  /// **'Free during the beta: nothing to pay.'**
  String get freeDuringBeta;

  /// No description provided for @tripNoShow.
  ///
  /// In en, this message translates to:
  /// **'You did not board. Nothing to pay.'**
  String get tripNoShow;

  /// No description provided for @tripPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid {amount} · {method}'**
  String tripPaid(String amount, String method);

  /// No description provided for @tripPayNow.
  ///
  /// In en, this message translates to:
  /// **'Pay {name} {amount} directly.'**
  String tripPayNow(String name, String amount);

  /// No description provided for @payMomo.
  ///
  /// In en, this message translates to:
  /// **'MoMo'**
  String get payMomo;

  /// No description provided for @payCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get payCash;

  /// No description provided for @tripTitle.
  ///
  /// In en, this message translates to:
  /// **'Your trip'**
  String get tripTitle;

  /// No description provided for @startTrip.
  ///
  /// In en, this message translates to:
  /// **'Start trip'**
  String get startTrip;

  /// No description provided for @openTrip.
  ///
  /// In en, this message translates to:
  /// **'Open trip'**
  String get openTrip;

  /// No description provided for @startFrom.
  ///
  /// In en, this message translates to:
  /// **'You can start the trip from {time}.'**
  String startFrom(String time);

  /// No description provided for @tripStageScheduled.
  ///
  /// In en, this message translates to:
  /// **'Ready to go'**
  String get tripStageScheduled;

  /// No description provided for @tripStageInProgress.
  ///
  /// In en, this message translates to:
  /// **'On the way'**
  String get tripStageInProgress;

  /// No description provided for @tripStageCompleted.
  ///
  /// In en, this message translates to:
  /// **'Trip ended'**
  String get tripStageCompleted;

  /// No description provided for @boardRider.
  ///
  /// In en, this message translates to:
  /// **'Board'**
  String get boardRider;

  /// No description provided for @onBoard.
  ///
  /// In en, this message translates to:
  /// **'On board'**
  String get onBoard;

  /// No description provided for @pinLocked.
  ///
  /// In en, this message translates to:
  /// **'PIN locked'**
  String get pinLocked;

  /// No description provided for @notBoarded.
  ///
  /// In en, this message translates to:
  /// **'Did not board'**
  String get notBoarded;

  /// No description provided for @boardTitle.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s PIN'**
  String boardTitle(String name);

  /// No description provided for @boardHint.
  ///
  /// In en, this message translates to:
  /// **'Ask {name} for the 4-digit PIN in their Your trips.'**
  String boardHint(String name);

  /// No description provided for @pinField.
  ///
  /// In en, this message translates to:
  /// **'PIN'**
  String get pinField;

  /// No description provided for @wrongPin.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN. Check it with {name}.'**
  String wrongPin(String name);

  /// No description provided for @pinLockedNote.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong PINs. {name} cannot be boarded on this trip.'**
  String pinLockedNote(String name);

  /// No description provided for @endTrip.
  ///
  /// In en, this message translates to:
  /// **'End trip'**
  String get endTrip;

  /// No description provided for @endTripQuestion.
  ///
  /// In en, this message translates to:
  /// **'End the trip?'**
  String get endTripQuestion;

  /// No description provided for @endTripBody.
  ///
  /// In en, this message translates to:
  /// **'Riders not on board are no-shows and owe nothing.'**
  String get endTripBody;

  /// No description provided for @keepDriving.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get keepDriving;

  /// No description provided for @tripEndedNote.
  ///
  /// In en, this message translates to:
  /// **'Riders on board pay you their share directly. Mark each payment when you receive it.'**
  String get tripEndedNote;

  /// No description provided for @paidBy.
  ///
  /// In en, this message translates to:
  /// **'Paid · {method}'**
  String paidBy(String method);

  /// No description provided for @markPaidMomo.
  ///
  /// In en, this message translates to:
  /// **'Paid by MoMo'**
  String get markPaidMomo;

  /// No description provided for @markPaidCash.
  ///
  /// In en, this message translates to:
  /// **'Paid in cash'**
  String get markPaidCash;

  /// No description provided for @inProgressChip.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get inProgressChip;

  /// No description provided for @endedChip.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get endedChip;

  /// No description provided for @canStartChip.
  ///
  /// In en, this message translates to:
  /// **'Ready to start'**
  String get canStartChip;

  /// No description provided for @noRidersOnTrip.
  ///
  /// In en, this message translates to:
  /// **'No riders on this trip.'**
  String get noRidersOnTrip;

  /// No description provided for @ratingNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get ratingNew;

  /// No description provided for @ratingAverage.
  ///
  /// In en, this message translates to:
  /// **'{average} · {count}'**
  String ratingAverage(String average, int count);

  /// No description provided for @starsLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} stars'**
  String starsLabel(int count);

  /// No description provided for @ratePerson.
  ///
  /// In en, this message translates to:
  /// **'Rate {name}'**
  String ratePerson(String name);

  /// No description provided for @rateIntro.
  ///
  /// In en, this message translates to:
  /// **'How was the trip? People see only the average of all ratings, never who gave which stars.'**
  String get rateIntro;

  /// No description provided for @rateComment.
  ///
  /// In en, this message translates to:
  /// **'Comment (optional, read only by KAB)'**
  String get rateComment;

  /// No description provided for @sendRating.
  ///
  /// In en, this message translates to:
  /// **'Send rating'**
  String get sendRating;

  /// No description provided for @ratingSent.
  ///
  /// In en, this message translates to:
  /// **'Thank you. Your rating was saved.'**
  String get ratingSent;

  /// No description provided for @youRated.
  ///
  /// In en, this message translates to:
  /// **'You gave {count} stars'**
  String youRated(int count);

  /// No description provided for @sos.
  ///
  /// In en, this message translates to:
  /// **'SOS'**
  String get sos;

  /// No description provided for @sosSemantics.
  ///
  /// In en, this message translates to:
  /// **'SOS: call 112 and alert KAB'**
  String get sosSemantics;

  /// No description provided for @sosTitle.
  ///
  /// In en, this message translates to:
  /// **'Call 112 and alert KAB?'**
  String get sosTitle;

  /// No description provided for @sosBody.
  ///
  /// In en, this message translates to:
  /// **'KAB’s team gets your position and this trip at once. Then your phone opens the call to 112, Rwanda’s emergency number.'**
  String get sosBody;

  /// No description provided for @sosCall.
  ///
  /// In en, this message translates to:
  /// **'Call 112'**
  String get sosCall;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @sosSent.
  ///
  /// In en, this message translates to:
  /// **'KAB’s team has been alerted.'**
  String get sosSent;

  /// No description provided for @sosNotSent.
  ///
  /// In en, this message translates to:
  /// **'KAB could not be alerted. Call 112 if you have not.'**
  String get sosNotSent;

  /// No description provided for @sosNote.
  ///
  /// In en, this message translates to:
  /// **'SOS calls 112 and tells KAB’s team where you are.'**
  String get sosNote;

  /// No description provided for @followTitle.
  ///
  /// In en, this message translates to:
  /// **'Your trip'**
  String get followTitle;

  /// No description provided for @followGone.
  ///
  /// In en, this message translates to:
  /// **'This trip is no longer under way.'**
  String get followGone;

  /// No description provided for @followWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {name}’s phone to share the car’s position.'**
  String followWaiting(String name);

  /// No description provided for @followNotStarted.
  ///
  /// In en, this message translates to:
  /// **'You will see the car here once the trip starts.'**
  String get followNotStarted;

  /// No description provided for @followSeenAt.
  ///
  /// In en, this message translates to:
  /// **'Car seen at {time}'**
  String followSeenAt(String time);

  /// No description provided for @followCar.
  ///
  /// In en, this message translates to:
  /// **'Follow the car'**
  String get followCar;

  /// No description provided for @shareTrip.
  ///
  /// In en, this message translates to:
  /// **'Share trip'**
  String get shareTrip;

  /// No description provided for @shareTripNote.
  ///
  /// In en, this message translates to:
  /// **'Family or friends can follow the car with the link until the trip ends.'**
  String get shareTripNote;

  /// No description provided for @shareTripMessage.
  ///
  /// In en, this message translates to:
  /// **'I am on a KAB trip. Follow it here until I arrive: {link}'**
  String shareTripMessage(String link);

  /// No description provided for @carSharingOn.
  ///
  /// In en, this message translates to:
  /// **'Riders on this trip see the car’s position until you end the trip. Keep this screen open.'**
  String get carSharingOn;

  /// No description provided for @carSharingOff.
  ///
  /// In en, this message translates to:
  /// **'Turn on location for KAB so riders can see the car.'**
  String get carSharingOff;

  /// No description provided for @sosAlertsTitle.
  ///
  /// In en, this message translates to:
  /// **'SOS alerts'**
  String get sosAlertsTitle;

  /// No description provided for @sosWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 SOS alert} other{{count} SOS alerts}}'**
  String sosWaiting(int count);

  /// No description provided for @sosFrom.
  ///
  /// In en, this message translates to:
  /// **'SOS from {name} · {time}'**
  String sosFrom(String name, String time);

  /// No description provided for @sosNoPosition.
  ///
  /// In en, this message translates to:
  /// **'No position was available.'**
  String get sosNoPosition;

  /// No description provided for @openMap.
  ///
  /// In en, this message translates to:
  /// **'Open map'**
  String get openMap;

  /// No description provided for @callBack.
  ///
  /// In en, this message translates to:
  /// **'Call back'**
  String get callBack;

  /// No description provided for @notifSos.
  ///
  /// In en, this message translates to:
  /// **'{name} pressed SOS'**
  String notifSos(String name);

  /// No description provided for @leaveApplicationQuestion.
  ///
  /// In en, this message translates to:
  /// **'Leave without sending?'**
  String get leaveApplicationQuestion;

  /// No description provided for @leaveApplicationBody.
  ///
  /// In en, this message translates to:
  /// **'What you typed and the photos you added will be lost.'**
  String get leaveApplicationBody;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// No description provided for @discardApplication.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get discardApplication;

  /// No description provided for @payoutTitle.
  ///
  /// In en, this message translates to:
  /// **'How riders pay you'**
  String get payoutTitle;

  /// No description provided for @payoutIntro.
  ///
  /// In en, this message translates to:
  /// **'Riders who travelled with you see these after the trip, to pay you directly. Nobody else sees them.'**
  String get payoutIntro;

  /// No description provided for @payoutNone.
  ///
  /// In en, this message translates to:
  /// **'Add a MoMo number or a bank account, or accept cash, so riders know how to pay you.'**
  String get payoutNone;

  /// No description provided for @payoutAcceptsCash.
  ///
  /// In en, this message translates to:
  /// **'I accept cash'**
  String get payoutAcceptsCash;

  /// No description provided for @payoutAdd.
  ///
  /// In en, this message translates to:
  /// **'Add MoMo or bank account'**
  String get payoutAdd;

  /// No description provided for @payBank.
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get payBank;

  /// No description provided for @markPaidBank.
  ///
  /// In en, this message translates to:
  /// **'Paid by bank'**
  String get markPaidBank;

  /// No description provided for @payoutMomoNumber.
  ///
  /// In en, this message translates to:
  /// **'MoMo number'**
  String get payoutMomoNumber;

  /// No description provided for @payoutBankName.
  ///
  /// In en, this message translates to:
  /// **'Bank name'**
  String get payoutBankName;

  /// No description provided for @payoutAccountName.
  ///
  /// In en, this message translates to:
  /// **'Name on the account'**
  String get payoutAccountName;

  /// No description provided for @payoutAccountNumber.
  ///
  /// In en, this message translates to:
  /// **'Account number'**
  String get payoutAccountNumber;

  /// No description provided for @payoutMomoInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a Rwandan mobile number, like 078 123 4567.'**
  String get payoutMomoInvalid;

  /// No description provided for @payoutBankInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the account number: letters, digits and dashes only.'**
  String get payoutBankInvalid;

  /// No description provided for @payoutNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the name on the account.'**
  String get payoutNameInvalid;

  /// No description provided for @payoutBankNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the bank\'s name.'**
  String get payoutBankNameInvalid;

  /// No description provided for @payoutRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get payoutRemove;

  /// No description provided for @payoutRemoveQuestion.
  ///
  /// In en, this message translates to:
  /// **'Remove this account?'**
  String get payoutRemoveQuestion;

  /// No description provided for @payoutLimit.
  ///
  /// In en, this message translates to:
  /// **'You can add up to 5 accounts.'**
  String get payoutLimit;

  /// No description provided for @payoutDuplicate.
  ///
  /// In en, this message translates to:
  /// **'This account is already on your list.'**
  String get payoutDuplicate;

  /// No description provided for @tripPayWays.
  ///
  /// In en, this message translates to:
  /// **'Ways to pay {name}'**
  String tripPayWays(String name);

  /// No description provided for @copyNumber.
  ///
  /// In en, this message translates to:
  /// **'Copy number'**
  String get copyNumber;

  /// No description provided for @numberCopied.
  ///
  /// In en, this message translates to:
  /// **'Number copied'**
  String get numberCopied;

  /// No description provided for @commissionOwed.
  ///
  /// In en, this message translates to:
  /// **'You owe KAB {amount}. KAB collects it when it reaches {collectAt}.'**
  String commissionOwed(String amount, String collectAt);

  /// No description provided for @commissionBlocked.
  ///
  /// In en, this message translates to:
  /// **'You owe KAB {amount}. Pay it to post new rides. Rides you already posted still go ahead.'**
  String commissionBlocked(String amount);

  /// No description provided for @commissionExplain.
  ///
  /// In en, this message translates to:
  /// **'KAB earns {pct}% of what each rider who boarded pays you.'**
  String commissionExplain(int pct);

  /// No description provided for @notifCommissionDue.
  ///
  /// In en, this message translates to:
  /// **'You owe KAB {amount}. Pay it to keep posting rides.'**
  String notifCommissionDue(String amount);

  /// No description provided for @adminCommissionTitle.
  ///
  /// In en, this message translates to:
  /// **'What drivers owe'**
  String get adminCommissionTitle;

  /// No description provided for @adminCommissionNone.
  ///
  /// In en, this message translates to:
  /// **'No driver owes KAB anything.'**
  String get adminCommissionNone;

  /// No description provided for @adminCommissionCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 driver owes KAB} other{{count} drivers owe KAB}}'**
  String adminCommissionCount(int count);

  /// No description provided for @adminBlocked.
  ///
  /// In en, this message translates to:
  /// **'Can\'t post rides'**
  String get adminBlocked;

  /// No description provided for @adminRecordPayment.
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get adminRecordPayment;

  /// No description provided for @adminRecordPaymentFor.
  ///
  /// In en, this message translates to:
  /// **'Payment from {name}'**
  String adminRecordPaymentFor(String name);

  /// No description provided for @adminAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount (RWF)'**
  String get adminAmount;

  /// No description provided for @adminAmountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount from 1 to {max}.'**
  String adminAmountInvalid(String max);

  /// No description provided for @adminPaymentRecorded.
  ///
  /// In en, this message translates to:
  /// **'Payment recorded'**
  String get adminPaymentRecorded;

  /// No description provided for @aboutTitle.
  ///
  /// In en, this message translates to:
  /// **'About and help'**
  String get aboutTitle;

  /// No description provided for @aboutIntro.
  ///
  /// In en, this message translates to:
  /// **'KAB is carpooling: drivers share the empty seats on trips they already make, and everyone in the car shares the cost of the trip.'**
  String get aboutIntro;

  /// No description provided for @faqTitle.
  ///
  /// In en, this message translates to:
  /// **'Questions'**
  String get faqTitle;

  /// No description provided for @faqCostQ.
  ///
  /// In en, this message translates to:
  /// **'How is the travel cost worked out?'**
  String get faqCostQ;

  /// No description provided for @faqCostA.
  ///
  /// In en, this message translates to:
  /// **'From the trip\'s distance, the car\'s fuel use and the pump price. Everyone in the car shares it, the driver too, and amounts are rounded down, so drivers never make a profit.'**
  String get faqCostA;

  /// No description provided for @faqDropQ.
  ///
  /// In en, this message translates to:
  /// **'Why did my travel cost drop?'**
  String get faqDropQ;

  /// No description provided for @faqDropA.
  ///
  /// In en, this message translates to:
  /// **'When more riders join, everyone pays less. It never goes above what you were shown when you reserved your seat.'**
  String get faqDropA;

  /// No description provided for @faqPayQ.
  ///
  /// In en, this message translates to:
  /// **'How do I pay?'**
  String get faqPayQ;

  /// No description provided for @faqPayA.
  ///
  /// In en, this message translates to:
  /// **'Pay the driver directly after the ride, by MoMo, bank or cash, using the ways the driver added. KAB never holds your money. During the free beta there is nothing to pay.'**
  String get faqPayA;

  /// No description provided for @faqPinQ.
  ///
  /// In en, this message translates to:
  /// **'What is the boarding PIN?'**
  String get faqPinQ;

  /// No description provided for @faqPinA.
  ///
  /// In en, this message translates to:
  /// **'Tell it to the driver when you get in. If you don\'t board, you owe nothing.'**
  String get faqPinA;

  /// No description provided for @faqEarnQ.
  ///
  /// In en, this message translates to:
  /// **'How does KAB earn money?'**
  String get faqEarnQ;

  /// No description provided for @faqEarnA.
  ///
  /// In en, this message translates to:
  /// **'Riders use KAB for free. Drivers owe KAB {pct}% of what riders pay them.'**
  String faqEarnA(int pct);

  /// No description provided for @faqEarnAGeneric.
  ///
  /// In en, this message translates to:
  /// **'Riders use KAB for free. Drivers owe KAB a small part of what riders pay them.'**
  String get faqEarnAGeneric;

  /// No description provided for @faqPrivacyQ.
  ///
  /// In en, this message translates to:
  /// **'Who sees my phone number?'**
  String get faqPrivacyQ;

  /// No description provided for @faqPrivacyA.
  ///
  /// In en, this message translates to:
  /// **'The KAB team, to reach you about your trips or safety. Other riders and drivers never see it: they see your first name, photo and rating. A driver\'s payment accounts are shown only to riders of a trip they still have to pay.'**
  String get faqPrivacyA;

  /// No description provided for @helpTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong?'**
  String get helpTitle;

  /// No description provided for @helpBody.
  ///
  /// In en, this message translates to:
  /// **'For a problem with a person or a trip, open the trip and use Report. In danger, use SOS: it calls 112 and alerts KAB.'**
  String get helpBody;

  /// No description provided for @licencesButton.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get licencesButton;

  /// No description provided for @prefNoSmoking.
  ///
  /// In en, this message translates to:
  /// **'No smoking'**
  String get prefNoSmoking;

  /// No description provided for @prefPetsOk.
  ///
  /// In en, this message translates to:
  /// **'Pets OK'**
  String get prefPetsOk;

  /// No description provided for @prefQuiet.
  ///
  /// In en, this message translates to:
  /// **'Quiet ride'**
  String get prefQuiet;

  /// No description provided for @prefMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get prefMusic;

  /// No description provided for @prefChildrenOk.
  ///
  /// In en, this message translates to:
  /// **'Children OK'**
  String get prefChildrenOk;

  /// No description provided for @prefLuggage.
  ///
  /// In en, this message translates to:
  /// **'Room for luggage'**
  String get prefLuggage;

  /// No description provided for @ridePreferencesTitle.
  ///
  /// In en, this message translates to:
  /// **'Ride preferences'**
  String get ridePreferencesTitle;

  /// No description provided for @ridePreferencesNote.
  ///
  /// In en, this message translates to:
  /// **'Others see these on your profile and your rides.'**
  String get ridePreferencesNote;

  /// No description provided for @preferencesSaved.
  ///
  /// In en, this message translates to:
  /// **'Preferences saved'**
  String get preferencesSaved;

  /// No description provided for @aboutYou.
  ///
  /// In en, this message translates to:
  /// **'About you'**
  String get aboutYou;

  /// No description provided for @aboutYouNote.
  ///
  /// In en, this message translates to:
  /// **'A sentence or two others see on your profile. No phone numbers.'**
  String get aboutYouNote;

  /// No description provided for @aboutSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get aboutSaved;

  /// No description provided for @aboutPerson.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutPerson;

  /// No description provided for @memberSince.
  ///
  /// In en, this message translates to:
  /// **'On KAB since {date}'**
  String memberSince(String date);

  /// No description provided for @personTrips.
  ///
  /// In en, this message translates to:
  /// **'{driven} trips driven · {ridden} trips taken'**
  String personTrips(int driven, int ridden);

  /// No description provided for @personNotFound.
  ///
  /// In en, this message translates to:
  /// **'This profile is not available.'**
  String get personNotFound;

  /// No description provided for @errorCouldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Could not load. Check your connection and try again.'**
  String get errorCouldNotLoad;

  /// No description provided for @monthsLong.
  ///
  /// In en, this message translates to:
  /// **'January,February,March,April,May,June,July,August,September,October,November,December'**
  String get monthsLong;

  /// No description provided for @sortBestMatch.
  ///
  /// In en, this message translates to:
  /// **'Best match'**
  String get sortBestMatch;

  /// No description provided for @sortEarliest.
  ///
  /// In en, this message translates to:
  /// **'Earliest'**
  String get sortEarliest;

  /// No description provided for @sortLowestCost.
  ///
  /// In en, this message translates to:
  /// **'Lowest travel cost'**
  String get sortLowestCost;

  /// No description provided for @sortBestRated.
  ///
  /// In en, this message translates to:
  /// **'Best-rated driver'**
  String get sortBestRated;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @filtersOn.
  ///
  /// In en, this message translates to:
  /// **'Filters ({count})'**
  String filtersOn(int count);

  /// No description provided for @filterWomenOnly.
  ///
  /// In en, this message translates to:
  /// **'Women-only rides'**
  String get filterWomenOnly;

  /// No description provided for @filterRating4.
  ///
  /// In en, this message translates to:
  /// **'Drivers rated 4 stars or more'**
  String get filterRating4;

  /// No description provided for @noRidesMatchFilters.
  ///
  /// In en, this message translates to:
  /// **'No rides match your filters.'**
  String get noRidesMatchFilters;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @showRides.
  ///
  /// In en, this message translates to:
  /// **'Show rides'**
  String get showRides;

  /// No description provided for @editSeries.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editSeries;

  /// No description provided for @repeatOn.
  ///
  /// In en, this message translates to:
  /// **'Repeat on'**
  String get repeatOn;

  /// No description provided for @departureTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Leaves at (Kigali time)'**
  String get departureTimeLabel;

  /// No description provided for @seriesEditNote.
  ///
  /// In en, this message translates to:
  /// **'Upcoming rides nobody has joined move to the new days and time. Rides riders have joined keep their time.'**
  String get seriesEditNote;

  /// No description provided for @seriesUpdated.
  ///
  /// In en, this message translates to:
  /// **'Repeating ride saved'**
  String get seriesUpdated;

  /// No description provided for @seriesUpdatedKept.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Saved. 1 ride riders joined keeps its old time.} other{Saved. {count} rides riders joined keep their old time.}}'**
  String seriesUpdatedKept(int count);

  /// No description provided for @seatsToReserve.
  ///
  /// In en, this message translates to:
  /// **'Seats'**
  String get seatsToReserve;

  /// No description provided for @seatsEach.
  ///
  /// In en, this message translates to:
  /// **'For {seats} seats · {amount} each'**
  String seatsEach(int seats, String amount);

  /// No description provided for @joinNotEnoughSeats.
  ///
  /// In en, this message translates to:
  /// **'Not that many seats are left. Choose fewer.'**
  String get joinNotEnoughSeats;

  /// No description provided for @riderWithSeats.
  ///
  /// In en, this message translates to:
  /// **'{name} · {seats} seats'**
  String riderWithSeats(String name, int seats);

  /// No description provided for @forSeats.
  ///
  /// In en, this message translates to:
  /// **'For {seats} seats'**
  String forSeats(int seats);

  /// No description provided for @approveRidersSwitch.
  ///
  /// In en, this message translates to:
  /// **'I approve each rider'**
  String get approveRidersSwitch;

  /// No description provided for @approveRidersNote.
  ///
  /// In en, this message translates to:
  /// **'Riders send a request; you accept or decline it. Off: riders reserve at once.'**
  String get approveRidersNote;

  /// No description provided for @requestSeat.
  ///
  /// In en, this message translates to:
  /// **'Request seat'**
  String get requestSeat;

  /// No description provided for @requestSent.
  ///
  /// In en, this message translates to:
  /// **'Request sent. {name} will accept or decline it.'**
  String requestSent(String name);

  /// No description provided for @approvesRidersNote.
  ///
  /// In en, this message translates to:
  /// **'{name} accepts each rider. Send a request; you get your PIN once {name} accepts.'**
  String approvesRidersNote(String name);

  /// No description provided for @alreadyRequestedNote.
  ///
  /// In en, this message translates to:
  /// **'You asked to join. Waiting for {name}.'**
  String alreadyRequestedNote(String name);

  /// No description provided for @yourRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get yourRequests;

  /// No description provided for @requestWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {name} to accept'**
  String requestWaiting(String name);

  /// No description provided for @requestDeclinedNote.
  ///
  /// In en, this message translates to:
  /// **'{name} can\'t take you on this ride.'**
  String requestDeclinedNote(String name);

  /// No description provided for @requestClosedNote.
  ///
  /// In en, this message translates to:
  /// **'This ride is no longer available.'**
  String get requestClosedNote;

  /// No description provided for @requestAtMost.
  ///
  /// In en, this message translates to:
  /// **'Your travel cost: at most {amount}'**
  String requestAtMost(String amount);

  /// No description provided for @requestAtMostSeats.
  ///
  /// In en, this message translates to:
  /// **'Your travel cost: at most {amount} for {seats} seats'**
  String requestAtMostSeats(String amount, int seats);

  /// No description provided for @withdrawRequest.
  ///
  /// In en, this message translates to:
  /// **'Withdraw request'**
  String get withdrawRequest;

  /// No description provided for @requestWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'Request withdrawn'**
  String get requestWithdrawn;

  /// No description provided for @requestsWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 request} other{{count} requests}}'**
  String requestsWaiting(int count);

  /// No description provided for @askingToJoin.
  ///
  /// In en, this message translates to:
  /// **'Asking to join'**
  String get askingToJoin;

  /// No description provided for @acceptRequest.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get acceptRequest;

  /// No description provided for @declineRequest.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get declineRequest;

  /// No description provided for @requestAcceptedNote.
  ///
  /// In en, this message translates to:
  /// **'{name} can join. They get their PIN in Your trips.'**
  String requestAcceptedNote(String name);

  /// No description provided for @requestDeclinedDone.
  ///
  /// In en, this message translates to:
  /// **'{name} is told you can\'t take them.'**
  String requestDeclinedDone(String name);

  /// No description provided for @requestNoSeats.
  ///
  /// In en, this message translates to:
  /// **'Not enough seats left for this request.'**
  String get requestNoSeats;

  /// No description provided for @notifRideRequested.
  ///
  /// In en, this message translates to:
  /// **'{name} asks to join your ride'**
  String notifRideRequested(String name);

  /// No description provided for @notifRequestAccepted.
  ///
  /// In en, this message translates to:
  /// **'Your request was accepted. Your PIN is in Your trips.'**
  String get notifRequestAccepted;

  /// No description provided for @notifRequestDeclined.
  ///
  /// In en, this message translates to:
  /// **'The driver can\'t take you on this ride.'**
  String get notifRequestDeclined;

  /// No description provided for @emailTitle.
  ///
  /// In en, this message translates to:
  /// **'What\'s your email?'**
  String get emailTitle;

  /// No description provided for @emailSubtitle.
  ///
  /// In en, this message translates to:
  /// **'We\'ll email you a 6-digit code. No password needed.'**
  String get emailSubtitle;

  /// No description provided for @useEmailInstead.
  ///
  /// In en, this message translates to:
  /// **'Use email instead'**
  String get useEmailInstead;

  /// No description provided for @usePhoneInstead.
  ///
  /// In en, this message translates to:
  /// **'Use phone number instead'**
  String get usePhoneInstead;

  /// No description provided for @changeEmail.
  ///
  /// In en, this message translates to:
  /// **'Change email'**
  String get changeEmail;

  /// No description provided for @errorEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'This email address doesn\'t look right.'**
  String get errorEmailInvalid;

  /// No description provided for @errorContactTaken.
  ///
  /// In en, this message translates to:
  /// **'This is already used by another KAB account.'**
  String get errorContactTaken;

  /// No description provided for @contactAdded.
  ///
  /// In en, this message translates to:
  /// **'Added. You can now sign in with it too.'**
  String get contactAdded;

  /// No description provided for @signInMethods.
  ///
  /// In en, this message translates to:
  /// **'Sign-in'**
  String get signInMethods;

  /// No description provided for @signInMethodsNote.
  ///
  /// In en, this message translates to:
  /// **'Either one opens this account. Other people never see them.'**
  String get signInMethodsNote;

  /// No description provided for @noPhoneYet.
  ///
  /// In en, this message translates to:
  /// **'No phone number'**
  String get noPhoneYet;

  /// No description provided for @noEmailYet.
  ///
  /// In en, this message translates to:
  /// **'No email'**
  String get noEmailYet;

  /// No description provided for @addContact.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addContact;

  /// No description provided for @addPhoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a phone number'**
  String get addPhoneTitle;

  /// No description provided for @addEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Add an email'**
  String get addEmailTitle;

  /// No description provided for @driverNeedsPhone.
  ///
  /// In en, this message translates to:
  /// **'Drivers need a phone number on their account: KAB uses it to reach you about your documents and payments. Other people never see it.'**
  String get driverNeedsPhone;

  /// No description provided for @introShareTitle.
  ///
  /// In en, this message translates to:
  /// **'Share the cost of the trip'**
  String get introShareTitle;

  /// No description provided for @introShareText.
  ///
  /// In en, this message translates to:
  /// **'Drivers offer the empty seats in their car on trips they already make. Everyone in the car shares the travel cost, and the driver never makes a profit.'**
  String get introShareText;

  /// No description provided for @introPinTitle.
  ///
  /// In en, this message translates to:
  /// **'Your boarding PIN'**
  String get introPinTitle;

  /// No description provided for @introPinText.
  ///
  /// In en, this message translates to:
  /// **'When you reserve a seat you get a 4-digit PIN. Tell it to the driver when you get in, so only the right people board.'**
  String get introPinText;

  /// No description provided for @introPayTitle.
  ///
  /// In en, this message translates to:
  /// **'Pay the driver directly'**
  String get introPayTitle;

  /// No description provided for @introPayText.
  ///
  /// In en, this message translates to:
  /// **'After the ride, pay your share to the driver by MoMo, bank or cash. Riders use KAB for free.'**
  String get introPayText;

  /// No description provided for @introNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get introNext;

  /// No description provided for @introStart.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get introStart;

  /// No description provided for @introSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get introSkip;

  /// No description provided for @walletTitle.
  ///
  /// In en, this message translates to:
  /// **'Wallet'**
  String get walletTitle;

  /// No description provided for @walletNote.
  ///
  /// In en, this message translates to:
  /// **'KAB never holds your money: riders pay their driver directly. This is what your trips recorded.'**
  String get walletNote;

  /// No description provided for @walletOweNow.
  ///
  /// In en, this message translates to:
  /// **'You owe now'**
  String get walletOweNow;

  /// No description provided for @walletPaidThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Paid this month'**
  String get walletPaidThisMonth;

  /// No description provided for @walletHowToPay.
  ///
  /// In en, this message translates to:
  /// **'How to pay: open Your trips'**
  String get walletHowToPay;

  /// No description provided for @walletPayments.
  ///
  /// In en, this message translates to:
  /// **'Your payments'**
  String get walletPayments;

  /// No description provided for @walletNoPayments.
  ///
  /// In en, this message translates to:
  /// **'No travel costs yet. Trips during the free beta cost nothing.'**
  String get walletNoPayments;

  /// No description provided for @walletToPay.
  ///
  /// In en, this message translates to:
  /// **'To pay {name}'**
  String walletToPay(String name);

  /// No description provided for @walletAsDriver.
  ///
  /// In en, this message translates to:
  /// **'As a driver'**
  String get walletAsDriver;

  /// No description provided for @walletReceivedThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Received from riders this month'**
  String get walletReceivedThisMonth;

  /// No description provided for @walletStillDue.
  ///
  /// In en, this message translates to:
  /// **'Riders still owe you'**
  String get walletStillDue;

  /// No description provided for @walletOweKab.
  ///
  /// In en, this message translates to:
  /// **'You owe KAB'**
  String get walletOweKab;

  /// No description provided for @walletTrips.
  ///
  /// In en, this message translates to:
  /// **'Your trips with riders'**
  String get walletTrips;

  /// No description provided for @walletNoTrips.
  ///
  /// In en, this message translates to:
  /// **'No finished trips with riders yet.'**
  String get walletNoTrips;

  /// No description provided for @walletTripLine.
  ///
  /// In en, this message translates to:
  /// **'{seats, plural, =1{1 rider} other{{seats} riders}} · received {received} · KAB {commission}'**
  String walletTripLine(int seats, String received, String commission);

  /// No description provided for @walletPaidToKab.
  ///
  /// In en, this message translates to:
  /// **'Your payments to KAB'**
  String get walletPaidToKab;

  /// No description provided for @payWithMomo.
  ///
  /// In en, this message translates to:
  /// **'Pay with MoMo'**
  String get payWithMomo;

  /// No description provided for @momoCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'MoMo code copied: {code}. Open the Phone app, paste it and call.'**
  String momoCodeCopied(String code);

  /// No description provided for @iPaid.
  ///
  /// In en, this message translates to:
  /// **'I\'ve paid'**
  String get iPaid;

  /// No description provided for @iPaidChange.
  ///
  /// In en, this message translates to:
  /// **'Change how I paid'**
  String get iPaidChange;

  /// No description provided for @iPaidHow.
  ///
  /// In en, this message translates to:
  /// **'How did you pay?'**
  String get iPaidHow;

  /// No description provided for @iPaidSent.
  ///
  /// In en, this message translates to:
  /// **'{name} was told. They confirm it when they see the money.'**
  String iPaidSent(String name);

  /// No description provided for @iPaidWaiting.
  ///
  /// In en, this message translates to:
  /// **'You said you paid by {method}. Waiting for {name} to confirm.'**
  String iPaidWaiting(String method, String name);

  /// No description provided for @riderSaysPaid.
  ///
  /// In en, this message translates to:
  /// **'{name} says they paid by {method}. Check, then confirm below.'**
  String riderSaysPaid(String name, String method);

  /// No description provided for @notifRiderPaid.
  ///
  /// In en, this message translates to:
  /// **'{name} says they paid you {amount}'**
  String notifRiderPaid(String name, String amount);

  /// No description provided for @recentSearches.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recentSearches;

  /// No description provided for @savePlaceTitle.
  ///
  /// In en, this message translates to:
  /// **'Save this place'**
  String get savePlaceTitle;

  /// No description provided for @placeHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get placeHome;

  /// No description provided for @placeWork.
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get placeWork;

  /// No description provided for @placeOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get placeOther;

  /// No description provided for @placeSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved as {name}'**
  String placeSaved(String name);

  /// No description provided for @placesFull.
  ///
  /// In en, this message translates to:
  /// **'You can save up to 10 places. Remove one first.'**
  String get placesFull;

  /// No description provided for @removePlace.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removePlace;

  /// No description provided for @findTripAgain.
  ///
  /// In en, this message translates to:
  /// **'Find this trip again'**
  String get findTripAgain;

  /// No description provided for @alertNoneYet.
  ///
  /// In en, this message translates to:
  /// **'No ride at that time yet. KAB can tell you when a driver posts one.'**
  String get alertNoneYet;

  /// No description provided for @alertNoneSuit.
  ///
  /// In en, this message translates to:
  /// **'None suit you? KAB can tell you when a driver posts another.'**
  String get alertNoneSuit;

  /// No description provided for @alertCreate.
  ///
  /// In en, this message translates to:
  /// **'Tell me when a ride is posted'**
  String get alertCreate;

  /// No description provided for @alertCreated.
  ///
  /// In en, this message translates to:
  /// **'Done. You\'ll get a notification for the next 30 days.'**
  String get alertCreated;

  /// No description provided for @alertsFull.
  ///
  /// In en, this message translates to:
  /// **'You can have up to 5 ride alerts. Remove one on Where to? first.'**
  String get alertsFull;

  /// No description provided for @alertsTitle.
  ///
  /// In en, this message translates to:
  /// **'Ride alerts'**
  String get alertsTitle;

  /// No description provided for @alertAround.
  ///
  /// In en, this message translates to:
  /// **'Around {time}, any day'**
  String alertAround(String time);

  /// No description provided for @notifRideAlert.
  ///
  /// In en, this message translates to:
  /// **'{name} posted a ride on your route ({amount} each)'**
  String notifRideAlert(String name, String amount);

  /// No description provided for @alertOn.
  ///
  /// In en, this message translates to:
  /// **'KAB will tell you when a driver posts a ride on this route.'**
  String get alertOn;

  /// No description provided for @deleteAccountButton.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get deleteAccountButton;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountBody.
  ///
  /// In en, this message translates to:
  /// **'This can\'t be undone.\n\nDeleted: your name, photo, About, ride preferences, phone number and email, payment accounts, driver documents, saved places, alerts, chat messages and rating comments. Your upcoming bookings and rides are cancelled.\n\nKept without your name, because others\' records need them: past trips and their amounts, what a driver owes KAB, star ratings, and safety reports.\n\nYou can sign up again later with the same phone or email, as a new account.'**
  String get deleteAccountBody;

  /// No description provided for @deleteAccountConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get deleteAccountConfirm;

  /// No description provided for @accountDeleted.
  ///
  /// In en, this message translates to:
  /// **'Your account was deleted.'**
  String get accountDeleted;

  /// No description provided for @deleteAccountDuringTrip.
  ///
  /// In en, this message translates to:
  /// **'Finish your trip first, then delete your account.'**
  String get deleteAccountDuringTrip;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicy;

  /// No description provided for @termsOfUse.
  ///
  /// In en, this message translates to:
  /// **'Terms of use'**
  String get termsOfUse;

  /// No description provided for @agreeToTerms.
  ///
  /// In en, this message translates to:
  /// **'By continuing, you agree to KAB\'s terms of use and privacy policy.'**
  String get agreeToTerms;

  /// No description provided for @legalEnglishOnly.
  ///
  /// In en, this message translates to:
  /// **'This document is in English for now. A Kinyarwanda version is coming.'**
  String get legalEnglishOnly;

  /// No description provided for @driverPhoneSection.
  ///
  /// In en, this message translates to:
  /// **'Your phone number'**
  String get driverPhoneSection;

  /// No description provided for @driverPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get driverPhoneLabel;

  /// No description provided for @driverPhoneCallNote.
  ///
  /// In en, this message translates to:
  /// **'KAB will call you on this number to check it before approving you. Riders never see it.'**
  String get driverPhoneCallNote;

  /// No description provided for @phoneMobileInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a Rwandan mobile number, for example 078 123 4567'**
  String get phoneMobileInvalid;

  /// No description provided for @adminPhoneToCall.
  ///
  /// In en, this message translates to:
  /// **'Phone to check'**
  String get adminPhoneToCall;

  /// No description provided for @adminCall.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get adminCall;

  /// No description provided for @adminPhoneCheckButton.
  ///
  /// In en, this message translates to:
  /// **'I called and this number is correct'**
  String get adminPhoneCheckButton;

  /// No description provided for @adminPhoneChecked.
  ///
  /// In en, this message translates to:
  /// **'Phone checked by a call'**
  String get adminPhoneChecked;

  /// No description provided for @adminPhoneBySms.
  ///
  /// In en, this message translates to:
  /// **'Phone confirmed by SMS'**
  String get adminPhoneBySms;

  /// No description provided for @adminCallFirst.
  ///
  /// In en, this message translates to:
  /// **'Call the driver to check their phone number before approving.'**
  String get adminCallFirst;

  /// No description provided for @welcomePhoneSubtitle.
  ///
  /// In en, this message translates to:
  /// **'One more thing: KAB now needs a phone number for every account.'**
  String get welcomePhoneSubtitle;

  /// No description provided for @contactPhoneNote.
  ///
  /// In en, this message translates to:
  /// **'Only the KAB team sees it, to reach you about your trips or safety. Other riders and drivers never do.'**
  String get contactPhoneNote;

  /// No description provided for @signInEmailNote.
  ///
  /// In en, this message translates to:
  /// **'Your email opens this account. Other people never see it.'**
  String get signInEmailNote;

  /// No description provided for @callPerson.
  ///
  /// In en, this message translates to:
  /// **'Call {name}: {phone}'**
  String callPerson(String name, String phone);

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// No description provided for @crashReportsTitle.
  ///
  /// In en, this message translates to:
  /// **'Send crash reports'**
  String get crashReportsTitle;

  /// No description provided for @crashReportsNote.
  ///
  /// In en, this message translates to:
  /// **'Tells the KAB team when the app fails, so they can fix it. Your name, phone number, email and location are never included.'**
  String get crashReportsNote;

  /// No description provided for @adminSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get adminSettingsTitle;

  /// No description provided for @adminSettingsNote.
  ///
  /// In en, this message translates to:
  /// **'Fuel prices, commission, chat words'**
  String get adminSettingsNote;

  /// No description provided for @settingFuelPrices.
  ///
  /// In en, this message translates to:
  /// **'Fuel prices'**
  String get settingFuelPrices;

  /// No description provided for @settingFuelNote.
  ///
  /// In en, this message translates to:
  /// **'A new price counts for new rides. Rides already posted keep their cost.'**
  String get settingFuelNote;

  /// No description provided for @pricePerLitre.
  ///
  /// In en, this message translates to:
  /// **'{price} per litre'**
  String pricePerLitre(String price);

  /// No description provided for @settingCommission.
  ///
  /// In en, this message translates to:
  /// **'Commission'**
  String get settingCommission;

  /// No description provided for @settingCommissionNote.
  ///
  /// In en, this message translates to:
  /// **'A new percentage counts for trips that end after the change.'**
  String get settingCommissionNote;

  /// No description provided for @settingCommissionPct.
  ///
  /// In en, this message translates to:
  /// **'KAB\'s share of what riders pay'**
  String get settingCommissionPct;

  /// No description provided for @settingCollectAt.
  ///
  /// In en, this message translates to:
  /// **'Drivers must pay when they owe'**
  String get settingCollectAt;

  /// No description provided for @settingChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get settingChat;

  /// No description provided for @wordsTitle.
  ///
  /// In en, this message translates to:
  /// **'Words not allowed in chat'**
  String get wordsTitle;

  /// No description provided for @settingFixed.
  ///
  /// In en, this message translates to:
  /// **'Not changed here'**
  String get settingFixed;

  /// No description provided for @settingFixedNote.
  ///
  /// In en, this message translates to:
  /// **'Paid rides need approval from RURA first.'**
  String get settingFixedNote;

  /// No description provided for @settingPaidRides.
  ///
  /// In en, this message translates to:
  /// **'Paid rides'**
  String get settingPaidRides;

  /// No description provided for @settingPhoneCheck.
  ///
  /// In en, this message translates to:
  /// **'Drivers\' phone check'**
  String get settingPhoneCheck;

  /// No description provided for @settingOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get settingOn;

  /// No description provided for @settingOff.
  ///
  /// In en, this message translates to:
  /// **'Off (free beta)'**
  String get settingOff;

  /// No description provided for @settingBySms.
  ///
  /// In en, this message translates to:
  /// **'By SMS code'**
  String get settingBySms;

  /// No description provided for @settingByCall.
  ///
  /// In en, this message translates to:
  /// **'An admin calls'**
  String get settingByCall;

  /// No description provided for @settingHistory.
  ///
  /// In en, this message translates to:
  /// **'Latest changes'**
  String get settingHistory;

  /// No description provided for @settingHistoryNone.
  ///
  /// In en, this message translates to:
  /// **'No changes yet.'**
  String get settingHistoryNone;

  /// No description provided for @settingNow.
  ///
  /// In en, this message translates to:
  /// **'Now: {value}'**
  String settingNow(String value);

  /// No description provided for @settingNewValue.
  ///
  /// In en, this message translates to:
  /// **'New value'**
  String get settingNewValue;

  /// No description provided for @settingTermsNote.
  ///
  /// In en, this message translates to:
  /// **'The terms of use tell drivers about this. Update them and tell drivers before you change it.'**
  String get settingTermsNote;

  /// No description provided for @settingRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a value from {min} to {max}.'**
  String settingRange(String min, String max);

  /// No description provided for @settingConfirm.
  ///
  /// In en, this message translates to:
  /// **'Change from {from} to {to}?'**
  String settingConfirm(String from, String to);

  /// No description provided for @settingSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get settingSaved;

  /// No description provided for @settingChangedMeanwhile.
  ///
  /// In en, this message translates to:
  /// **'Someone changed this meanwhile. Look at the new value and try again.'**
  String get settingChangedMeanwhile;

  /// No description provided for @historyWordAdded.
  ///
  /// In en, this message translates to:
  /// **'Chat word added: {word}'**
  String historyWordAdded(String word);

  /// No description provided for @historyWordRemoved.
  ///
  /// In en, this message translates to:
  /// **'Chat word removed: {word}'**
  String historyWordRemoved(String word);

  /// No description provided for @historyOutsideApp.
  ///
  /// In en, this message translates to:
  /// **'Outside the app'**
  String get historyOutsideApp;

  /// No description provided for @wordsNote.
  ///
  /// In en, this message translates to:
  /// **'A message with one of these words is not sent. Only whole words count, one word at a time.'**
  String get wordsNote;

  /// No description provided for @wordNew.
  ///
  /// In en, this message translates to:
  /// **'New word'**
  String get wordNew;

  /// No description provided for @wordAdd.
  ///
  /// In en, this message translates to:
  /// **'Add word'**
  String get wordAdd;

  /// No description provided for @wordInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter one word of 2 to 40 letters.'**
  String get wordInvalid;

  /// No description provided for @wordAdded.
  ///
  /// In en, this message translates to:
  /// **'Added: {word}'**
  String wordAdded(String word);

  /// No description provided for @wordAlready.
  ///
  /// In en, this message translates to:
  /// **'This word is already in the list'**
  String get wordAlready;

  /// No description provided for @wordRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get wordRemove;

  /// No description provided for @wordRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed: {word}'**
  String wordRemoved(String word);

  /// No description provided for @wordRemoveAsk.
  ///
  /// In en, this message translates to:
  /// **'Remove \"{word}\" from the list?'**
  String wordRemoveAsk(String word);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'rw'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'rw':
      return AppLocalizationsRw();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
