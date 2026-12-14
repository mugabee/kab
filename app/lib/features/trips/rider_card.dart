import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';

/// Home: "Need a ride?" with "Where to?" (search) and "Your trips".
class RiderCard extends StatelessWidget {
  const RiderCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Card(
      key: const Key('rider-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.findRideTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(l10n.findRideBody, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 12,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  key: const Key('your-trips-button'),
                  onPressed: () => context.push('/trips'),
                  child: Text(l10n.yourTrips),
                ),
                FilledButton(
                  key: const Key('where-to-button'),
                  onPressed: () => context.push('/find'),
                  child: Text(l10n.whereTo),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
