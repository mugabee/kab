import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/language.dart';

/// Ride preferences a person can pick on their profile (idea from MOTIS "profile features").
/// The same list is checked by the database (profiles.preferences), so keep them in step.
const ridePreferences = ['no_smoking', 'pets_ok', 'quiet', 'music', 'children_ok', 'luggage'];

String preferenceLabel(AppLocalizations l10n, String key) => switch (key) {
      'no_smoking' => l10n.prefNoSmoking,
      'pets_ok' => l10n.prefPetsOk,
      'quiet' => l10n.prefQuiet,
      'music' => l10n.prefMusic,
      'children_ok' => l10n.prefChildrenOk,
      'luggage' => l10n.prefLuggage,
      _ => key,
    };

IconData preferenceIcon(String key) => switch (key) {
      'no_smoking' => Icons.smoke_free_outlined,
      'pets_ok' => Icons.pets_outlined,
      'quiet' => Icons.volume_off_outlined,
      'music' => Icons.music_note_outlined,
      'children_ok' => Icons.child_care_outlined,
      'luggage' => Icons.luggage_outlined,
      _ => Icons.circle_outlined,
    };

/// A person's preferences as small chips, in the fixed order (display only).
class PreferenceChips extends StatelessWidget {
  const PreferenceChips({super.key, required this.preferences});

  final List<String> preferences;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final key in ridePreferences)
          if (preferences.contains(key))
            Chip(
              key: Key('pref-$key'),
              avatar: Icon(preferenceIcon(key), size: 18),
              label: Text(preferenceLabel(l10n, key)),
            ),
      ],
    );
  }
}
