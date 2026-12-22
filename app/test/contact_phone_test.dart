import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/safety/safety_repository.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

/// Everyone gives a phone number; while SMS codes are off, sign-in is by email only.
void main() {
  late FakeAuthRepository auth;
  late FakeProfileRepository profile;
  late FakeSafetyRepository safety;
  late FakePhoneActions phone;

  setUp(() {
    // An account made with an email, on a server where SMS codes are off.
    auth = FakeAuthRepository(signedIn: true, phone: null, email: 'aline@example.com')..smsOn = false;
    profile = FakeProfileRepository(contactPhone: null);
    safety = FakeSafetyRepository();
    phone = FakePhoneActions();
  });

  Future<ProviderContainer> open(WidgetTester tester) async {
    final container = ProviderContainer(overrides: fakeServer(auth, profile, safety: safety, phone: phone));
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  const badNumber = 'Enter a Rwandan mobile number, for example 078 123 4567';

  testWidgets('a new user gives a name and a phone number before Home', (tester) async {
    await open(tester);
    await tester.enterText(find.byKey(const Key('first-name-field')), 'Aline');
    await tap(tester, 'welcome-continue-button');
    expect(find.text('Please fill this in.'), findsOneWidget);
    expect(profile.firstName, isNull, reason: 'nothing is saved until both are right');

    await tester.enterText(find.byKey(const Key('welcome-phone-field')), '0252 123 456');
    await tap(tester, 'welcome-continue-button');
    expect(find.text(badNumber), findsOneWidget);

    await tester.enterText(find.byKey(const Key('welcome-phone-field')), '0788 123 456');
    await tap(tester, 'welcome-continue-button');
    expect(profile.contactPhone, '+250788123456');
    expect(find.text('Hello, Aline'), findsOneWidget);
  });

  testWidgets('an existing user without a number is asked for it once, and only for it', (tester) async {
    profile = FakeProfileRepository(firstName: 'Aline', contactPhone: null);
    await open(tester);
    expect(find.byKey(const Key('first-name-field')), findsNothing);
    await tester.enterText(find.byKey(const Key('welcome-phone-field')), '788123456');
    await tap(tester, 'welcome-continue-button');
    expect(profile.contactPhone, '+250788123456');
    expect(profile.firstName, 'Aline');
    expect(find.text('Hello, Aline'), findsOneWidget);
  });

  testWidgets('someone who signed in with a phone finds it filled in', (tester) async {
    auth = FakeAuthRepository(signedIn: true);
    await open(tester);
    final field = find.descendant(
        of: find.byKey(const Key('welcome-phone-field')), matching: find.byType(TextField));
    expect(tester.widget<TextField>(field).controller!.text, '0780000002');
  });

  testWidgets('while SMS is off, sign-in offers only email', (tester) async {
    auth = FakeAuthRepository()..smsOn = false;
    await open(tester);
    expect(find.byKey(const Key('email-field')), findsOneWidget);
    expect(find.byKey(const Key('phone-field')), findsNothing);
    expect(find.byKey(const Key('use-phone-button')), findsNothing);
  });

  testWidgets('with SMS on, sign-in starts with the phone and offers email', (tester) async {
    auth = FakeAuthRepository();
    await open(tester);
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
    expect(find.byKey(const Key('use-email-button')), findsOneWidget);
  });

  testWidgets('the profile shows the number and changes it', (tester) async {
    profile = FakeProfileRepository(firstName: 'Aline', contactPhone: '+250788123456');
    final container = await open(tester);
    container.read(routerProvider).push('/profile');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('account-email')), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('+250 788 123 456'), findsOneWidget);
    expect(find.byKey(const Key('add-phone')), findsNothing, reason: 'adding a sign-in phone needs SMS');

    await tap(tester, 'change-contact-phone');
    await tester.enterText(find.byKey(const Key('contact-phone-field')), '0733');
    await tap(tester, 'save-contact-phone');
    expect(find.text(badNumber), findsOneWidget);
    expect(profile.contactPhone, '+250788123456');

    await tester.enterText(find.byKey(const Key('contact-phone-field')), '0733 000 111');
    await tap(tester, 'save-contact-phone');
    expect(profile.contactPhone, '+250733000111');
    expect(find.text('+250 733 000 111'), findsOneWidget);
  });

  testWidgets('an admin can call both people of a report; a missing number has no button', (tester) async {
    profile = FakeProfileRepository(firstName: 'Admin', isAdmin: true);
    OpenReport report(String id, {String? reported}) => OpenReport(
          id: id,
          reason: ReportReason.noShow,
          createdAt: DateTime.now().toUtc(),
          reporterFirstName: 'Aline',
          reportedId: 'driver-1',
          reportedFirstName: 'Jean',
          reportedSuspended: false,
          reporterPhone: '+250788123456',
          reportedPhone: reported,
        );
    safety.open.addAll([report('a', reported: '+250733000111'), report('b')]);
    final container = await open(tester);
    container.read(routerProvider).push('/admin/reports');
    await tester.pumpAndSettle();
    expect(find.text('Call Jean: +250 733 000 111'), findsOneWidget);
    expect(find.byKey(const Key('call-reported-b')), findsNothing);
    await tap(tester, 'call-reporter-a');
    await tap(tester, 'call-reported-a');
    expect(phone.opened.map((u) => u.toString()), ['tel:+250788123456', 'tel:+250733000111']);
  });
}
