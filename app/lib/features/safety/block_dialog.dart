import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../l10n/language.dart';
import '../chat/chat_repository.dart';
import '../rides/ride_time.dart';
import '../trips/trip_repository.dart';
import 'safety_repository.dart';

/// "Block Jean?": asks, blocks, and if both are on a coming ride, offers to leave it.
/// The other person is never told. Returns true once they are blocked.
Future<bool> confirmBlock(BuildContext context, WidgetRef ref, {required String userId, required String firstName}) async {
  final l10n = context.l10n;
  // The page may close or reload meanwhile: keep what is needed afterwards.
  final messenger = ScaffoldMessenger.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final sure = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.blockQuestion(firstName)),
      content: SingleChildScrollView(child: Text(l10n.blockBody(firstName))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
        TextButton(
          key: const Key('confirm-block'),
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.block),
        ),
      ],
    ),
  );
  if (sure != true) return false;
  final List<SharedRide> shared;
  try {
    shared = await container.read(safetyRepositoryProvider).block(userId);
  } catch (e, stack) {
    reportProblem(e, stack);
    messenger.showSnackBar(SnackBar(content: Text(l10n.errorCouldNotSave)));
    return false;
  }
  container.invalidate(blockedPeopleProvider);
  container.invalidate(rideChatProvider); // their messages disappear
  container.invalidate(unreadChatsProvider);
  messenger.showSnackBar(SnackBar(content: Text(l10n.personBlocked(firstName))));
  if (shared.isNotEmpty && context.mounted) {
    await showDialog<void>(
      context: context,
      builder: (_) => _SharedRidesDialog(firstName: firstName, rides: shared),
    );
  }
  return true;
}

/// The coming rides both people are on. As a rider: leave them here. As the driver: go to
/// "Your rides", where the ride can be cancelled.
class _SharedRidesDialog extends ConsumerStatefulWidget {
  const _SharedRidesDialog({required this.firstName, required this.rides});

  final String firstName;
  final List<SharedRide> rides;

  @override
  ConsumerState<_SharedRidesDialog> createState() => _SharedRidesDialogState();
}

class _SharedRidesDialogState extends ConsumerState<_SharedRidesDialog> {
  bool _busy = false;
  bool _failed = false;

  bool get _driving => widget.rides.every((r) => r.bookingId == null);

  Future<void> _leave() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      for (final r in widget.rides) {
        if (r.bookingId != null) await ref.read(tripRepositoryProvider).leave(r.bookingId!);
      }
      ref.invalidate(myBookingsProvider);
      if (mounted) Navigator.pop(context);
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.blockSharedTitle(widget.firstName)),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final r in widget.rides) ...[
              Text('${r.pickupLabel} → ${r.dropoffLabel}\n${rideWhen(context, r.departureAt)}'),
              const SizedBox(height: 8),
            ],
            Text(_driving ? l10n.blockSharedDriver : l10n.blockSharedRider),
            if (_failed)
              Text(l10n.errorCouldNotSave, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('stay-on-ride'),
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(l10n.keepRide),
        ),
        TextButton(
          key: const Key('leave-shared-ride'),
          onPressed: _busy
              ? null
              : _driving
                  ? () {
                      final router = GoRouter.of(context);
                      Navigator.pop(context);
                      router.push('/rides');
                    }
                  : _leave,
          child: Text(_driving ? l10n.myRides : l10n.leaveRide),
        ),
      ],
    );
  }
}
