import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../l10n/language.dart';
import '../auth/phone_number.dart';
import '../driver/payout_repository.dart';
import '../driver/payout_screen.dart' show payoutIcon, payoutTitleLine;
import '../safety/phone_actions.dart';
import 'trip_repository.dart';

/// The MTN MoMo code that sends [amount] RWF to an MTN number, or null if
/// [number] isn't an MTN Rwanda number (078, 079).
/// TODO(momo): check this code on a real MTN Rwanda phone before the paid launch.
String? momoPayCode(String number, int amount) {
  final full = normalizeRwandanPhone(number);
  if (full == null) return null;
  final local = '0${full.substring(rwandaPrefix.length)}';
  if (!local.startsWith('078') && !local.startsWith('079')) return null;
  return '*182*1*1*$local*$amount#';
}

/// After a trip, for a rider who still owes: the driver's MoMo numbers, bank accounts and cash,
/// with a button to copy each number. The database shows them only to that rider.
class PayOptions extends ConsumerWidget {
  const PayOptions({
    super.key,
    required this.bookingId,
    required this.driverFirstName,
    required this.amount,
    this.riderPaidMethod,
  });

  final String bookingId;
  final String driverFirstName;
  final int amount; // what the rider owes for this trip (all seats)
  final String? riderPaidMethod; // set once the rider tapped "I've paid"

  /// Android: opens the phone app with the MoMo code ready (the rider adds their PIN in MoMo).
  /// iPhone doesn't allow such codes from apps, so the code is copied instead.
  Future<void> _payWithMomo(BuildContext context, WidgetRef ref, String code) async {
    final l10n = context.l10n;
    if (defaultTargetPlatform == TargetPlatform.android) {
      await ref.read(phoneActionsProvider).open(Uri(scheme: 'tel', path: code));
      return;
    }
    await Clipboard.setData(ClipboardData(text: code));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.momoCodeCopied(code))));
    }
  }

  Future<void> _iPaid(BuildContext context, WidgetRef ref, List<PayoutAccount> options) async {
    final l10n = context.l10n;
    final methods = {for (final o in options) o.kind.name};
    final method = methods.length == 1
        ? methods.single
        : await showModalBottomSheet<String>(
            context: context,
            builder: (context) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(title: Text(l10n.iPaidHow, style: Theme.of(context).textTheme.titleMedium)),
                  for (final m in ['momo', 'bank', 'cash'].where(methods.contains))
                    ListTile(
                      key: Key('i-paid-$m'),
                      leading: Icon(payoutIcon(PayoutKind.values.byName(m))),
                      title: Text(switch (m) { 'momo' => l10n.payMomo, 'bank' => l10n.payBank, _ => l10n.payCash }),
                      onTap: () => Navigator.of(context).pop(m),
                    ),
                ],
              ),
            ),
          );
    if (method == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(tripRepositoryProvider).riderPaid(bookingId, method);
      ref.invalidate(myBookingsProvider);
      messenger.showSnackBar(SnackBar(content: Text(l10n.iPaidSent(driverFirstName))));
    } catch (e, stack) {
      reportProblem(e, stack);
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final options =
        ref.watch(tripPaymentOptionsProvider(bookingId)).value ??
        const <PayoutAccount>[];
    if (options.isEmpty) return const SizedBox.shrink();
    return Column(
      key: Key('pay-options-$bookingId'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(
          l10n.tripPayWays(driverFirstName),
          style: theme.textTheme.titleSmall,
        ),
        for (final o in options) ...[
          ListTile(
            key: Key('pay-option-${o.kind.name}-${o.accountNumber ?? 'cash'}'),
            contentPadding: EdgeInsets.zero,
            leading: Icon(payoutIcon(o.kind)),
            title: Text(payoutTitleLine(context, o)),
            subtitle: o.accountName == null ? null : Text(o.accountName!),
            trailing: o.accountNumber == null
                ? null
                : IconButton(
                    tooltip: l10n.copyNumber,
                    icon: const Icon(Icons.copy_outlined),
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: o.accountNumber!),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.numberCopied)),
                        );
                      }
                    },
                  ),
          ),
          if (o.kind == PayoutKind.momo && momoPayCode(o.accountNumber ?? '', amount) != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                key: Key('pay-momo-${o.accountNumber}'),
                icon: const Icon(Icons.phone_android_outlined),
                label: Text(l10n.payWithMomo),
                onPressed: () => _payWithMomo(context, ref, momoPayCode(o.accountNumber!, amount)!),
              ),
            ),
        ],
        const SizedBox(height: 12),
        if (riderPaidMethod != null)
          Text(
            l10n.iPaidWaiting(
              switch (riderPaidMethod) { 'momo' => l10n.payMomo, 'bank' => l10n.payBank, _ => l10n.payCash },
              driverFirstName,
            ),
            key: Key('i-paid-note-$bookingId'),
            style: theme.textTheme.bodyMedium,
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: Key('i-paid-$bookingId'),
            icon: const Icon(Icons.check_circle_outline),
            label: Text(riderPaidMethod == null ? l10n.iPaid : l10n.iPaidChange),
            onPressed: () => _iPaid(context, ref, options),
          ),
        ),
      ],
    );
  }
}
