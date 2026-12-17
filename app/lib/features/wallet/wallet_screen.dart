import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';
import '../driver/driver_repository.dart';
import '../driver/my_driver.dart';
import '../rides/money.dart';
import '../rides/ride_time.dart';
import 'wallet_repository.dart';

/// "Wallet": what you owe and paid as a rider, and (for drivers) what riders paid
/// you and what you owe KAB. KAB never holds money: riders pay drivers directly,
/// and these are the trips the database already recorded.
class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final wallet = ref.watch(walletProvider);
    final isDriver = ref.watch(myDriverProvider).value?.status == DriverStatus.approved;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final money = theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.secondary, fontWeight: FontWeight.w600);

    String method(String m) => switch (m) { 'momo' => l10n.payMomo, 'bank' => l10n.payBank, _ => l10n.payCash };

    Widget total(String label, int amount, {Key? key, bool big = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: muted),
              Text(
                formatRwf(amount),
                key: key,
                style: big
                    ? theme.textTheme.displaySmall?.copyWith(color: theme.colorScheme.secondary, fontWeight: FontWeight.w700)
                    : money,
              ),
            ],
          ),
        );

    Widget card(List<Widget> children, {Key? key}) => Card(
          key: key,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
          ),
        );

    return KabScreen(
      title: l10n.walletTitle,
      onRefresh: () => ref.refresh(walletProvider.future),
      children: switch (wallet) {
        AsyncData(:final value) => [
          Text(l10n.walletNote, style: muted),
          const SizedBox(height: 20),

          // As a rider.
          card([
            total(l10n.walletOweNow, value.summary.oweNow, key: const Key('wallet-owe'), big: true),
            total(l10n.walletPaidThisMonth, value.summary.paidThisMonth, key: const Key('wallet-paid-month')),
            if (value.summary.oweNow > 0)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  key: const Key('wallet-open-trips'),
                  onPressed: () => context.push('/trips'),
                  child: Text(l10n.walletHowToPay),
                ),
              ),
          ]),
          const SizedBox(height: 16),
          Text(l10n.walletPayments, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (value.payments.isEmpty) Text(l10n.walletNoPayments, key: const Key('wallet-no-payments'), style: muted),
          for (final p in value.payments)
            ListTile(
              key: Key('payment-${p.rideId}'),
              contentPadding: EdgeInsets.zero,
              title: Text('${p.pickupLabel} → ${p.dropoffLabel}'),
              subtitle: Text(
                '${rideWhen(context, p.departureAt)}\n'
                '${p.paid ? l10n.paidBy(method(p.paidMethod!)) : l10n.walletToPay(p.driverFirstName)}',
              ),
              isThreeLine: true,
              trailing: Text(formatRwf(p.amount), style: money),
            ),

          // As a driver.
          if (isDriver || value.earnings.isNotEmpty || value.summary.commissionOwed > 0) ...[
            const SizedBox(height: 24),
            Text(l10n.walletAsDriver, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            card([
              total(l10n.walletReceivedThisMonth, value.summary.receivedThisMonth, key: const Key('wallet-received')),
              total(l10n.walletStillDue, value.summary.stillDueFromRiders, key: const Key('wallet-still-due')),
              total(l10n.walletOweKab, value.summary.commissionOwed, key: const Key('wallet-owe-kab')),
            ]),
            const SizedBox(height: 16),
            Text(l10n.walletTrips, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (value.earnings.isEmpty) Text(l10n.walletNoTrips, style: muted),
            for (final e in value.earnings)
              ListTile(
                key: Key('earning-${e.rideId}'),
                contentPadding: EdgeInsets.zero,
                title: Text('${e.pickupLabel} → ${e.dropoffLabel}'),
                subtitle: Text(
                  '${rideWhen(context, e.departureAt)}\n'
                  '${l10n.walletTripLine(e.seatsBoarded, formatRwf(e.received), formatRwf(e.commission))}',
                ),
                isThreeLine: true,
                trailing: Text(formatRwf(e.due), style: money),
              ),
            if (value.commissionPayments.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(l10n.walletPaidToKab, style: theme.textTheme.titleMedium),
              for (final c in value.commissionPayments)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(method(c.method)),
                  subtitle: Text(rideWhen(context, c.paidAt)),
                  trailing: Text(formatRwf(c.amount), style: money),
                ),
            ],
          ],
        ],
        AsyncError() => [
          Text(l10n.errorGeneric),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(onPressed: () => ref.invalidate(walletProvider), child: Text(l10n.tryAgain)),
          ),
        ],
        _ => [const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))],
      },
    );
  }
}
