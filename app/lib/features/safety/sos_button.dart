import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../l10n/language.dart';
import '../../theme/kab_colors.dart';
import '../rides/my_location.dart';
import '../rides/ride_repository.dart' show GeoPoint;
import 'phone_actions.dart';
import 'trip_safety_repository.dart';

/// The red SOS button: after one confirmation it alerts KAB's admins with the phone's
/// position (or the car's) and opens the dialler with 112.
class SosButton extends ConsumerStatefulWidget {
  const SosButton({super.key, required this.rideId, this.compact = false});

  final String rideId;

  /// A small button for the top bar, instead of a full-width one.
  final bool compact;

  @override
  ConsumerState<SosButton> createState() => _SosButtonState();
}

class _SosButtonState extends ConsumerState<SosButton> {
  bool _busy = false;

  Future<void> _press() async {
    final l10n = context.l10n;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.sosTitle),
        content: Text(l10n.sosBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.notNow)),
          TextButton(
            key: const Key('sos-confirm'),
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            child: Text(l10n.sosCall),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _busy = true);
    final phone = ref.read(phoneActionsProvider);
    final safety = ref.read(tripSafetyRepositoryProvider);
    final location = ref.read(myLocationProvider);
    // Alert KAB first (it takes a second), then call. If the alert fails, still call.
    var alerted = true;
    try {
      GeoPoint? here;
      try {
        here = (await location.find().timeout(const Duration(seconds: 5))).point;
      } catch (_) {
        here = null; // no position: the database uses the car's last one
      }
      await safety.raiseSos(rideId: widget.rideId, at: here);
    } catch (e, stack) {
      reportProblem(e, stack);
      alerted = false;
    }
    await phone.call112();
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(alerted ? l10n.sosSent : l10n.sosNotSent)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Red is kept for SOS (design guide); white text on it passes contrast in both themes.
    final style = FilledButton.styleFrom(
      backgroundColor: KabColors.red,
      foregroundColor: KabColors.white,
      minimumSize: widget.compact ? const Size(64, 40) : const Size.fromHeight(52),
    );
    return Semantics(
      button: true,
      label: l10n.sosSemantics,
      excludeSemantics: true,
      child: FilledButton(
        key: const Key('sos-button'),
        style: style,
        onPressed: _busy ? null : _press,
        child: Text(l10n.sos),
      ),
    );
  }
}
