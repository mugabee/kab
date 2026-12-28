import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../l10n/language.dart';
import 'safety_repository.dart';

/// Profile: the people you blocked, each with "Unblock". Nothing when there are none.
class BlockedPeopleSection extends ConsumerWidget {
  const BlockedPeopleSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final people = ref.watch(blockedPeopleProvider).value ?? const <BlockedPerson>[];
    if (people.isEmpty) return const SizedBox.shrink();

    Future<void> unblock(BlockedPerson p) async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await ref.read(safetyRepositoryProvider).unblock(p.id);
        ref.invalidate(blockedPeopleProvider);
      } catch (e, stack) {
        reportProblem(e, stack);
        messenger.showSnackBar(SnackBar(content: Text(l10n.errorCouldNotSave)));
      }
    }

    return Column(
      key: const Key('blocked-people'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.blockedPeople, style: Theme.of(context).textTheme.titleMedium),
        for (final p in people)
          Row(
            children: [
              Expanded(child: Text(p.firstName)),
              TextButton(
                key: Key('unblock-${p.id}'),
                onPressed: () => unblock(p),
                child: Text(l10n.unblock),
              ),
            ],
          ),
        const SizedBox(height: 24),
      ],
    );
  }
}
