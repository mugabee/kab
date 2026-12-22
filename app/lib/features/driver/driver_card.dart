import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';
import '../rides/money.dart';
import 'commission_repository.dart';
import 'driver_repository.dart';
import 'my_driver.dart';
import '../notifications/notification_repository.dart';

/// The "Drive with KAB" card on Home. Shows the driver application's status.
class DriverCard extends ConsumerWidget {
  const DriverCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    // An admin answered the application while KAB is open: show the new status.
    ref.listen(notificationsProvider, (previous, next) {
      if (hasNew(previous, next, {NotificationKind.driverApproved, NotificationKind.driverRejected})) {
        ref.invalidate(myDriverProvider);
      }
    });
    final application = ref.watch(myDriverProvider);

    // Nothing while loading or if loading failed (Home still works).
    if (!application.hasValue) return const SizedBox.shrink();
    final app = application.value;

    void openForm() => context.push(
          app?.status == DriverStatus.approved ? '/rides/new' : '/driver/apply',
        );

    final (
      IconData icon,
      String title,
      String body,
      String button,
    ) = switch (app?.status) {
      null => (
        Icons.directions_car_outlined,
        l10n.driverCardTitle,
        l10n.driverCardBody,
        l10n.becomeDriver,
      ),
      DriverStatus.pending => (
        Icons.hourglass_top_outlined,
        l10n.driverPendingTitle,
        l10n.driverPendingBody,
        l10n.editApplication,
      ),
      DriverStatus.approved => (
        Icons.verified_outlined,
        l10n.driverApprovedTitle,
        l10n.driverApprovedBody,
        l10n.postRide,
      ),
      DriverStatus.rejected => (
        Icons.error_outline,
        l10n.driverRejectedTitle,
        l10n.driverRejectedReason(app!.rejectionReason ?? '-'),
        l10n.fixAndResend,
      ),
    };

    return Card(
      key: Key('driver-card-${app?.status.name ?? 'none'}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(title, style: theme.textTheme.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(body),
            if (app?.status == DriverStatus.approved) const _CommissionLine(),
            const SizedBox(height: 12),
            // Wrap, not Row: with large text the buttons go on two lines instead of overflowing.
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (app?.status == DriverStatus.approved)
                    TextButton(
                      key: const Key('payout-button'),
                      onPressed: () => context.push('/payout'),
                      child: Text(l10n.payoutTitle),
                    ),
                  if (app?.status == DriverStatus.approved)
                    OutlinedButton(
                      key: const Key('my-rides-button'),
                      onPressed: () async {
                        await context.push('/rides');
                        // A trip may have ended there: what he owes KAB may have changed.
                        ref.invalidate(myCommissionProvider);
                      },
                      child: Text(l10n.myRides),
                    ),
                  FilledButton.tonal(
                    key: const Key('driver-card-button'),
                    onPressed: openForm,
                    child: Text(button),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "You owe KAB 3,450 RWF…", only when the driver owes something.
class _CommissionLine extends ConsumerWidget {
  const _CommissionLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final c = ref.watch(myCommissionProvider).value;
    if (c == null || c.owed <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        c.blocked
            ? l10n.commissionBlocked(formatRwf(c.owed))
            : l10n.commissionOwed(formatRwf(c.owed), formatRwf(c.collectAt)),
        key: const Key('commission-line'),
        style: (c.blocked ? theme.textTheme.titleSmall : theme.textTheme.bodyMedium)
            ?.copyWith(color: theme.colorScheme.secondary),
      ),
    );
  }
}
