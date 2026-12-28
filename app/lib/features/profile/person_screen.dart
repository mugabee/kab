import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../l10n/kigali_time.dart';
import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';
import '../ratings/rating_widgets.dart';
import '../safety/block_dialog.dart';
import '../safety/safety_repository.dart';
import 'avatar.dart';
import 'my_profile.dart';
import 'person_repository.dart';
import 'preferences.dart';

/// Someone's profile page, opened by tapping a driver's name: first name, photo, rating,
/// how long they have been on KAB, their trips, "about me" and ride preferences.
/// (Idea from MOTIS's profile page, rewritten. Written rating comments stay private.)
class PersonScreen extends ConsumerWidget {
  const PersonScreen({super.key, required this.personId});

  final String personId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final person = ref.watch(personProfileProvider(personId));
    final blocked = (ref.watch(blockedPeopleProvider).value ?? const []).any((b) => b.id == personId);

    return person.when(
      loading: () => KabScreen(title: '', children: const [Center(child: CircularProgressIndicator())]),
      error: (_, _) => KabScreen(title: '', children: [Text(l10n.errorCouldNotLoad)]),
      data: (p) {
        if (p == null) return KabScreen(title: '', children: [Text(l10n.personNotFound, key: const Key('person-missing'))]);
        final (month, year) = kigaliMonthYear(p.memberSince);
        final monthName = l10n.monthsLong.split(',')[month - 1].trim();
        final about = (p.about ?? '').trim();
        return KabScreen(
          title: p.firstName,
          scrollKey: const Key('person-page'),
          children: [
            Row(
              children: [
                Avatar(photoPath: p.photoPath, name: p.firstName, radius: 40),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RatingLabel(key: const Key('person-rating'), average: p.rating, count: p.ratingCount),
                      const SizedBox(height: 4),
                      Text(l10n.memberSince('$monthName $year'), key: const Key('person-since'), style: muted),
                      const SizedBox(height: 4),
                      Text(l10n.personTrips(p.tripsDriven, p.tripsRidden), key: const Key('person-trips'), style: muted),
                    ],
                  ),
                ),
              ],
            ),
            if (about.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(l10n.aboutPerson, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(about, key: const Key('person-about'), style: theme.textTheme.bodyMedium),
            ],
            if (p.preferences.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(l10n.ridePreferencesTitle, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              PreferenceChips(preferences: p.preferences),
            ],
            if (p.id != ref.watch(myProfileProvider).value?.id) ...[
              const SizedBox(height: 32),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  key: const Key('person-block'),
                  // Already blocked: unblock.
                  onPressed: () async {
                    if (blocked) {
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        await ref.read(safetyRepositoryProvider).unblock(p.id);
                        ref.invalidate(blockedPeopleProvider);
                      } catch (e, stack) {
                        reportProblem(e, stack);
                        messenger.showSnackBar(SnackBar(content: Text(l10n.errorCouldNotSave)));
                      }
                    } else {
                      await confirmBlock(context, ref, userId: p.id, firstName: p.firstName);
                    }
                  },
                  icon: const Icon(Icons.block_outlined),
                  label: Text(blocked ? l10n.unblock : l10n.blockPerson(p.firstName)),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
