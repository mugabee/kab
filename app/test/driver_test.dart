import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/driver/become_driver_screen.dart';
import 'package:kab/features/driver/driver_repository.dart';
import 'package:kab/features/driver/plate.dart';

import 'fakes.dart';

/// A real 1x1 pixel PNG, so Flutter can show it like a photo.
final _tinyPng = Uint8List.fromList([
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

const _application = DriverApplication(
  status: DriverStatus.rejected,
  licenceNumber: 'RW-123456',
  rejectionReason: 'The licence photo is blurry',
  idDocumentPath: 'user-1/national_id.jpg',
  licenceDocPath: 'user-1/licence.jpg',
  vehicle: Vehicle(
    plate: 'RAB123C',
    makeModel: 'Toyota Corolla',
    colour: 'White',
    passengerSeats: 4,
    registrationDocPath: 'user-1/registration.jpg',
  ),
);

void main() {
  group('plates', () {
    test(
      'are tidied to capitals without spaces',
      () => expect(normalizePlate('rab 123-c'), 'RAB123C'),
    );
    test(
      'are shown with spaces',
      () => expect(formatPlate('RAB123C'), 'RAB 123 C'),
    );
    test('accept common Rwandan formats', () {
      expect(isValidPlate('RAB 123 C'), isTrue);
      expect(isValidPlate('GR 123 A'), isTrue);
    });
    test('refuse nonsense', () {
      expect(isValidPlate('AB'), isFalse);
      expect(isValidPlate('ABCDEF'), isFalse); // no digits
      expect(isValidPlate('1234567'), isFalse); // no letters
    });
  });

  late FakeDriverRepository driver;
  // False for someone who signed up by email and has no phone on their account.
  var hasAccountPhone = true;
  setUp(() => hasAccountPhone = true);

  Widget app() => ProviderScope(
    overrides: [
      ...fakeServer(
        hasAccountPhone
            ? FakeAuthRepository(signedIn: true)
            : FakeAuthRepository(signedIn: true, phone: null, email: 'eve@example.com'),
        FakeProfileRepository(firstName: 'Eve'),
        driver: driver,
      ),
      // Picking a photo returns a tiny pretend picture.
      documentPickerProvider.overrideWithValue((_) async => _tinyPng),
    ],
    child: const KabApp(),
  );

  Future<void> openForm(WidgetTester tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('driver-card-button')));
    await tester.pumpAndSettle();
  }

  /// The form is taller than the test screen: scroll until [key] is built and visible.
  Future<void> scrollTo(WidgetTester tester, String key) async {
    final list = find
        .descendant(
          of: find.byKey(const Key('apply-form')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.drag(list, const Offset(0, 10000)); // back to the top first
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(Key(key)), 200, scrollable: list);
    // Bring it to the middle, so it isn't behind the button pinned at the bottom.
    await Scrollable.ensureVisible(tester.element(find.byKey(Key(key))), alignment: 0.5);
    await tester.pumpAndSettle();
  }

  Future<void> tapSend(WidgetTester tester) async {
    await scrollTo(tester, 'send-application-button');
    await tester.ensureVisible(
      find.byKey(const Key('send-application-button')),
    ); // fully on screen
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('send-application-button')));
    await tester.pumpAndSettle();
  }

  String fieldText(WidgetTester tester, String key) =>
      tester.widget<TextField>(find.byKey(Key(key))).controller!.text;

  testWidgets('someone who never applied sees "Become a driver"', (
    tester,
  ) async {
    driver = FakeDriverRepository();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('driver-card-none')), findsOneWidget);
    expect(find.text('Become a driver'), findsOneWidget);
  });

  testWidgets('an empty form shows what is missing and sends nothing', (
    tester,
  ) async {
    driver = FakeDriverRepository();
    await openForm(tester);
    await tapSend(tester);
    expect(find.text('Please fill this in.'), findsWidgets);
    expect(
      find.text('Please add this photo.'),
      findsWidgets,
    ); // some may be scrolled off screen
    expect(driver.lastSubmit, isNull);
  });

  testWidgets('a full application is sent and shows as pending', (
    tester,
  ) async {
    driver = FakeDriverRepository();
    await openForm(tester);

    await tester.enterText(find.byKey(const Key('licence-field')), 'RW-123456');
    for (final doc in ['doc-nationalId', 'doc-licence']) {
      await tester.tap(find.byKey(Key(doc)));
      await tester.pumpAndSettle();
    }
    await scrollTo(tester, 'plate-field');
    await tester.enterText(find.byKey(const Key('plate-field')), 'rab 123 c');
    await scrollTo(tester, 'colour-field');
    await tester.enterText(
      find.byKey(const Key('make-model-field')),
      'Toyota Corolla',
    );
    await tester.enterText(find.byKey(const Key('colour-field')), 'White');
    await scrollTo(tester, 'seats-plus');
    await tester.tap(find.byKey(const Key('seats-plus'))); // 4 -> 5
    await tester.pumpAndSettle();
    await scrollTo(tester, 'doc-registration');
    await tester.tap(find.byKey(const Key('doc-registration')));
    await tester.pumpAndSettle();
    await scrollTo(tester, 'litres-field');
    await tester.tap(find.text('Diesel'));
    await tester.enterText(find.byKey(const Key('litres-field')), '7.5');
    await tester.pumpAndSettle();
    await tapSend(tester);

    expect(driver.uploaded, DriverDocument.values);
    expect(driver.lastSubmit!.fuel.type.name, 'diesel');
    expect(driver.lastSubmit!.fuel.litresPer100km, 7.5);
    expect(driver.lastSubmit!.plate, 'RAB123C');
    expect(driver.lastSubmit!.passengerSeats, 5);
    expect(find.byKey(const Key('driver-card-pending')), findsOneWidget);
    expect(find.text('Application sent'), findsOneWidget);
  });

  testWidgets('Back on an untouched form leaves straight away', (tester) async {
    driver = FakeDriverRepository();
    await openForm(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('driver-card-none')), findsOneWidget);
  });

  testWidgets('Back after filling in asks first, so the work is not lost by mistake', (
    tester,
  ) async {
    driver = FakeDriverRepository();
    await openForm(tester);
    await tester.enterText(find.byKey(const Key('licence-field')), 'RW-123456');
    await tester.tap(find.byKey(const Key('doc-nationalId')));
    await tester.pumpAndSettle();

    // "Keep editing" stays on the form with everything still there.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Leave without sending?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('keep-editing')));
    await tester.pumpAndSettle();
    expect(fieldText(tester, 'licence-field'), 'RW-123456');

    // The phone's own Back button asks too; "Leave" leaves.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('discard-application')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('driver-card-none')), findsOneWidget);
    expect(driver.lastSubmit, isNull);
  });

  testWidgets('a plate that is already registered shows a clear message', (
    tester,
  ) async {
    driver = FakeDriverRepository(application: _application)..plateTaken = true;
    await openForm(tester);
    await tapSend(tester);
    expect(
      find.text('This plate is already registered with KAB.'),
      findsOneWidget,
    );
  });

  testWidgets('a rejected driver sees the reason and can fix the form', (
    tester,
  ) async {
    driver = FakeDriverRepository(application: _application);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Reason: The licence photo is blurry'), findsOneWidget);

    await tester.tap(find.text('Fix and send again'));
    await tester.pumpAndSettle();
    // The form starts filled in with what was sent before.
    expect(fieldText(tester, 'licence-field'), 'RW-123456');
    await scrollTo(tester, 'plate-field');
    expect(fieldText(tester, 'plate-field'), 'RAB 123 C');
    await scrollTo(tester, 'licence-field');

    // Replace only the licence photo, then send again.
    await scrollTo(tester, 'doc-licence');
    await tester.tap(find.byKey(const Key('doc-licence')));
    await tester.pumpAndSettle();
    await tapSend(tester);
    expect(driver.uploaded, [DriverDocument.licence]);
    expect(driver.lastSubmit!.documentPaths.length, 3);
    expect(find.byKey(const Key('driver-card-pending')), findsOneWidget);
  });

  testWidgets('an approved driver sees that they are a driver', (tester) async {
    driver = FakeDriverRepository(
      application: const DriverApplication(
        status: DriverStatus.approved,
        licenceNumber: 'RW-1',
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('You are a KAB driver'), findsOneWidget);
    // Approved drivers get the "Post a ride" button.
    expect(find.widgetWithText(FilledButton, 'Post a ride'), findsOneWidget);
  });

  group('while an admin calls drivers to check their phone (no SMS)', () {
    test('typed numbers become +2507xxxxxxxx', () {
      expect(rwandanMobile('0788 123 456'), '+250788123456');
      expect(rwandanMobile('788123456'), '+250788123456');
      expect(rwandanMobile('+250 788 123 456'), '+250788123456');
      expect(rwandanMobile('0255 123 456'), isNull, reason: 'not a mobile');
      expect(rwandanMobile('078812345'), isNull, reason: 'too short');
    });

    testWidgets('a driver without a phone types a number for KAB to call', (tester) async {
      hasAccountPhone = false;
      driver = FakeDriverRepository()..phoneByCall = true;
      await openForm(tester);
      expect(find.byKey(const Key('driver-needs-phone')), findsNothing);
      expect(find.byKey(const Key('driver-phone-field')), findsOneWidget);
      expect(find.textContaining('KAB will call you on this number'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('driver-phone-field')), '0255 123');
      await tapSend(tester);
      await scrollTo(tester, 'driver-phone-field');
      expect(find.text('Enter a Rwandan mobile number, for example 078 123 4567'), findsOneWidget);
      expect(driver.lastSubmit, isNull);

      await tester.enterText(find.byKey(const Key('driver-phone-field')), '0788 123 456');
      await tester.enterText(find.byKey(const Key('licence-field')), 'RW-123456');
      for (final doc in ['doc-nationalId', 'doc-licence']) {
        await scrollTo(tester, doc);
        await tester.tap(find.byKey(Key(doc)));
        await tester.pumpAndSettle();
      }
      await scrollTo(tester, 'plate-field');
      await tester.enterText(find.byKey(const Key('plate-field')), 'rab 123 c');
      await scrollTo(tester, 'colour-field');
      await tester.enterText(find.byKey(const Key('make-model-field')), 'Toyota Corolla');
      await tester.enterText(find.byKey(const Key('colour-field')), 'White');
      await scrollTo(tester, 'doc-registration');
      await tester.tap(find.byKey(const Key('doc-registration')));
      await tester.pumpAndSettle();
      await tapSend(tester);

      expect(driver.lastSubmit!.contactPhone, '+250788123456');
      expect(find.byKey(const Key('driver-card-pending')), findsOneWidget);
    });

    testWidgets('the number from the profile is already filled in', (tester) async {
      hasAccountPhone = false;
      driver = FakeDriverRepository()..phoneByCall = true;
      await openForm(tester);
      final field = tester.widget<TextField>(find.byKey(const Key('driver-phone-field')));
      expect(field.controller!.text, '0780000002');
    });

    testWidgets('with SMS codes on, a driver without a phone must add one first', (tester) async {
      hasAccountPhone = false;
      driver = FakeDriverRepository(); // phoneByCall false: SMS
      await openForm(tester);
      expect(find.byKey(const Key('driver-needs-phone')), findsOneWidget);
      expect(find.byKey(const Key('driver-phone-field')), findsNothing);
    });

    testWidgets('a driver whose phone was confirmed by SMS is not asked for a number', (tester) async {
      driver = FakeDriverRepository()..phoneByCall = true;
      await openForm(tester);
      expect(find.byKey(const Key('driver-phone-field')), findsNothing);
      expect(find.byKey(const Key('apply-form')), findsOneWidget);
    });
  });
}
