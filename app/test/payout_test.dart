import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/app.dart';
import 'package:kab/features/driver/driver_repository.dart';
import 'package:kab/features/driver/payout_repository.dart';

import 'fakes.dart';

void main() {
  group('MoMo and bank numbers', () {
    test('MoMo numbers are kept as 07XXXXXXXX', () {
      expect(normalizeMomoNumber('078 123 4567'), '0781234567');
      expect(normalizeMomoNumber('+250 781 234 567'), '0781234567');
      expect(normalizeMomoNumber('250781234567'), '0781234567');
      expect(
        normalizeMomoNumber('0731234567'),
        '0731234567',
        reason: 'Airtel numbers too',
      );
      expect(
        normalizeMomoNumber('0751234567'),
        isNull,
        reason: 'not a Rwandan mobile prefix',
      );
      expect(normalizeMomoNumber('078123456'), isNull, reason: 'too short');
    });

    test('bank numbers lose their spaces', () {
      expect(normalizeBankNumber('0001 2345 678'), '00012345678');
      expect(normalizeBankNumber('12-3'), isNull, reason: 'too short');
      expect(normalizeBankNumber('0001/2345'), isNull);
    });
  });

  late FakePayoutRepository payouts;

  setUp(() => payouts = FakePayoutRepository());

  Future<void> open(WidgetTester tester) async {
    final container = ProviderContainer(
      overrides: fakeServer(
        FakeAuthRepository(signedIn: true),
        FakeProfileRepository(firstName: 'Jean'),
        driver: FakeDriverRepository(
          application: const DriverApplication(
            status: DriverStatus.approved,
            licenceNumber: 'RW-1',
          ),
        ),
        payouts: payouts,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const KabApp()),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('payout-button')));
    await tester.tap(find.byKey(const Key('payout-button')));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'an approved driver adds a MoMo number; a wrong one is refused first',
    (tester) async {
      await open(tester);
      expect(find.text('How riders pay you'), findsWidgets);

      await tap(tester, 'payout-add');
      await tester.enterText(find.byKey(const Key('payout-number')), '075 123');
      await tester.enterText(
        find.byKey(const Key('payout-name')),
        'Jean Habimana',
      );
      await tap(tester, 'payout-save');
      expect(
        find.text('Enter a Rwandan mobile number, like 078 123 4567.'),
        findsOneWidget,
      );
      expect(payouts.accounts, isEmpty);

      await tester.enterText(
        find.byKey(const Key('payout-number')),
        '078 123 4567',
      );
      await tap(tester, 'payout-save');
      expect(payouts.accounts.single.accountNumber, '0781234567');
      expect(find.text('MoMo · 078 123 4567'), findsOneWidget);
      expect(find.text('Jean Habimana'), findsOneWidget);
    },
  );

  testWidgets('a bank account needs the bank name', (tester) async {
    await open(tester);
    await tap(tester, 'payout-add');
    await tester.tap(find.text('Bank').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('payout-number')),
      '0001 2345 678',
    );
    await tester.enterText(
      find.byKey(const Key('payout-name')),
      'Jean Habimana',
    );
    await tap(tester, 'payout-save');
    expect(find.text("Enter the bank's name."), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('payout-bank-name')),
      'Bank of Kigali',
    );
    await tap(tester, 'payout-save');
    expect(payouts.accounts.single.kind, PayoutKind.bank);
    expect(find.text('Bank of Kigali · 00012345678'), findsOneWidget);
  });

  testWidgets('removing an account asks first; cash can be turned off', (
    tester,
  ) async {
    payouts.accounts.add(
      const PayoutAccount(
        id: 'a1',
        kind: PayoutKind.momo,
        accountName: 'Jean',
        accountNumber: '0781234567',
      ),
    );
    await open(tester);
    await tap(tester, 'payout-remove-a1');
    await tap(tester, 'payout-remove-confirm');
    expect(payouts.accounts, isEmpty);

    await tap(tester, 'payout-cash');
    expect(payouts.cash, isFalse);
    expect(
      find.byKey(const Key('payout-none')),
      findsOneWidget,
      reason: 'no way left to be paid',
    );
  });

  testWidgets('five accounts is the most', (tester) async {
    for (var i = 0; i < 5; i++) {
      payouts.accounts.add(
        PayoutAccount(
          id: 'a$i',
          kind: PayoutKind.momo,
          accountName: 'Jean',
          accountNumber: '078123456$i',
        ),
      );
    }
    await open(tester);
    final add = tester.widget<FilledButton>(
      find.byKey(const Key('payout-add')),
    );
    expect(add.onPressed, isNull);
    await tester.scrollUntilVisible(
      find.text('You can add up to 5 accounts.'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('You can add up to 5 accounts.'), findsOneWidget);
  });
}
