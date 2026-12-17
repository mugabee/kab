import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';
import '../driver/payout_repository.dart';
import '../driver/payout_screen.dart' show payoutIcon, payoutTitleLine;

/// After a trip, for a rider who still owes: the driver's MoMo numbers, bank accounts and cash,
/// with a button to copy each number. The database shows them only to that rider.
class PayOptions extends ConsumerWidget {
  const PayOptions({
    super.key,
    required this.bookingId,
    required this.driverFirstName,
  });

  final String bookingId;
  final String driverFirstName;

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
        for (final o in options)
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
      ],
    );
  }
}
