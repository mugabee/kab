import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

void main() {
  late FakeAuthRepository auth;
  late FakeProfileRepository profile;

  Future<ProviderContainer> open(WidgetTester tester) async {
    final container = ProviderContainer(overrides: fakeServer(auth, profile));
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

  setUp(() {
    profile = FakeProfileRepository(firstName: 'Alice');
  });

  testWidgets('someone can sign in with an email code instead of a phone', (tester) async {
    auth = FakeAuthRepository(phone: null);
    await open(tester);

    await tap(tester, 'use-email-button');
    expect(find.text("What's your email?"), findsOneWidget);
    FilledButton send() => tester.widget<FilledButton>(find.byKey(const Key('send-code-button')));

    await tester.enterText(find.byKey(const Key('email-field')), 'alice@example');
    await tester.pump();
    expect(send().onPressed, isNull, reason: 'not a whole email address yet');

    await tester.enterText(find.byKey(const Key('email-field')), ' Alice@Example.com ');
    await tester.pump();
    await tap(tester, 'send-code-button');
    expect(auth.sentTo, ['alice@example.com'], reason: 'trimmed and in small letters');
    expect(find.textContaining('alice@example.com'), findsOneWidget);
    expect(find.text('Change email'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('code-field')), '123456');
    await tester.pumpAndSettle();
    expect(find.text('Hello, Alice'), findsOneWidget);
  });

  testWidgets('back to the phone number from the email screen', (tester) async {
    auth = FakeAuthRepository();
    await open(tester);
    await tap(tester, 'use-email-button');
    await tap(tester, 'use-phone-button');
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
  });

  testWidgets('the profile shows the phone and lets the user add an email', (tester) async {
    auth = FakeAuthRepository(signedIn: true);
    final container = await open(tester);
    container.read(routerProvider).push('/profile');
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.byKey(const Key('account-email')), 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('account-phone'))).data, '+250 780 000 002');
    expect(find.text('No email'), findsOneWidget);

    await tap(tester, 'add-email');
    await tester.enterText(find.byKey(const Key('contact-field')), 'alice@example.com');
    await tester.pump();
    await tap(tester, 'contact-send');
    expect(auth.addRequests, ['alice@example.com']);

    await tester.enterText(find.byKey(const Key('code-field')), '123456');
    await tester.pumpAndSettle();
    expect(find.text('Added. You can now sign in with it too.'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('account-email')));
    expect(find.text('alice@example.com'), findsOneWidget);
    expect(find.byKey(const Key('add-email')), findsNothing);
  });

  testWidgets('someone without a phone is asked to add one before applying to drive', (tester) async {
    auth = FakeAuthRepository(signedIn: true, phone: null, email: 'alice@example.com');
    final container = await open(tester);
    container.read(routerProvider).push('/driver/apply');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('driver-needs-phone')), findsOneWidget);
    expect(find.byKey(const Key('apply-form')), findsNothing);

    await tap(tester, 'driver-add-phone');
    await tester.enterText(find.byKey(const Key('contact-field')), '0780000009');
    await tester.pump();
    await tap(tester, 'contact-send');
    await tester.enterText(find.byKey(const Key('code-field')), '123456');
    await tester.pumpAndSettle();
    expect(auth.phone, '250780000009');
    expect(find.byKey(const Key('apply-form')), findsOneWidget, reason: 'the form opens once there is a phone');
  });
}
