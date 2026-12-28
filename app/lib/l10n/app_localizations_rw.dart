// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Kinyarwanda (`rw`).
class AppLocalizationsRw extends AppLocalizations {
  AppLocalizationsRw([String locale = 'rw']) : super(locale);

  @override
  String get phoneTitle => 'Andika nimero ya telefoni yawe';

  @override
  String get phoneSubtitle => 'Turakoherereza kode y\'imibare 6 kuri SMS.';

  @override
  String get phoneFormatError =>
      'Andika nimero ya telefoni yo mu Rwanda, urugero 078 123 4567';

  @override
  String get sendCode => 'Ohereza kode';

  @override
  String get codeTitle => 'Andika kode';

  @override
  String codeSentTo(String phone) {
    return 'Twohereje kode y\'imibare 6 kuri $phone.';
  }

  @override
  String get continueButton => 'Komeza';

  @override
  String resendIn(int seconds) {
    return 'Wongere usabe kode mu masegonda $seconds';
  }

  @override
  String get resendCode => 'Ongera usabe kode';

  @override
  String get newCodeSent => 'Kode nshya iri mu nzira.';

  @override
  String get changePhone => 'Hindura nimero ya telefoni';

  @override
  String get errorNoConnection =>
      'Ntibishoboye kugera kuri seriveri. Reba interineti yawe hanyuma wongere ugerageze.';

  @override
  String get errorWrongCode =>
      'Iyo kode si yo cyangwa igihe cyayo cyarangiye. Yigenzure cyangwa usabe indi nshya.';

  @override
  String get errorTooManyTries =>
      'Wagerageje inshuro nyinshi. Tegereza iminota mike hanyuma wongere ugerageze.';

  @override
  String get errorSmsFailed =>
      'Ntitwashoboye kohereza SMS. Ongera ugerageze mu minota mike. Ushobora no kwinjira ukoresheje email.';

  @override
  String get errorGeneric => 'Habaye ikibazo. Ongera ugerageze.';

  @override
  String get errorCouldNotSave =>
      'Ntibyabitswe. Reba interineti yawe hanyuma wongere ugerageze.';

  @override
  String get welcomeTitle => 'Murakaza neza kuri KAB';

  @override
  String get welcomeSubtitle =>
      'Abandi bagenzi n\'abashoferi bazabona izina ryawe n\'ifoto yawe.';

  @override
  String get addPhotoOptional => 'Shyiraho ifoto (si ngombwa)';

  @override
  String get addPhoto => 'Shyiraho ifoto';

  @override
  String get changePhoto => 'Hindura ifoto';

  @override
  String get removePhoto => 'Kuraho';

  @override
  String get takePhoto => 'Fata ifoto';

  @override
  String get chooseFromGallery => 'Hitamo mu mafoto yawe';

  @override
  String get firstName => 'Izina';

  @override
  String get nameEmpty => 'Andika izina ryawe.';

  @override
  String get nameTooLong => 'Koresha inyuguti 50 cyangwa munsi yazo.';

  @override
  String get profileTitle => 'Umwirondoro';

  @override
  String get saveName => 'Bika izina';

  @override
  String get nameSaved => 'Izina ryabitswe';

  @override
  String get photoSaved => 'Ifoto yabitswe';

  @override
  String get photoRemoved => 'Ifoto yakuweho';

  @override
  String get language => 'Ururimi';

  @override
  String get signOut => 'Sohoka';

  @override
  String helloName(String name) {
    return 'Muraho, $name';
  }

  @override
  String get profileLoadError =>
      'Ntibyashobotse gufungura umwirondoro wawe. Reba interineti yawe.';

  @override
  String get tryAgain => 'Ongera ugerageze';

  @override
  String get driverCardTitle => 'Twara na KAB';

  @override
  String get driverCardBody =>
      'Sangiza abandi imyanya irimo ubusa mu modoka yawe, mugabane ikiguzi cy\'urugendo.';

  @override
  String get becomeDriver => 'Ba umushoferi';

  @override
  String get driverPendingTitle => 'Ubusabe bwoherejwe';

  @override
  String get driverPendingBody => 'Turimo kugenzura ibyangombwa byawe.';

  @override
  String get editApplication => 'Hindura ubusabe';

  @override
  String get driverApprovedTitle => 'Uri umushoferi wa KAB';

  @override
  String get driverApprovedBody =>
      'Ubu ushobora gutangaza ingendo no gusangira imyanya irimo ubusa.';

  @override
  String get driverRejectedTitle => 'Ubusabe bwawe ntibwemewe';

  @override
  String driverRejectedReason(String reason) {
    return 'Impamvu: $reason';
  }

  @override
  String get fixAndResend => 'Kosora wongere wohereze';

  @override
  String get documentsSection => '1. Ibyangombwa byawe';

  @override
  String get documentsPrivate =>
      'Abakozi ba KAB ni bo bonyine babona aya mafoto.';

  @override
  String get licenceNumber => 'Nimero y\'uruhushya rwo gutwara';

  @override
  String get nationalIdPhoto => 'Indangamuntu';

  @override
  String get licencePhoto => 'Uruhushya rwo gutwara';

  @override
  String get carSection => '2. Imodoka yawe';

  @override
  String get plate => 'Puraki';

  @override
  String get makeModel => 'Ubwoko bw\'imodoka';

  @override
  String get makeModelHint => 'Urugero: Toyota Corolla';

  @override
  String get colour => 'Ibara';

  @override
  String get passengerSeats => 'Imyanya y\'abagenzi';

  @override
  String get registrationPhoto =>
      'Ikarita y\'iyandikwa ry\'imodoka (carte jaune)';

  @override
  String get sendApplication => 'Ohereza ubusabe';

  @override
  String get fieldRequired => 'Uzuza aha.';

  @override
  String get licenceInvalid =>
      'Andika nimero nk\'uko yanditse ku ruhushya rwawe.';

  @override
  String get plateInvalid => 'Andika puraki nyayo, urugero RAB 123 C.';

  @override
  String get plateTaken => 'Iyi puraki isanzwe yanditse muri KAB.';

  @override
  String get photoRequired => 'Shyiraho iyi foto.';

  @override
  String get adminCardTitle => 'Ubusabe bw\'abashoferi';

  @override
  String adminWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ubusabe butegereje: $count',
      zero: 'Nta busabe butegereje',
    );
    return '$_temp0';
  }

  @override
  String get adminReview => 'Suzuma';

  @override
  String get adminNoPending => 'Nta busabe butegereje.';

  @override
  String adminSentAt(String time) {
    return 'Bwoherejwe $time';
  }

  @override
  String get adminNoCar => 'Nta modoka yongeweho';

  @override
  String get adminApprove => 'Emeza';

  @override
  String get adminReject => 'Anga';

  @override
  String adminApproveConfirm(String name) {
    return 'Wemeza $name nk\'umushoferi?';
  }

  @override
  String get adminRejectTitle => 'Kuki wanze ubu busabe?';

  @override
  String get adminRejectHint => 'Umushoferi azabona iyi mpamvu.';

  @override
  String get cancel => 'Reka';

  @override
  String adminApproved(String name) {
    return '$name ubu ni umushoferi.';
  }

  @override
  String get adminRejected => 'Ubusabe bwanzwe.';

  @override
  String get adminDocuments => 'Ibyangombwa';

  @override
  String get adminCar => 'Imodoka';

  @override
  String get adminOwnApplication =>
      'Ubu ni ubusabe bwawe. Undi muyobozi ni we ugomba kubusuzuma.';

  @override
  String get postRide => 'Tangaza urugendo';

  @override
  String get whereSection => 'Aho';

  @override
  String get pickupPlace => 'Aho uhagurukira';

  @override
  String get destinationPlace => 'Aho ujya';

  @override
  String get chooseOnMap => 'Hitamo ku ikarita';

  @override
  String get changePlace => 'Hindura';

  @override
  String get placeChosen => 'Hatoranyijwe ku ikarita';

  @override
  String get placeNotChosen => 'Ntiharatoranywa';

  @override
  String get placeName => 'Izina ry\'aho hantu';

  @override
  String get placeNameHint => 'urugero: Isoko rya Kimironko';

  @override
  String get placeRequired => 'Hitamo aha hantu ku ikarita.';

  @override
  String get placeNameRequired => 'Andika izina abagenzi bazamenya.';

  @override
  String get placesTooClose => 'Aho uhagurukira n\'aho ujya byegeranye cyane.';

  @override
  String get useThisPlace => 'Koresha aha hantu';

  @override
  String get whenSection => 'Igihe';

  @override
  String get chooseDate => 'Hitamo itariki';

  @override
  String get chooseTime => 'Hitamo isaha';

  @override
  String get whenRequired => 'Hitamo itariki n\'isaha yo guhaguruka.';

  @override
  String kigaliTimeNote(int minutes) {
    return 'Isaha y\'i Kigali. Nibura iminota $minutes uhereye ubu.';
  }

  @override
  String departureTooSoon(int minutes) {
    return 'Hitamo isaha nibura iminota $minutes uhereye ubu.';
  }

  @override
  String get carAndSeats => 'Imodoka n\'imyanya';

  @override
  String get seatsOffered => 'Imyanya y\'abagenzi';

  @override
  String get noCar => 'Banza wongere imodoka yawe mu busabe bwawe bwo gutwara.';

  @override
  String ridersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Abagenzi $count',
      one: 'Umugenzi 1',
    );
    return '$_temp0';
  }

  @override
  String tooManySeats(int seats) {
    return 'Imodoka yawe ifite imyanya $seats gusa y\'abagenzi.';
  }

  @override
  String get notApprovedDriver =>
      'Abashoferi bemejwe gusa ni bo bashobora gutangaza ingendo.';

  @override
  String get postRideButton => 'Tangaza urugendo';

  @override
  String get ridePosted => 'Urugendo rwatangajwe';

  @override
  String get checkMarkedItems => 'Reba ibyanditswe mu ibara ritukura hejuru.';

  @override
  String get repeatOnce => 'Rimwe';

  @override
  String get repeatWeekly => 'Buri cyumweru';

  @override
  String get weekdaysShort =>
      'Mbere,Kabiri,Gatatu,Kane,Gatanu,Gatandatu,Cyumweru';

  @override
  String get daysRequired => 'Hitamo nibura umunsi umwe.';

  @override
  String get timeRequired => 'Hitamo isaha yo guhaguruka.';

  @override
  String get repeatNote =>
      'Isaha y\'i Kigali. Ingendo zishyirwaho iminsi 7 iri imbere, hanyuma buri joro.';

  @override
  String seriesSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Urugendo rusubirwamo rwabitswe. Ingendo $count zongewe mu minsi 7 iri imbere.',
      one: 'Urugendo rusubirwamo rwabitswe. Urugendo 1 rwongewe mu minsi 7 iri imbere.',
    );
    return '$_temp0';
  }

  @override
  String get myRides => 'Ingendo zawe';

  @override
  String get noRidesYet =>
      'Nta ngendo ziri imbere. Ingendo utangaje zigaragara hano.';

  @override
  String get repeatingRides => 'Ingendo zisubirwamo';

  @override
  String get everyDay => 'Buri munsi';

  @override
  String everyDays(String days) {
    return 'Buri $days';
  }

  @override
  String seatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Imyanya $count',
      one: 'Umwanya 1',
    );
    return '$_temp0';
  }

  @override
  String get seriesTimeNote =>
      'Uru rugendo rusubirwamo buri cyumweru. Kugira ngo uhindure isaha cyangwa iminsi, kanda Hindura munsi y\'Ingendo zisubirwamo.';

  @override
  String get saveChanges => 'Bika impinduka';

  @override
  String get rideSaved => 'Impinduka zabitswe';

  @override
  String get cancelRide => 'Hagarika urugendo';

  @override
  String get cancelRideQuestion => 'Uhagarike uru rugendo?';

  @override
  String get cancelRideBody =>
      'Abagenzi ntibazongera kurubona. Urugendo rwahagaritswe ntirushobora kongera gufungurwa.';

  @override
  String get keepRide => 'Rugumishe';

  @override
  String get rideCancelled => 'Urugendo rwahagaritswe';

  @override
  String get stopSeries => 'Hagarika';

  @override
  String get stopSeriesQuestion => 'Uhagarike uru rugendo rusubirwamo?';

  @override
  String stopSeriesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Nta ngendo nshya zizongerwaho, kandi ingendo zarwo $count ziri imbere zizahagarikwa.',
      one: 'Nta ngendo nshya zizongerwaho, kandi urugendo rwarwo ruri imbere ruzahagarikwa.',
      zero: 'Nta ngendo nshya zizongerwaho.',
    );
    return '$_temp0';
  }

  @override
  String get keepSeries => 'Rugumishe';

  @override
  String get seriesStopped => 'Urugendo rusubirwamo rwahagaritswe';

  @override
  String get searchPlaceHint => 'Shakisha ahantu';

  @override
  String get clearSearch => 'Siba';

  @override
  String get noPlacesFound =>
      'Nta hantu habonetse. Gerageza irindi zina, cyangwa wimure ikarita.';

  @override
  String get placeSearchFailed =>
      'Gushakisha ntibikora ubu. Wimure ikarita ugere aho hantu.';

  @override
  String get useMyLocation => 'Koresha aho ndi';

  @override
  String get locationOff =>
      'Aho uri ntihagaragara. Bifungure mu igenamiterere rya telefoni.';

  @override
  String get locationDenied =>
      'KAB ikeneye uruhushya rwawe kugira ngo ibone aho uri.';

  @override
  String get locationDeniedForever =>
      'KAB yabujijwe kubona aho uri. Bihindure mu igenamiterere.';

  @override
  String get locationFailed => 'Aho uri ntihabonetse. Wimure ikarita.';

  @override
  String get openSettings => 'Igenamiterere';

  @override
  String get fuelSection => 'Gusangira ikiguzi cy\'urugendo';

  @override
  String get fuelAfterPlaces =>
      'Hitamo aho uhagurukira n\'aho ujya kugira ngo ubone ikiguzi cy\'urugendo.';

  @override
  String fuelTripLine(String cost, String km) {
    return 'Ikiguzi cy\'urugendo $cost · km $km';
  }

  @override
  String fuelCarLine(String fuel, String litres) {
    return '$fuel, litiro $litres ku km 100';
  }

  @override
  String get changeFuel => 'Hindura';

  @override
  String fuelShareFull(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Umugabane wa buri wese n\'abagenzi $count',
      one: 'Umugabane wa buri wese n\'umugenzi 1',
    );
    return '$_temp0';
  }

  @override
  String get perSeatTitle => 'Buri wese yishyura';

  @override
  String get fuelExplainShared =>
      'Wowe n\'abagenzi bawe musangira ikiguzi cy\'urugendo. Abagenzi bakwishyura umugabane wabo nyuma y\'urugendo. Amafaranga ashyirwa hasi, ku buryo utigera wunguka.';

  @override
  String get fuelExplainRiders =>
      'Abagenzi bawe basangira ikiguzi cy\'urugendo. Bakwishyura umugabane wabo nyuma y\'urugendo. Amafaranga ashyirwa hasi, ku buryo utigera wunguka.';

  @override
  String get fuelType => 'Ubwoko bwa lisansi';

  @override
  String get petrol => 'Esansi';

  @override
  String get diesel => 'Mazutu';

  @override
  String get litresPer100km => 'Lisansi ikoreshwa (litiro ku km 100)';

  @override
  String get litresHint => 'Imodoka nyinshi nto zikoresha litiro 6 kugeza 9.';

  @override
  String get litresInvalid => 'Andika umubare uri hagati ya 3 na 30.';

  @override
  String get carFuelTitle => 'Lisansi y\'imodoka yawe';

  @override
  String get save => 'Bika';

  @override
  String myRideFuel(String amount) {
    return 'Ikiguzi $amount';
  }

  @override
  String seatsTaken(int taken, int total) {
    return 'Imyanya $taken kuri $total yafashwe';
  }

  @override
  String get ridersJoined => 'Abagenzi bifatanyije';

  @override
  String get noRidersYet => 'Nta mugenzi uraza.';

  @override
  String riderShare(String amount) {
    return 'Igiciro $amount';
  }

  @override
  String fewerSeatsThanRiders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Abagenzi $count bamaze kwifatanya. Ntushobora kugabanya imyanya.',
      one: 'Umugenzi 1 yamaze kwifatanya. Ntushobora kugabanya imyanya.',
    );
    return '$_temp0';
  }

  @override
  String get cancelRideRidersNote =>
      'Abagenzi bifatanyije bazabona ko urugendo rwahagaritswe.';

  @override
  String get findRideTitle => 'Ukeneye kugenda?';

  @override
  String get findRideBody =>
      'Shaka umushoferi ujya aho ujya, musangire ikiguzi cy\'urugendo.';

  @override
  String get whereTo => 'Ujya he?';

  @override
  String get yourTrips => 'Ingendo zanjye';

  @override
  String get leaveAround => 'Igihe cyo kugenda';

  @override
  String get findRides => 'Shaka ingendo';

  @override
  String get searchNeedsPlaces => 'Hitamo aho uhagurukira n\'aho ujya.';

  @override
  String ridesFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ingendo $count zica inzira yawe',
      one: 'Urugendo 1 ruca inzira yawe',
      zero: 'Nta rugendo rubonetse',
    );
    return '$_temp0';
  }

  @override
  String get noRidesFound =>
      'Nta rugendo ruca inzira yawe icyo gihe. Gerageza ikindi gihe, cyangwa wongere urebe nyuma.';

  @override
  String get listView => 'Urutonde';

  @override
  String get mapView => 'Ikarita';

  @override
  String leavesAt(String time) {
    return 'Ihaguruka $time';
  }

  @override
  String seatsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Hasigaye imyanya $count',
      one: 'Hasigaye umwanya 1',
    );
    return '$_temp0';
  }

  @override
  String walkToRoute(int metres) {
    return 'm $metres uvuye aho uhagurukira';
  }

  @override
  String get womenOnly => 'Abagore gusa';

  @override
  String get joinedLabel => 'Wifatanyije';

  @override
  String carLine(String model, String colour) {
    return '$model · $colour';
  }

  @override
  String get yourFuelShare => 'Igiciro cy\'urugendo rwawe';

  @override
  String get shareNote =>
      'Ugabanuka iyo abandi bagenzi bifatanyije. Ntuzigera wishyura ibirenze ibi.';

  @override
  String payDriverDirectly(String name) {
    return 'Wishyura $name nyuma y\'urugendo.';
  }

  @override
  String tripFuelTotal(String amount) {
    return 'Ikiguzi cy\'urugendo rwose: $amount';
  }

  @override
  String get reserveSeat => 'Fata umwanya';

  @override
  String seatReserved(String pin) {
    return 'Umwanya wafashwe. PIN yawe ni $pin.';
  }

  @override
  String get alreadyJoinedNote =>
      'Wamaze kwifatanya n\'uru rugendo. Rureba mu Ngendo zanjye.';

  @override
  String get openYourTrips => 'Fungura ingendo zanjye';

  @override
  String get joinFull => 'Uru rugendo rwuzuye.';

  @override
  String get joinGone => 'Uru rugendo ntirukibonetse.';

  @override
  String get joinWomenOnly => 'Uru rugendo ni urw\'abagore gusa.';

  @override
  String get noTripsYet => 'Ntiwari wifatanya n\'urugendo.';

  @override
  String get upcomingTrips => 'Biri imbere';

  @override
  String get pastTrips => 'Byashize';

  @override
  String get boardingPin => 'PIN yo kwinjira';

  @override
  String get pinNote => 'Bwira umushoferi iyi PIN igihe winjiye.';

  @override
  String plateLine(String plate) {
    return 'Pulake $plate';
  }

  @override
  String get leaveRide => 'Va kuri uru rugendo';

  @override
  String get leaveRideQuestion => 'Uva kuri uru rugendo?';

  @override
  String get leaveRideBody => 'Umwanya wawe usubira ku bandi bagenzi.';

  @override
  String get keepSeat => 'Guma ku mwanya';

  @override
  String get rideLeft => 'Wavuye ku rugendo';

  @override
  String tripWaitingForDriver(String name) {
    return 'Dutegereje ko $name atangira urugendo';
  }

  @override
  String get tripCancelledByDriver => 'Uru rugendo rwahagaritswe.';

  @override
  String get tripYouLeft => 'Wavuye kuri uru rugendo.';

  @override
  String get changeSearch => 'Hindura';

  @override
  String get groupChat => 'Ikiganiro cy\'itsinda';

  @override
  String get chatEmpty =>
      'Nta butumwa buraza. Vuga aho uri butegerereze, cyangwa ubaze ikibazo.';

  @override
  String get chatHint => 'Ubutumwa';

  @override
  String get chatSend => 'Ohereza';

  @override
  String get chatDriverTag => 'Umushoferi';

  @override
  String get block => 'Hagarika';

  @override
  String get unblock => 'Kuraho guhagarika';

  @override
  String blockPerson(String name) {
    return 'Hagarika $name';
  }

  @override
  String reportOrBlock(String name) {
    return 'Tanga raporo cyangwa uhagarike $name';
  }

  @override
  String blockQuestion(String name) {
    return 'Guhagarika $name?';
  }

  @override
  String blockBody(String name) {
    return 'Ntimuzongera kubona ingendo z\'undi cyangwa kujya mu rugendo rumwe, kandi ntuzabona ubutumwa bwa $name. $name ntabimenyeshwa. Ushobora kubikuraho muri Umwirondoro.';
  }

  @override
  String personBlocked(String name) {
    return '$name yahagaritswe';
  }

  @override
  String blockSharedTitle(String name) {
    return 'Musangiye urugendo na $name';
  }

  @override
  String get blockSharedRider => 'Uru rugendo ruracyahari. Urashaka kuruvamo?';

  @override
  String get blockSharedDriver =>
      'Uru rugendo ruracyahari. Ushobora kuruhagarika mu ngendo zawe.';

  @override
  String get blockedPeople => 'Abo wahagaritse';

  @override
  String get chatBadWord =>
      'Ubutumwa ntibwoherejwe: burimo ijambo ritemewe. Hindura ubutumwa.';

  @override
  String get chatNotSent =>
      'Ubutumwa ntibwoherejwe. Reba murandasi wongere ugerageze.';

  @override
  String get chatNotMember =>
      'Abari muri uru rugendo bonyine ni bo basoma iki kiganiro.';

  @override
  String get peopleInRide => 'Abari muri uru rugendo';

  @override
  String reportPerson(String name) {
    return 'Tanga ikirego kuri $name';
  }

  @override
  String reportIntro(String name) {
    return 'Tubwire ibyabaye. $name ntazamenya uwatanze ikirego.';
  }

  @override
  String get reasonUnsafeDriving => 'Gutwara nabi';

  @override
  String get reasonHarassment => 'Guhohotera cyangwa gutera ubwoba';

  @override
  String get reasonInappropriateMessages => 'Ubutumwa budakwiye';

  @override
  String get reasonNoShow => 'Ntiyaje';

  @override
  String get reasonOther => 'Ikindi';

  @override
  String get reportDetails => 'Ibyabaye (si ngombwa)';

  @override
  String get sendReport => 'Ohereza ikirego';

  @override
  String get reportSent =>
      'Ikirego cyoherejwe. Murakoze, itsinda rya KAB rizakireba.';

  @override
  String get reportsTitle => 'Ibirego';

  @override
  String reportsWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ibirego $count bifunguye',
      one: 'Ikirego 1 gifunguye',
      zero: 'Nta kirego gifunguye',
    );
    return '$_temp0';
  }

  @override
  String get noOpenReports => 'Nta kirego gifunguye.';

  @override
  String reportLine(String reporter, String reported) {
    return '$reporter yareze $reported';
  }

  @override
  String get markResolved => 'Byakemutse';

  @override
  String suspendUser(String name) {
    return 'Hagarika $name';
  }

  @override
  String get suspendedPeople => 'Abahagaritswe';

  @override
  String get liftSuspension => 'Kuraho ihagarikwa';

  @override
  String liftSuspensionQuestion(String name) {
    return 'Gukuraho ihagarikwa rya $name?';
  }

  @override
  String liftSuspensionBody(String name) {
    return '$name azongera gukoresha KAB. Ingendo zahagaritswe ntizigaruka.';
  }

  @override
  String get userSuspended => 'Yahagaritswe';

  @override
  String suspendQuestion(String name) {
    return 'Uhagarika $name?';
  }

  @override
  String suspendBody(String name) {
    return '$name ntazashobora gutanga, kwifatanya cyangwa kwandika mu biganiro kugeza umuyobozi akuyeho ihagarikwa. Niba $name ari umushoferi, ingendo ze zizaza zirahagarikwa kandi abagenzi barabimenyeshwa.';
  }

  @override
  String get notificationsTitle => 'Amakuru mashya';

  @override
  String get noNotifications =>
      'Nta gishya. Hano uzabona igihe umuntu yinjiye cyangwa avuye mu rugendo rwawe, igihe igiciro cy\'urugendo rwawe cyagabanutse, cyangwa igihe urugendo ruhagaritswe.';

  @override
  String notifRiderJoined(String name) {
    return '$name yinjiye mu rugendo rwawe';
  }

  @override
  String notifRiderLeft(String name) {
    return '$name yavuye mu rugendo rwawe';
  }

  @override
  String notifShareDropped(String amount) {
    return 'Igiciro cy\'urugendo rwawe cyagabanutse kigera kuri $amount';
  }

  @override
  String get notifDriverApproved =>
      'Wemejwe nk\'umushoferi. Ubu ushobora gutanga ingendo.';

  @override
  String get notifDriverRejected =>
      'Ubusabe bwawe bwo kuba umushoferi bukeneye gukosorwa. Reba impamvu muri KAB.';

  @override
  String notifNewApplication(String name) {
    return '$name arasaba kuba umushoferi';
  }

  @override
  String get notifNewReport => 'Hari raporo nshya yo gusuzuma';

  @override
  String notifChatMessage(String name) {
    return '$name yanditse mu kiganiro cy\'urugendo';
  }

  @override
  String notifReminder(String time) {
    return 'Urugendo rwawe ruhaguruka saa $time';
  }

  @override
  String get notifOther => 'Ufite amakuru mashya kuri KAB';

  @override
  String get notifRideNotStarted =>
      'Urugendo rwawe rwahagaritswe kuko umushoferi atarutangiye';

  @override
  String get notifMyRideNotStarted =>
      'Urugendo rwawe rwahagaritswe kuko rutatangiye. Abagenzi bawe babimenyeshejwe.';

  @override
  String get notifTripNotEnded =>
      'Urugendo rwawe rwarangiye? Rufungure ukande Soza urugendo.';

  @override
  String get notifTripAutoEnded =>
      'KAB yasoje urugendo rwawe kuko rwari rugifunguye';

  @override
  String get notifRideCancelled => 'Umushoferi yahagaritse uru rugendo';

  @override
  String get notifNew => 'Gishya';

  @override
  String get gender => 'Igitsina';

  @override
  String get genderNote =>
      'Abagore bonyine ni bo bashobora gutanga cyangwa kujya mu ngendo z\'abagore gusa. Abandi ntibabona ibi.';

  @override
  String get genderFemale => 'Gore';

  @override
  String get genderMale => 'Gabo';

  @override
  String get genderNotSaid => 'Simbishaka kuvuga';

  @override
  String get genderSaved => 'Byabitswe';

  @override
  String get womenOnlySwitch => 'Abagore gusa';

  @override
  String get womenOnlySwitchNote =>
      'Abagenzi b\'abagore bonyine ni bo bashobora kubona no kujya muri uru rugendo.';

  @override
  String get notifTripStarted =>
      'Urugendo rwawe rwatangiye. Erekana PIN yawe ugeze mu modoka.';

  @override
  String notifTripEndedPay(String amount) {
    return 'Wageze. Igiciro cy\'urugendo rwawe ni $amount.';
  }

  @override
  String get notifTripEndedFree =>
      'Wageze. Nta kwishyura mu gihe cy\'igerageza.';

  @override
  String get tripOnBoard => 'Uri mu modoka';

  @override
  String tripStartedShowPin(String name) {
    return 'Urugendo rwatangiye. Erekana $name PIN yawe.';
  }

  @override
  String get freeDuringBeta =>
      'Ni ubuntu mu gihe cy\'igerageza: nta kwishyura.';

  @override
  String get tripNoShow => 'Ntiwagiye mu modoka. Nta kwishyura.';

  @override
  String tripPaid(String amount, String method) {
    return 'Wishyuye $amount · $method';
  }

  @override
  String tripPayNow(String name, String amount) {
    return 'Ishyura $name $amount ubwawe.';
  }

  @override
  String get payMomo => 'MoMo';

  @override
  String get payCash => 'Amafaranga mu ntoki';

  @override
  String get tripTitle => 'Urugendo rwawe';

  @override
  String get startTrip => 'Tangira urugendo';

  @override
  String get openTrip => 'Fungura urugendo';

  @override
  String startFrom(String time) {
    return 'Ushobora gutangira urugendo guhera saa $time.';
  }

  @override
  String get tripStageScheduled => 'Witeguye kugenda';

  @override
  String get tripStageInProgress => 'Mu nzira';

  @override
  String get tripStageCompleted => 'Urugendo rwarangiye';

  @override
  String get boardRider => 'Injiza';

  @override
  String get onBoard => 'Ari mu modoka';

  @override
  String get pinLocked => 'PIN yafunzwe';

  @override
  String get notBoarded => 'Ntiyaje';

  @override
  String boardTitle(String name) {
    return 'PIN ya $name';
  }

  @override
  String boardHint(String name) {
    return 'Saba $name PIN y\'imibare 4 iri mu ngendo ze.';
  }

  @override
  String get pinField => 'PIN';

  @override
  String wrongPin(String name) {
    return 'PIN si yo. Yigenzure na $name.';
  }

  @override
  String pinLockedNote(String name) {
    return 'PIN zitari zo zabaye nyinshi. $name ntashobora kwinjizwa muri uru rugendo.';
  }

  @override
  String get endTrip => 'Soza urugendo';

  @override
  String get endTripQuestion => 'Usoze urugendo?';

  @override
  String get endTripBody =>
      'Abagenzi batari mu modoka ntibaje kandi nta cyo bishyura.';

  @override
  String get keepDriving => 'Si ubu';

  @override
  String get tripEndedNote =>
      'Abagenzi bari mu modoka bakwishyura umugabane wabo ubwabo. Emeza buri bwishyu uko ubwakiriye.';

  @override
  String paidBy(String method) {
    return 'Yishyuye · $method';
  }

  @override
  String get markPaidMomo => 'Yishyuye kuri MoMo';

  @override
  String get markPaidCash => 'Yishyuye mu ntoki';

  @override
  String get inProgressChip => 'Biri gukorwa';

  @override
  String get endedChip => 'Byarangiye';

  @override
  String get canStartChip => 'Witeguye gutangira';

  @override
  String get noRidersOnTrip => 'Nta bagenzi bari kuri uru rugendo.';

  @override
  String get ratingNew => 'Mushya';

  @override
  String ratingAverage(String average, int count) {
    return '$average · $count';
  }

  @override
  String starsLabel(int count) {
    return 'Inyenyeri $count';
  }

  @override
  String ratePerson(String name) {
    return 'Ha amanota $name';
  }

  @override
  String get rateIntro =>
      'Urugendo rwagenze rute? Abandi babona impuzandengo gusa, ntibamenya uwatanze inyenyeri.';

  @override
  String get rateComment => 'Igitekerezo (si ngombwa, gisomwa na KAB gusa)';

  @override
  String get sendRating => 'Ohereza amanota';

  @override
  String get ratingSent => 'Murakoze. Amanota yanyu yabitswe.';

  @override
  String youRated(int count) {
    return 'Watanze inyenyeri $count';
  }

  @override
  String get sos => 'SOS';

  @override
  String get sosSemantics => 'SOS: hamagara 112 kandi umenyeshe KAB';

  @override
  String get sosTitle => 'Hamagara 112 kandi umenyeshe KAB?';

  @override
  String get sosBody =>
      'Itsinda rya KAB rihita ribona aho uri n’uru rugendo. Hanyuma telefone yawe ifungura guhamagara 112, nimero y’ubutabazi mu Rwanda.';

  @override
  String get sosCall => 'Hamagara 112';

  @override
  String get notNow => 'Ubu oya';

  @override
  String get sosSent => 'Itsinda rya KAB ryamenyeshejwe.';

  @override
  String get sosNotSent =>
      'KAB ntiyashoboye kumenyeshwa. Hamagara 112 niba utarabikora.';

  @override
  String get sosNote =>
      'SOS ihamagara 112 kandi ibwira itsinda rya KAB aho uri.';

  @override
  String get followTitle => 'Urugendo rwawe';

  @override
  String get followGone => 'Uru rugendo ntirukiri mu nzira.';

  @override
  String followWaiting(String name) {
    return 'Dutegereje ko telefone ya $name yerekana aho imodoka iri.';
  }

  @override
  String get followNotStarted => 'Uzabona imodoka hano urugendo nirutangira.';

  @override
  String followSeenAt(String time) {
    return 'Imodoka yabonetse saa $time';
  }

  @override
  String get followCar => 'Kurikira imodoka';

  @override
  String get shareTrip => 'Sangiza urugendo';

  @override
  String get shareTripNote =>
      'Umuryango cyangwa inshuti bashobora gukurikira imodoka bakoresheje link kugeza urugendo rurangiye.';

  @override
  String shareTripMessage(String link) {
    return 'Ndi mu rugendo rwa KAB. Rukurikire hano kugeza ngeze: $link';
  }

  @override
  String get carSharingOn =>
      'Abagenzi b’uru rugendo babona aho imodoka iri kugeza urangije urugendo. Siga iyi paji ifunguye.';

  @override
  String get carSharingOff =>
      'Fungura location ya KAB kugira ngo abagenzi babone imodoka.';

  @override
  String get sosAlertsTitle => 'Ubutabazi (SOS)';

  @override
  String sosWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'SOS $count',
      one: 'SOS 1',
    );
    return '$_temp0';
  }

  @override
  String sosFrom(String name, String time) {
    return 'SOS ya $name · $time';
  }

  @override
  String get sosNoPosition => 'Nta hantu habonetse.';

  @override
  String get openMap => 'Fungura ikarita';

  @override
  String get callBack => 'Hamagara';

  @override
  String notifSos(String name) {
    return '$name yakanze SOS';
  }

  @override
  String get leaveApplicationQuestion => 'Uvemo utohereje?';

  @override
  String get leaveApplicationBody =>
      'Ibyo wanditse n\'amafoto washyizeho birasibama.';

  @override
  String get keepEditing => 'Komeza wuzuze';

  @override
  String get discardApplication => 'Vamo';

  @override
  String get payoutTitle => 'Uko abagenzi bakwishyura';

  @override
  String get payoutIntro =>
      'Abagenzi mwagendanye ni bo bonyine babibona nyuma y\'urugendo, kugira ngo bakwishyure. Nta wundi ubibona.';

  @override
  String get payoutNone =>
      'Ongeraho nimero ya MoMo cyangwa konti ya banki, cyangwa wemere amafaranga mu ntoki, kugira ngo abagenzi bamenye uko bakwishyura.';

  @override
  String get payoutAcceptsCash => 'Nemera amafaranga mu ntoki';

  @override
  String get payoutAdd => 'Ongeraho konti';

  @override
  String get payBank => 'Banki';

  @override
  String get markPaidBank => 'Yishyuye kuri banki';

  @override
  String get payoutMomoNumber => 'Nimero ya MoMo';

  @override
  String get payoutBankName => 'Izina rya banki';

  @override
  String get payoutAccountName => 'Amazina ari kuri konti';

  @override
  String get payoutAccountNumber => 'Nimero ya konti';

  @override
  String get payoutMomoInvalid =>
      'Andika nimero ya telefoni yo mu Rwanda, nka 078 123 4567.';

  @override
  String get payoutBankInvalid =>
      'Andika nimero ya konti: inyuguti, imibare n\'akarongo gusa.';

  @override
  String get payoutNameInvalid => 'Andika amazina ari kuri konti.';

  @override
  String get payoutBankNameInvalid => 'Andika izina rya banki.';

  @override
  String get payoutRemove => 'Kuraho';

  @override
  String get payoutRemoveQuestion => 'Ukureho iyi konti?';

  @override
  String get payoutLimit => 'Ushobora kongeraho konti 5 gusa.';

  @override
  String get payoutDuplicate => 'Iyi konti isanzwe iri ku rutonde rwawe.';

  @override
  String tripPayWays(String name) {
    return 'Uburyo bwo kwishyura $name';
  }

  @override
  String get copyNumber => 'Koporora nimero';

  @override
  String get numberCopied => 'Nimero yakoporowe';

  @override
  String commissionOwed(String amount, String collectAt) {
    return 'Ufitiye KAB $amount. KAB izayakira nageza kuri $collectAt.';
  }

  @override
  String commissionBlocked(String amount) {
    return 'Ufitiye KAB $amount. Yishyure kugira ngo ushyireho ingendo nshya. Ingendo wamaze gushyiraho zirakomeza.';
  }

  @override
  String commissionExplain(int pct) {
    return 'KAB ihabwa $pct% by\'ibyo buri mugenzi winjiye mu modoka akwishyura.';
  }

  @override
  String notifCommissionDue(String amount) {
    return 'Ufitiye KAB $amount. Yishyure kugira ngo ukomeze gushyiraho ingendo.';
  }

  @override
  String get adminCommissionTitle => 'Ibyo abashoferi bafitiye KAB';

  @override
  String get adminCommissionNone => 'Nta mushoferi ufitiye KAB umwenda.';

  @override
  String adminCommissionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Abashoferi $count bafitiye KAB umwenda',
      one: 'Umushoferi 1 afitiye KAB umwenda',
    );
    return '$_temp0';
  }

  @override
  String get adminBlocked => 'Ntashobora gushyiraho ingendo';

  @override
  String get adminRecordPayment => 'Andika ubwishyu';

  @override
  String adminRecordPaymentFor(String name) {
    return 'Ubwishyu bwa $name';
  }

  @override
  String get adminAmount => 'Amafaranga (RWF)';

  @override
  String adminAmountInvalid(String max) {
    return 'Andika amafaranga hagati ya 1 na $max.';
  }

  @override
  String get adminPaymentRecorded => 'Ubwishyu bwanditswe';

  @override
  String get aboutTitle => 'Ibyerekeye KAB n\'ubufasha';

  @override
  String get aboutIntro =>
      'KAB ni ugusangira imodoka: abashoferi basangiza abandi imyanya irimo ubusa mu ngendo basanzwe bakora, kandi abari mu modoka bose bagasangira ikiguzi cy\'urugendo.';

  @override
  String get faqTitle => 'Ibibazo';

  @override
  String get faqCostQ => 'Igiciro cy\'urugendo kibarwa gute?';

  @override
  String get faqCostA =>
      'Bishingira ku ntera y\'urugendo, lisansi imodoka ikoresha n\'igiciro cya lisansi. Abari mu modoka bose barakisangira, n\'umushoferi, kandi amafaranga ashyirwa hasi, ku buryo abashoferi batunguka.';

  @override
  String get faqDropQ => 'Kuki igiciro cy\'urugendo rwanjye cyagabanutse?';

  @override
  String get faqDropA =>
      'Iyo abagenzi benshi bifatanyije, buri wese yishyura make. Ntikirenga icyo werekwe igihe wafataga umwanya.';

  @override
  String get faqPayQ => 'Nishyura nte?';

  @override
  String get faqPayA =>
      'Ishyura umushoferi ubwawe nyuma y\'urugendo, kuri MoMo, banki cyangwa mu ntoki, ukoresheje uburyo umushoferi yashyizeho. KAB ntifata amafaranga yawe. Mu gihe cy\'igerageza nta kwishyura.';

  @override
  String get faqPinQ => 'PIN yo kwinjira ni iki?';

  @override
  String get faqPinA =>
      'Yibwire umushoferi igihe winjiye mu modoka. Niba utinjiye, nta cyo wishyura.';

  @override
  String get faqEarnQ => 'KAB ibona amafaranga ite?';

  @override
  String faqEarnA(int pct) {
    return 'Abagenzi bakoresha KAB ku buntu. Abashoferi bafitiye KAB $pct% by\'ibyo abagenzi babishyura.';
  }

  @override
  String get faqEarnAGeneric =>
      'Abagenzi bakoresha KAB ku buntu. Abashoferi bafitiye KAB igice gito cy\'ibyo abagenzi babishyura.';

  @override
  String get faqPrivacyQ => 'Ni nde ubona nimero yanjye ya telefoni?';

  @override
  String get faqPrivacyA =>
      'Itsinda rya KAB gusa, kugira ngo rikugereho ku bijyanye n\'ingendo cyangwa umutekano. Abandi bagenzi n\'abashoferi ntibayibona: babona izina ryawe, ifoto n\'amanota. Konti z\'umushoferi zerekwa gusa abagenzi bagomba kwishyura urugendo.';

  @override
  String get helpTitle => 'Hari ikibazo?';

  @override
  String get helpBody =>
      'Ku kibazo cy\'umuntu cyangwa urugendo, fungura urugendo ukoreshe Tanga raporo. Mu kaga, koresha SOS: ihamagara 112 ikanamenyesha KAB.';

  @override
  String get licencesButton => 'Impushya z\'ikoranabuhanga rifunguye';

  @override
  String get prefNoSmoking => 'Nta kunywa itabi';

  @override
  String get prefPetsOk => 'Amatungo yemewe';

  @override
  String get prefQuiet => 'Urugendo rutuje';

  @override
  String get prefMusic => 'Umuziki';

  @override
  String get prefChildrenOk => 'Abana bemewe';

  @override
  String get prefLuggage => 'Umwanya w\'imizigo';

  @override
  String get ridePreferencesTitle => 'Ibyo ukunda mu rugendo';

  @override
  String get ridePreferencesNote =>
      'Abandi babibona ku mwirondoro wawe no ku ngendo zawe.';

  @override
  String get preferencesSaved => 'Ibyo ukunda byabitswe';

  @override
  String get aboutYou => 'Ibikwerekeyeho';

  @override
  String get aboutYouNote =>
      'Interuro imwe cyangwa ebyiri abandi babona ku mwirondoro wawe. Nta nimero za telefoni.';

  @override
  String get aboutSaved => 'Byabitswe';

  @override
  String get aboutPerson => 'Ibimwerekeyeho';

  @override
  String memberSince(String date) {
    return 'Kuri KAB kuva $date';
  }

  @override
  String personTrips(int driven, int ridden) {
    return 'Ingendo $driven yatwaye · $ridden yagiyemo';
  }

  @override
  String get personNotFound => 'Uyu mwirondoro ntuboneka.';

  @override
  String get errorCouldNotLoad =>
      'Ntibyashobotse gufunguka. Reba interineti wongere ugerageze.';

  @override
  String get monthsLong =>
      'Mutarama,Gashyantare,Werurwe,Mata,Gicurasi,Kamena,Nyakanga,Kanama,Nzeri,Ukwakira,Ugushyingo,Ukuboza';

  @override
  String get sortBestMatch => 'Bihuye cyane';

  @override
  String get sortEarliest => 'Bigiye mbere';

  @override
  String get sortLowestCost => 'Igiciro gito';

  @override
  String get sortBestRated => 'Umushoferi ufite amanota menshi';

  @override
  String get filters => 'Muyunguruzi';

  @override
  String filtersOn(int count) {
    return 'Muyunguruzi ($count)';
  }

  @override
  String get filterWomenOnly => 'Ingendo z\'abagore gusa';

  @override
  String get filterRating4 => 'Abashoferi bafite inyenyeri 4 kuzamura';

  @override
  String get noRidesMatchFilters => 'Nta rugendo ruhuye n\'ibyo wahisemo.';

  @override
  String get clearFilters => 'Kuraho muyunguruzi';

  @override
  String get showRides => 'Erekana ingendo';

  @override
  String get editSeries => 'Hindura';

  @override
  String get repeatOn => 'Bisubirwamo ku minsi';

  @override
  String get departureTimeLabel => 'Igihe cyo guhaguruka (isaha y\'i Kigali)';

  @override
  String get seriesEditNote =>
      'Ingendo zitarimo abagenzi zimukira ku minsi n\'isaha bishya. Ingendo abagenzi bamaze kwiyandikishamo zigumana isaha yazo.';

  @override
  String get seriesUpdated => 'Urugendo rusubirwamo rwabitswe';

  @override
  String seriesUpdatedKept(int count) {
    return 'Byabitswe. Ingendo $count abagenzi biyandikishijemo zigumana isaha yazo.';
  }

  @override
  String get seatsToReserve => 'Imyanya';

  @override
  String seatsEach(int seats, String amount) {
    return 'Ku myanya $seats · $amount buri umwe';
  }

  @override
  String get joinNotEnoughSeats =>
      'Nta myanya ingana ityo isigaye. Hitamo mike.';

  @override
  String riderWithSeats(String name, int seats) {
    return '$name · imyanya $seats';
  }

  @override
  String forSeats(int seats) {
    return 'Ku myanya $seats';
  }

  @override
  String get approveRidersSwitch => 'Nemeza buri mugenzi';

  @override
  String get approveRidersNote =>
      'Abagenzi bohereza ubusabe; wowe ukemera cyangwa ukanga. Bifunze: abagenzi bafata imyanya ako kanya.';

  @override
  String get requestSeat => 'Saba umwanya';

  @override
  String requestSent(String name) {
    return 'Ubusabe bwoherejwe. $name azabwemera cyangwa abwange.';
  }

  @override
  String approvesRidersNote(String name) {
    return '$name yemeza buri mugenzi. Ohereza ubusabe; uzahabwa PIN $name amaze kubwemera.';
  }

  @override
  String alreadyRequestedNote(String name) {
    return 'Wasabye kwinjira. Dutegereje $name.';
  }

  @override
  String get yourRequests => 'Ubusabe';

  @override
  String requestWaiting(String name) {
    return 'Dutegereje ko $name abyemera';
  }

  @override
  String requestDeclinedNote(String name) {
    return '$name ntashobora kugutwara kuri uru rugendo.';
  }

  @override
  String get requestClosedNote => 'Uru rugendo ntirukiboneka.';

  @override
  String requestAtMost(String amount) {
    return 'Igiciro cy\'urugendo: ntikirenga $amount';
  }

  @override
  String requestAtMostSeats(String amount, int seats) {
    return 'Igiciro cy\'urugendo: ntikirenga $amount ku myanya $seats';
  }

  @override
  String get withdrawRequest => 'Kuraho ubusabe';

  @override
  String get requestWithdrawn => 'Ubusabe bwavanyweho';

  @override
  String requestsWaiting(int count) {
    return 'Ubusabe $count';
  }

  @override
  String get askingToJoin => 'Abasaba kwinjira';

  @override
  String get acceptRequest => 'Emera';

  @override
  String get declineRequest => 'Anga';

  @override
  String requestAcceptedNote(String name) {
    return '$name ashobora kwinjira. Arabona PIN mu Ngendo zanjye.';
  }

  @override
  String requestDeclinedDone(String name) {
    return '$name aramenyeshwa ko udashobora kumutwara.';
  }

  @override
  String get requestNoSeats => 'Nta myanya ihagije isigaye kuri ubu busabe.';

  @override
  String notifRideRequested(String name) {
    return '$name arasaba kwinjira mu rugendo rwawe';
  }

  @override
  String get notifRequestAccepted =>
      'Ubusabe bwawe bwemewe. PIN yawe iri mu Ngendo zanjye.';

  @override
  String get notifRequestDeclined =>
      'Umushoferi ntashobora kugutwara kuri uru rugendo.';

  @override
  String get emailTitle => 'Email yawe ni iyihe?';

  @override
  String get emailSubtitle =>
      'Turakoherereza kode y\'imibare 6 kuri email. Nta ijambo ry\'ibanga rikenewe.';

  @override
  String get useEmailInstead => 'Koresha email';

  @override
  String get usePhoneInstead => 'Koresha nimero ya telefoni';

  @override
  String get changeEmail => 'Hindura email';

  @override
  String get errorEmailInvalid => 'Iyi email ntisa neza.';

  @override
  String get errorContactTaken =>
      'Ibi bisanzwe bikoreshwa na konti indi ya KAB.';

  @override
  String get contactAdded => 'Byongeweho. Ubu ushobora no kubikoresha winjira.';

  @override
  String get signInMethods => 'Kwinjira';

  @override
  String get signInMethodsNote =>
      'Kimwe muri ibi gifungura iyi konti. Abandi ntibabibona.';

  @override
  String get noPhoneYet => 'Nta nimero ya telefoni';

  @override
  String get noEmailYet => 'Nta email';

  @override
  String get addContact => 'Ongeraho';

  @override
  String get addPhoneTitle => 'Ongeraho nimero ya telefoni';

  @override
  String get addEmailTitle => 'Ongeraho email';

  @override
  String get driverNeedsPhone =>
      'Abashoferi bakenera nimero ya telefoni kuri konti: KAB iyikoresha ikuvugisha ku byangombwa no ku bwishyu. Abandi ntibayibona.';

  @override
  String get introShareTitle => 'Musangire ikiguzi cy\'urugendo';

  @override
  String get introShareText =>
      'Abashoferi batanga imyanya irimo ubusa mu modoka zabo ku ngendo basanzwe bakora. Abari mu modoka bose basangira ikiguzi cy\'urugendo, kandi umushoferi ntabona inyungu.';

  @override
  String get introPinTitle => 'PIN yawe yo kwinjira';

  @override
  String get introPinText =>
      'Iyo ufashe umwanya, uhabwa PIN y\'imibare 4. Uyibwira umushoferi winjira, kugira ngo hinjire abagomba kwinjira gusa.';

  @override
  String get introPayTitle => 'Wishyura umushoferi ubwawe';

  @override
  String get introPayText =>
      'Urugendo rurangiye, wishyura umugabane wawe umushoferi ukoresheje MoMo, banki cyangwa amafaranga mu ntoki. Abagenzi bakoresha KAB ku buntu.';

  @override
  String get introNext => 'Komeza';

  @override
  String get introStart => 'Tangira';

  @override
  String get introSkip => 'Simbuka';

  @override
  String get walletTitle => 'Ikofi';

  @override
  String get walletNote =>
      'KAB ntibika amafaranga yawe: abagenzi bishyura umushoferi ubwabo. Ibi ni ibyo ingendo zawe zanditse.';

  @override
  String get walletOweNow => 'Ugomba kwishyura ubu';

  @override
  String get walletPaidThisMonth => 'Ibyo wishyuye uku kwezi';

  @override
  String get walletHowToPay => 'Uko wishyura: fungura Ingendo zanjye';

  @override
  String get walletPayments => 'Ibyo wishyuye';

  @override
  String get walletNoPayments =>
      'Nta giciro cy\'urugendo kiraba. Ingendo mu gihe cy\'igerageza ni ubuntu.';

  @override
  String walletToPay(String name) {
    return 'Ugomba kwishyura $name';
  }

  @override
  String get walletAsDriver => 'Nk\'umushoferi';

  @override
  String get walletReceivedThisMonth => 'Ibyo abagenzi bakwishyuye uku kwezi';

  @override
  String get walletStillDue => 'Ibyo abagenzi bakikurimo';

  @override
  String get walletOweKab => 'Urimo KAB';

  @override
  String get walletTrips => 'Ingendo zawe zirimo abagenzi';

  @override
  String get walletNoTrips =>
      'Nta rugendo rurangiye rurimo abagenzi kugeza ubu.';

  @override
  String walletTripLine(int seats, String received, String commission) {
    return 'Abagenzi $seats · byishyuwe $received · KAB $commission';
  }

  @override
  String get walletPaidToKab => 'Ibyo wishyuye KAB';

  @override
  String get payWithMomo => 'Ishyura na MoMo';

  @override
  String momoCodeCopied(String code) {
    return 'Kode ya MoMo yakoporowe: $code. Fungura Telefoni, uyishyiremo maze uhamagare.';
  }

  @override
  String get iPaid => 'Narishyuye';

  @override
  String get iPaidChange => 'Hindura uko nishyuye';

  @override
  String get iPaidHow => 'Wishyuye ute?';

  @override
  String iPaidSent(String name) {
    return '$name yamenyeshejwe. Arabyemeza namara kubona amafaranga.';
  }

  @override
  String iPaidWaiting(String method, String name) {
    return 'Wavuze ko wishyuye ukoresheje $method. Dutegereje ko $name abyemeza.';
  }

  @override
  String riderSaysPaid(String name, String method) {
    return '$name avuga ko yishyuye ukoresheje $method. Reba, hanyuma wemeze hasi.';
  }

  @override
  String notifRiderPaid(String name, String amount) {
    return '$name avuga ko yakwishyuye $amount';
  }

  @override
  String get recentSearches => 'Ibiheruka';

  @override
  String get savePlaceTitle => 'Bika aha hantu';

  @override
  String get placeHome => 'Mu rugo';

  @override
  String get placeWork => 'Ku kazi';

  @override
  String get placeOther => 'Ahandi';

  @override
  String placeSaved(String name) {
    return 'Byabitswe nka $name';
  }

  @override
  String get placesFull =>
      'Ushobora kubika ahantu 10 gusa. Banza ukureho hamwe.';

  @override
  String get removePlace => 'Kuraho';

  @override
  String get findTripAgain => 'Shaka uru rugendo nanone';

  @override
  String get alertNoneYet =>
      'Nta rugendo ruraboneka icyo gihe. KAB irakubwira umushoferi narushyiraho.';

  @override
  String get alertNoneSuit =>
      'Nta na rumwe rukunogeye? KAB irakubwira umushoferi nashyiraho urundi.';

  @override
  String get alertCreate => 'Mbwira nihaboneka urugendo';

  @override
  String get alertCreated =>
      'Byakozwe. Uzajya ubimenyeshwa mu minsi 30 iri imbere.';

  @override
  String get alertsFull =>
      'Ushobora kugira ibyibutsa 5 gusa. Banza ukureho kimwe.';

  @override
  String get alertsTitle => 'Ibyibutsa by\'ingendo';

  @override
  String alertAround(String time) {
    return 'Ahagana $time, umunsi uwo ari wo wose';
  }

  @override
  String notifRideAlert(String name, String amount) {
    return '$name yashyizeho urugendo ku nzira yawe ($amount buri wese)';
  }

  @override
  String get alertOn =>
      'KAB izakubwira umushoferi nashyiraho urugendo kuri iyi nzira.';

  @override
  String get deleteAccountButton => 'Siba konti yanjye';

  @override
  String get deleteAccountTitle => 'Gusiba konti yawe?';

  @override
  String get deleteAccountBody =>
      'Ntibishobora gusubizwaho.\n\nBirasibwa: izina ryawe, ifoto, Ibyawe, ibyo ukunda mu rugendo, nimero ya telefoni na imeri, konti zo kwishyurirwaho, impapuro z\'umushoferi, ahantu wabitse, ibyibutsa, ubutumwa mu biganiro n\'ibitekerezo ku manota. Ingendo zawe zitaraba ziraseswa.\n\nBibikwa nta zina ryawe, kuko abandi babikeneye: ingendo zashize n\'amafaranga yazo, ibyo umushoferi arimo KAB, amanota y\'inyenyeri, na raporo z\'umutekano.\n\nUshobora kongera kwiyandikisha nyuma ukoresheje telefoni cyangwa imeri imwe, nka konti nshya.';

  @override
  String get deleteAccountConfirm => 'Siba konti yanjye';

  @override
  String get accountDeleted => 'Konti yawe yasibwe.';

  @override
  String get deleteAccountDuringTrip =>
      'Banza urangize urugendo, hanyuma usibe konti yawe.';

  @override
  String get privacyPolicy => 'Politiki y\'ibanga';

  @override
  String get termsOfUse => 'Amabwiriza y\'ikoreshwa';

  @override
  String get agreeToTerms =>
      'Ukomeje, uba wemeye amabwiriza y\'ikoreshwa na politiki y\'ibanga bya KAB.';

  @override
  String get legalEnglishOnly =>
      'Iyi nyandiko iri mu Cyongereza ubu. Iy\'Ikinyarwanda iri hafi.';

  @override
  String get driverPhoneSection => 'Nimero yawe ya telefoni';

  @override
  String get driverPhoneLabel => 'Nimero ya telefoni';

  @override
  String get driverPhoneCallNote =>
      'KAB izaguhamagara kuri iyi nimero kugira ngo iyigenzure mbere yo kukwemeza. Abagenzi ntibayibona.';

  @override
  String get phoneMobileInvalid =>
      'Andika nimero ya telefoni yo mu Rwanda, urugero 078 123 4567';

  @override
  String get adminPhoneToCall => 'Telefoni yo kugenzura';

  @override
  String get adminCall => 'Hamagara';

  @override
  String get adminPhoneCheckButton => 'Nahamagaye kandi iyi nimero ni yo';

  @override
  String get adminPhoneChecked => 'Telefoni yagenzuwe hamagawe';

  @override
  String get adminPhoneBySms => 'Telefoni yemejwe na SMS';

  @override
  String get adminCallFirst =>
      'Hamagara umushoferi ugenzure nimero ye mbere yo kumwemeza.';

  @override
  String get welcomePhoneSubtitle =>
      'Hasigaye ikintu kimwe: buri konti ya KAB ikeneye nimero ya telefoni.';

  @override
  String get contactPhoneNote =>
      'Ibonwa n\'itsinda rya KAB gusa, kugira ngo rikugereho ku bijyanye n\'ingendo cyangwa umutekano. Abandi bagenzi n\'abashoferi ntibayibona.';

  @override
  String get signInEmailNote =>
      'Email yawe ni yo ifungura iyi konti. Abandi ntibayibona.';

  @override
  String callPerson(String name, String phone) {
    return 'Hamagara $name: $phone';
  }

  @override
  String get change => 'Hindura';

  @override
  String get crashReportsTitle => 'Ohereza raporo z\'amakosa';

  @override
  String get crashReportsNote =>
      'Bimenyesha itsinda rya KAB iyo porogaramu igize ikibazo, kugira ngo rigikosore. Izina ryawe, telefone, imeyili n\'aho uherereye ntibishyirwamo.';

  @override
  String get adminSettingsTitle => 'Igenamiterere';

  @override
  String get adminSettingsNote =>
      'Ibiciro by\'esansi, komisiyo, amagambo yo mu kiganiro';

  @override
  String get settingFuelPrices => 'Ibiciro by\'esansi na mazutu';

  @override
  String get settingFuelNote =>
      'Igiciro gishya gikoreshwa ku ngendo nshya. Ingendo zamaze gushyirwaho zigumana igiciro cyazo.';

  @override
  String pricePerLitre(String price) {
    return '$price kuri litiro';
  }

  @override
  String get settingCommission => 'Komisiyo';

  @override
  String get settingCommissionNote =>
      'Ijanisha rishya rikoreshwa ku ngendo zirangira nyuma y\'impinduka.';

  @override
  String get settingCommissionPct =>
      'Umugabane wa KAB ku byo abagenzi bishyura';

  @override
  String get settingCollectAt => 'Umushoferi agomba kwishyura iyo agejeje kuri';

  @override
  String get settingChat => 'Ikiganiro';

  @override
  String get wordsTitle => 'Amagambo atemewe mu kiganiro';

  @override
  String get settingFixed => 'Ibidahindurirwa hano';

  @override
  String get settingFixedNote =>
      'Ingendo zishyurwa zikeneye kubanza kwemezwa na RURA.';

  @override
  String get settingPaidRides => 'Ingendo zishyurwa';

  @override
  String get settingPhoneCheck => 'Kugenzura telefone y\'umushoferi';

  @override
  String get settingOn => 'Birakora';

  @override
  String get settingOff => 'Ntibikora (igerageza ry\'ubuntu)';

  @override
  String get settingBySms => 'Kode ya SMS';

  @override
  String get settingByCall => 'Umuyobozi arahamagara';

  @override
  String get settingHistory => 'Impinduka ziheruka';

  @override
  String get settingHistoryNone => 'Nta mpinduka zirabaho.';

  @override
  String settingNow(String value) {
    return 'Ubu: $value';
  }

  @override
  String get settingNewValue => 'Agaciro gashya';

  @override
  String get settingTermsNote =>
      'Amategeko yo gukoresha KAB abwira abashoferi ibi. Yahindure kandi ubimenyeshe abashoferi mbere yo kubihindura.';

  @override
  String settingRange(String min, String max) {
    return 'Andika agaciro kari hagati ya $min na $max.';
  }

  @override
  String settingConfirm(String from, String to) {
    return 'Guhindura uvuye kuri $from ukagera kuri $to?';
  }

  @override
  String get settingSaved => 'Byabitswe';

  @override
  String get settingChangedMeanwhile =>
      'Hari undi wabihinduye hagati aho. Reba agaciro gashya wongere ugerageze.';

  @override
  String historyWordAdded(String word) {
    return 'Ijambo ryongeweho: $word';
  }

  @override
  String historyWordRemoved(String word) {
    return 'Ijambo ryakuweho: $word';
  }

  @override
  String get historyOutsideApp => 'Hanze ya porogaramu';

  @override
  String get wordsNote =>
      'Ubutumwa burimo rimwe muri aya magambo ntibwoherezwa. Hagenzurwa ijambo ryuzuye gusa, rimwe rimwe.';

  @override
  String get wordNew => 'Ijambo rishya';

  @override
  String get wordAdd => 'Ongeraho ijambo';

  @override
  String get wordInvalid =>
      'Andika ijambo rimwe ry\'inyuguti 2 kugeza kuri 40.';

  @override
  String wordAdded(String word) {
    return 'Ryongeweho: $word';
  }

  @override
  String get wordAlready => 'Iri jambo risanzwe ku rutonde';

  @override
  String get wordRemove => 'Kuraho';

  @override
  String wordRemoved(String word) {
    return 'Ryakuweho: $word';
  }

  @override
  String wordRemoveAsk(String word) {
    return 'Gukura \"$word\" ku rutonde?';
  }
}
