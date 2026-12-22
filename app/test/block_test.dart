import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/chat/chat_repository.dart';
import 'package:kab/features/profile/person_repository.dart';
import 'package:kab/features/safety/safety_repository.dart';
import 'package:kab/router.dart';

import 'fakes.dart';

/// Blocking a person (chat, their page, Profile) and the chat's word filter.
void main() {
  late FakeSafetyRepository safety;
  late FakeChatRepository chat;
  late FakeTripRepository trips;

  setUp(() {
    safety = FakeSafetyRepository();
    trips = FakeTripRepository();
    chat = FakeChatRepository(members: const [
      RideMember(userId: 'driver-1', firstName: 'Jean', isDriver: true),
      RideMember(userId: 'user-1', firstName: 'Aline', isDriver: false),
    ]);
  });

  Future<void> open(WidgetTester tester, String path) async {
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Aline'),
        chat: chat,
        safety: safety,
        trips: trips,
        people: FakePersonRepository({
          'driver-1': PersonProfile(id: 'driver-1', firstName: 'Jean', memberSince: DateTime.utc(2026, 12, 1)),
        }),
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    container.read(routerProvider).push(path);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  final shared = SharedRide(
    bookingId: 'b1', pickupLabel: 'Kicukiro', dropoffLabel: 'Kacyiru', departureAt: DateTime.utc(2026, 12, 30, 5));

  testWidgets('blocking from the chat asks first, then offers to leave the shared ride', (tester) async {
    safety.sharedRides = [shared];
    await open(tester, '/chat/ride-1');
    await tap(tester, 'chat-people');
    await tap(tester, 'member-menu-driver-1');
    await tap(tester, 'block-driver-1');
    expect(find.text('Block Jean?'), findsOneWidget);
    expect(safety.blocked, isEmpty, reason: 'nothing before confirming');
    await tap(tester, 'confirm-block');
    expect(safety.blocked.single.id, 'driver-1');
    expect(find.text('You share a ride with Jean'), findsOneWidget);
    await tap(tester, 'leave-shared-ride');
    expect(trips.left, ['b1']);
  });

  testWidgets('keeping the shared ride leaves the booking alone', (tester) async {
    safety.sharedRides = [shared];
    await open(tester, '/person/driver-1');
    await tap(tester, 'person-block');
    await tap(tester, 'confirm-block');
    await tap(tester, 'stay-on-ride');
    expect(trips.left, isEmpty);
    expect(find.text('Unblock'), findsOneWidget, reason: 'the page now offers to unblock');
  });

  testWidgets('a driver is sent to Your rides instead', (tester) async {
    safety.sharedRides = [
      SharedRide(pickupLabel: 'Kicukiro', dropoffLabel: 'Kacyiru', departureAt: DateTime.utc(2026, 12, 30, 5)),
    ];
    await open(tester, '/person/driver-1');
    await tap(tester, 'person-block');
    await tap(tester, 'confirm-block');
    expect(find.text('This ride still goes ahead. You can cancel it in Your rides.'), findsOneWidget);
    await tap(tester, 'leave-shared-ride');
    expect(find.text('Your rides'), findsWidgets);
  });

  testWidgets('cancelling the question blocks nobody', (tester) async {
    await open(tester, '/person/driver-1');
    await tap(tester, 'person-block');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(safety.blocked, isEmpty);
  });

  testWidgets('Profile lists blocked people and unblocks them', (tester) async {
    safety.blocked.add(const BlockedPerson(id: 'driver-1', firstName: 'Jean'));
    await open(tester, '/profile');
    await tester.scrollUntilVisible(find.byKey(const Key('unblock-driver-1')), 200, scrollable: find.byType(Scrollable).first);
    await tap(tester, 'unblock-driver-1');
    expect(safety.blocked, isEmpty);
    expect(find.byKey(const Key('blocked-people')), findsNothing);
  });

  testWidgets('a message with an offensive word says why, and stays to be changed', (tester) async {
    chat.badWord = true;
    await open(tester, '/chat/ride-1');
    await tester.enterText(find.byKey(const Key('chat-field')), 'something rude');
    await tap(tester, 'chat-send');
    expect(find.text("Message not sent: it has a word that isn't allowed. Please change it."), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('chat-field'))).controller!.text, 'something rude');
    await tester.enterText(find.byKey(const Key('chat-field')), 'something');
    await tester.pump();
    expect(find.textContaining("isn't allowed"), findsNothing, reason: 'the message goes once the text changes');
  });
}
