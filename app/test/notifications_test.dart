import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/notifications/notification_repository.dart';

import 'fakes.dart';

void main() {
  late FakeNotificationRepository notifications;

  setUp(() => notifications = FakeNotificationRepository());

  Future<void> openHome(WidgetTester tester) async {
    final container = ProviderContainer(
      overrides: [
        ...fakeServer(
          FakeAuthRepository(signedIn: true),
          FakeProfileRepository(firstName: 'Jean'),
          notifications: notifications,
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const KabApp()),
    );
    await tester.pumpAndSettle();
  }

  Badge badge(WidgetTester tester) =>
      tester.widget<Badge>(find.byKey(const Key('notifications-badge')));

  testWidgets('the bell shows no count when there is nothing new', (
    tester,
  ) async {
    await openHome(tester);
    expect(find.byKey(const Key('notifications-button')), findsOneWidget);
    expect(badge(tester).isLabelVisible, isFalse);
  });

  testWidgets(
    'a new notification raises the count live, without reloading Home',
    (tester) async {
      await openHome(tester);
      notifications.arrive(NotificationKind.riderJoined, actorName: 'Aline');
      await tester.pumpAndSettle();
      expect(badge(tester).isLabelVisible, isTrue);
      expect(
        find.descendant(
          of: find.byKey(const Key('notifications-badge')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'the list says what happened, marks it read, and the count clears',
    (tester) async {
      notifications
        ..arrive(NotificationKind.riderJoined, actorName: 'Aline')
        ..arrive(NotificationKind.shareDropped, amountRwf: 400)
        ..arrive(NotificationKind.rideCancelled);
      await openHome(tester);
      expect(
        find.descendant(
          of: find.byKey(const Key('notifications-badge')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('notifications-button')));
      await tester.pumpAndSettle();
      expect(find.text('Notifications'), findsWidgets);
      expect(find.text('Aline joined your ride'), findsOneWidget);
      expect(find.text('Your travel cost dropped to 400 RWF'), findsOneWidget);
      expect(find.text('The driver cancelled this ride'), findsOneWidget);
      expect(find.textContaining('Kicukiro → Kacyiru'), findsNWidgets(3));
      expect(
        notifications.markedRead,
        1,
        reason: 'opening the list marks them read',
      );
      notifications.arrive(NotificationKind.riderLeft, actorName: 'Eric');
      await tester.pumpAndSettle();
      expect(
        find.text('Eric left your ride'),
        findsOneWidget,
        reason: 'new ones appear live in the open list',
      );

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(badge(tester).isLabelVisible, isFalse);
    },
  );

  testWidgets('an empty list explains what will appear', (tester) async {
    await openHome(tester);
    await tester.tap(find.byKey(const Key('notifications-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('no-notifications')), findsOneWidget);
  });

  testWidgets('tapping a rider notification opens Your trips', (tester) async {
    notifications.arrive(NotificationKind.rideCancelled);
    await openHome(tester);
    await tester.tap(find.byKey(const Key('notifications-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('The driver cancelled this ride'));
    await tester.pumpAndSettle();
    expect(find.text('Your trips'), findsWidgets);
  });
}
