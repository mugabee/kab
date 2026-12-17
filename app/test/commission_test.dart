import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/driver/commission_repository.dart';
import 'package:kab/features/driver/driver_repository.dart';

import 'fakes.dart';

void main() {
  late FakeCommissionRepository commission;

  setUp(() => commission = FakeCommissionRepository());

  Future<void> open(WidgetTester tester, {bool isAdmin = false}) async {
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Jean', isAdmin: isAdmin),
        driver: FakeDriverRepository(
          application: const DriverApplication(status: DriverStatus.approved, licenceNumber: 'RW-1'),
        ),
        commission: commission,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
  }

  testWidgets('a driver who owes nothing sees nothing about it', (tester) async {
    await open(tester);
    expect(find.byKey(const Key('commission-line')), findsNothing);
  });

  testWidgets('the driver card says what the driver owes KAB', (tester) async {
    commission.status = const CommissionStatus(owed: 3450, collectAt: 25000, pct: 10, blocked: false);
    await open(tester);
    expect(find.text('You owe KAB 3,450 RWF. KAB collects it when it reaches 25,000 RWF.'), findsOneWidget);
  });

  testWidgets('a blocked driver is told to pay before posting', (tester) async {
    commission.status = const CommissionStatus(owed: 25300, collectAt: 25000, pct: 10, blocked: true);
    await open(tester);
    expect(
      find.text('You owe KAB 25,300 RWF. Pay it to post new rides. Rides you already posted still go ahead.'),
      findsOneWidget,
    );
  });

  testWidgets('only admins see what drivers owe', (tester) async {
    await open(tester);
    expect(find.byKey(const Key('commission-card')), findsNothing);
  });

  testWidgets('an admin records a payment; the amount must not be more than owed', (tester) async {
    commission.balanceList.add(
      const CommissionBalance(driverId: 'd1', firstName: 'Grace', owed: 25300, blocked: true),
    );
    await open(tester, isAdmin: true);
    expect(find.text('1 driver owes KAB'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('commission-card')));
    await tester.tap(find.byKey(const Key('commission-card')));
    await tester.pumpAndSettle();
    expect(find.text('Grace'), findsOneWidget);
    expect(find.text('25,300 RWF'), findsOneWidget);
    expect(find.text("Can't post rides"), findsOneWidget);

    await tester.tap(find.byKey(const Key('record-d1')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('record-amount')), '30000');
    await tester.tap(find.byKey(const Key('record-save')));
    await tester.pumpAndSettle();
    expect(find.text('Enter an amount from 1 to 25,300 RWF.'), findsOneWidget);
    expect(commission.recorded, isEmpty);

    await tester.enterText(find.byKey(const Key('record-amount')), '25300');
    await tester.tap(find.text('Cash'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('record-save')));
    await tester.pumpAndSettle();
    expect(commission.recorded.single, (driverId: 'd1', amount: 25300, method: 'cash'));
    expect(find.text('Payment recorded'), findsOneWidget);
    expect(find.byKey(const Key('commission-none')), findsOneWidget);
  });
}
