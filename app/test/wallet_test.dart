import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/driver/driver_repository.dart';
import 'package:kab/features/wallet/wallet_repository.dart';

import 'fakes.dart';

void main() {
  final yesterday = DateTime.now().toUtc().subtract(const Duration(days: 1));

  Future<void> open(WidgetTester tester, Wallet wallet, {bool driver = false}) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Aline'),
        wallet: FakeWalletRepository(wallet),
        driver: driver
            ? FakeDriverRepository(application: const DriverApplication(status: DriverStatus.approved, licenceNumber: 'RW-1'))
            : null,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KabApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wallet-button')));
    await tester.pumpAndSettle();
  }

  testWidgets('a rider sees what they owe and their payments', (tester) async {
    await open(
      tester,
      Wallet(
        summary: const WalletSummary(oweNow: 500, paidThisMonth: 700),
        payments: [
          Payment(rideId: 'r1', departureAt: yesterday, pickupLabel: 'Town', dropoffLabel: 'Kacyiru',
              driverFirstName: 'Grace', amount: 500),
          Payment(rideId: 'r2', departureAt: yesterday, pickupLabel: 'Remera', dropoffLabel: 'Town',
              driverFirstName: 'Jean', amount: 700, seats: 2, paidMethod: 'momo'),
        ],
      ),
    );

    expect(find.text('Wallet'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('wallet-owe'))).data, '500 RWF');
    expect(tester.widget<Text>(find.byKey(const Key('wallet-paid-month'))).data, '700 RWF');
    expect(find.textContaining('To pay Grace'), findsOneWidget);
    expect(find.textContaining('Paid · MoMo'), findsOneWidget);
    expect(find.byKey(const Key('wallet-open-trips')), findsOneWidget);
    expect(find.text('As a driver'), findsNothing, reason: 'riders see no driver part');
  });

  testWidgets('with nothing to pay the wallet says so', (tester) async {
    await open(tester, const Wallet());
    expect(find.byKey(const Key('wallet-no-payments')), findsOneWidget);
    expect(find.byKey(const Key('wallet-open-trips')), findsNothing);
  });

  testWidgets('a driver also sees what riders paid and what he owes KAB', (tester) async {
    await open(
      tester,
      Wallet(
        summary: const WalletSummary(receivedThisMonth: 1000, stillDueFromRiders: 500, commissionOwed: 150),
        earnings: [
          Earning(rideId: 'e1', departureAt: yesterday, pickupLabel: 'Town', dropoffLabel: 'Kacyiru',
              seatsBoarded: 3, due: 1500, received: 1000, commission: 150),
        ],
        commissionPayments: [CommissionPayment(paidAt: yesterday, amount: 2000, method: 'cash')],
      ),
      driver: true,
    );

    expect(find.text('As a driver'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('wallet-received'))).data, '1,000 RWF');
    expect(tester.widget<Text>(find.byKey(const Key('wallet-still-due'))).data, '500 RWF');
    expect(tester.widget<Text>(find.byKey(const Key('wallet-owe-kab'))).data, '150 RWF');
    expect(find.textContaining('3 riders · received 1,000 RWF · KAB 150 RWF'), findsOneWidget);
    expect(find.text('Your payments to KAB'), findsOneWidget);
    expect(find.text('2,000 RWF'), findsOneWidget);
  });
}
