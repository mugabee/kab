import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';
import '../../theme/kab_colors.dart';

/// One seat icon per seat offered: free seats stand out, taken ones are faint.
/// (Idea from MOTIS ridesharing-flutter's seat indicator, MIT licence; written anew.)
class SeatIndicator extends StatelessWidget {
  const SeatIndicator({super.key, required this.offered, required this.left});

  final int offered;
  final int left;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final taken = offered - left;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < offered; i++)
          Icon(
            Icons.event_seat_outlined,
            size: 20,
            color: i < taken ? theme.colorScheme.outlineVariant : theme.colorScheme.onSurface,
          ),
        const SizedBox(width: 8),
        Flexible(child: Text(context.l10n.seatsLeft(left), style: theme.textTheme.bodySmall)),
      ],
    );
  }
}

/// The plum "Women only" label (the only place plum is used).
class WomenOnlyLabel extends StatelessWidget {
  const WomenOnlyLabel({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final plum = dark ? KabColors.plumOnDark : KabColors.plum;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(border: Border.all(color: plum), borderRadius: BorderRadius.circular(8)),
      child: Text(context.l10n.womenOnly, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: plum)),
    );
  }
}
