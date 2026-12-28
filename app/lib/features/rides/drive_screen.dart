import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../l10n/kigali_time.dart';
import '../chat/chat_icon.dart';
import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';
import '../profile/avatar.dart';
import '../ratings/rating_widgets.dart';
import '../safety/sos_button.dart';
import '../safety/trip_safety_repository.dart';
import 'money.dart';
import 'ride_repository.dart';
import 'ride_time.dart';

/// One ride's trip screen. Reloaded after every step.
final driveTripProvider = FutureProvider.autoDispose.family<DriveTrip, String>(
  (ref, rideId) => ref.watch(rideRepositoryProvider).driveTrip(rideId),
);

/// The trip day, for the driver: Start trip → board each rider with their PIN → End trip →
/// mark each payment. The database checks every step (see the trip_day migration).
class DriveScreen extends ConsumerStatefulWidget {
  const DriveScreen({super.key, required this.rideId});

  final String rideId;

  @override
  ConsumerState<DriveScreen> createState() => _DriveScreenState();
}

class _DriveScreenState extends ConsumerState<DriveScreen> {
  bool _busy = false;

  // While the trip is under way, this screen sends the car's position for the riders.
  StreamSubscription<GeoPoint>? _tracking;
  bool? _sharing; // null: not tried yet; false: no location permission or GPS off

  /// Starts sending the car's position when the trip is under way; stops when it is not.
  void _track(TripStage stage) {
    if (stage == TripStage.inProgress) {
      if (_sharing == null) _startTracking();
    } else if (_tracking != null) {
      _tracking!.cancel();
      _tracking = null;
    }
  }

  Future<void> _startTracking() async {
    _sharing = false; // no second attempt while this one runs
    final tracker = ref.read(carTrackerProvider);
    final safety = ref.read(tripSafetyRepositoryProvider);
    final ok = await tracker.ready();
    if (!mounted) return;
    setState(() => _sharing = ok);
    if (!ok) return;
    _tracking = tracker.positions().listen(
      // A missed update is fine: the next one follows a few seconds later.
      (p) => safety.sendCarPosition(widget.rideId, p).catchError((Object _) {}),
      onError: (Object _) {},
    );
  }

  @override
  void dispose() {
    _tracking?.cancel();
    super.dispose();
  }

  /// Runs a step, shows [done] (if any), then reloads the trip.
  Future<void> _step(Future<void> Function() action, {String? done}) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.l10n.errorGeneric;
    try {
      await action();
      if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e, stack) {
      reportProblem(e, stack);
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    } finally {
      ref.invalidate(driveTripProvider(widget.rideId));
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _start() =>
      _step(() => ref.read(rideRepositoryProvider).startRide(widget.rideId));

  Future<void> _end() async {
    final l10n = context.l10n;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.endTripQuestion),
        content: Text(l10n.endTripBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.keepDriving),
          ),
          TextButton(
            key: const Key('confirm-end-trip'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.endTrip),
          ),
        ],
      ),
    );
    if (sure == true) {
      await _step(
        () => ref.read(rideRepositoryProvider).endRide(widget.rideId),
      );
    }
  }

  Future<void> _board(RideRider rider) async {
    // No snackbar afterwards: the row already says "On board", and a snackbar would
    // cover the End trip button for a few seconds.
    await showDialog<bool>(
      context: context,
      builder: (_) => _PinDialog(rider: rider),
    );
    ref.invalidate(driveTripProvider(widget.rideId));
  }

  Future<void> _rate(DriveTrip t, RideRider rider) async {
    final stars = await showRateSheet(
      context,
      rideId: t.rideId,
      personId: rider.riderId,
      firstName: rider.firstName,
    );
    if (stars != null) ref.invalidate(driveTripProvider(widget.rideId));
  }

  Future<void> _paid(RideRider rider, String method) => _step(
    () => ref
        .read(rideRepositoryProvider)
        .confirmPayment(rider.bookingId, method),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final trip = ref.watch(driveTripProvider(widget.rideId));
    final t = trip.value;
    final chat = IconButton(
      key: const Key('drive-chat'),
      tooltip: l10n.groupChat,
      onPressed: t == null
          ? null
          : () => context.push(
              '/chat/${t.rideId}',
              extra: '${t.pickupLabel} → ${t.dropoffLabel}',
            ),
      icon: t == null ? const Icon(Icons.chat_bubble_outline) : ChatIcon(rideId: t.rideId),
    );

    if (t == null) {
      return KabScreen(
        title: l10n.tripTitle,
        children: [
          if (trip.hasError)
            Text(l10n.errorGeneric)
          else
            const Center(child: CircularProgressIndicator()),
        ],
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _track(t.stage);
    });

    final Widget? mainButton = switch (t.stage) {
      TripStage.scheduled => FilledButton(
        key: const Key('start-trip'),
        onPressed: _busy || !t.canStart ? null : _start,
        child: Text(l10n.startTrip),
      ),
      TripStage.inProgress => FilledButton(
        key: const Key('end-trip'),
        onPressed: _busy ? null : _end,
        child: Text(l10n.endTrip),
      ),
      TripStage.completed => null,
    };

    return KabScreen(
      label: switch (t.stage) {
        TripStage.scheduled => l10n.tripStageScheduled,
        TripStage.inProgress => l10n.tripStageInProgress,
        TripStage.completed => l10n.tripStageCompleted,
      },
      title: l10n.tripTitle,
      actions: [
        if (t.stage == TripStage.inProgress) ...[
          SosButton(rideId: t.rideId, compact: true),
          const SizedBox(width: 8),
        ],
        chat,
      ],
      onRefresh: () => ref.refresh(driveTripProvider(widget.rideId).future),
      mainButton: mainButton,
      children: [
        Text(
          '${t.pickupLabel} → ${t.dropoffLabel}',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          rideWhen(context, t.departureAt),
          style: theme.textTheme.bodySmall,
        ),
        if (t.stage == TripStage.inProgress) ...[
          const SizedBox(height: 12),
          if (_sharing == false)
            Row(
              children: [
                Expanded(child: Text(l10n.carSharingOff, key: const Key('car-sharing-off'))),
                TextButton(
                  onPressed: () => setState(() => _sharing = null),
                  child: Text(l10n.tryAgain),
                ),
              ],
            )
          else
            Text(
              l10n.carSharingOn,
              key: const Key('car-sharing-on'),
              style: theme.textTheme.bodySmall,
            ),
        ],
        if (t.stage == TripStage.scheduled && !t.canStart) ...[
          const SizedBox(height: 12),
          Text(
            l10n.startFrom(formatKigaliTime(t.canStartAt)),
            key: const Key('start-from'),
          ),
        ],
        if (t.stage == TripStage.completed) ...[
          const SizedBox(height: 12),
          Text(
            // What this trip charged, not today's setting: a trip that ended before
            // the setting changed keeps its own shares.
            t.riders.any((r) => (r.finalShare ?? 0) > 0)
                ? l10n.tripEndedNote
                : l10n.freeDuringBeta,
            key: const Key('trip-ended-note'),
          ),
        ],
        const SizedBox(height: 20),
        if (t.riders.isEmpty)
          Text(l10n.noRidersOnTrip, key: const Key('no-riders-on-trip'))
        else
          for (final rider in t.riders) ...[
            _RiderRow(
              rider: rider,
              stage: t.stage,
              busy: _busy,
              onBoard: () => _board(rider),
              onPaid: (method) => _paid(rider, method),
              onRate: () => _rate(t, rider),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

/// A rider on the trip screen, with what the driver can do for them at this stage.
class _RiderRow extends StatelessWidget {
  const _RiderRow({
    required this.rider,
    required this.stage,
    required this.busy,
    required this.onBoard,
    required this.onPaid,
    required this.onRate,
  });

  final RideRider rider;
  final TripStage stage;
  final bool busy;
  final VoidCallback onBoard;
  final void Function(String method) onPaid;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall;
    final money = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.secondary,
      fontWeight: FontWeight.w600,
    );

    final Widget status = switch (stage) {
      TripStage.scheduled => Text(
        l10n.riderShare(formatRwf(rider.share)),
        style: money,
      ),
      TripStage.inProgress when rider.boarded => _Done(text: l10n.onBoard),
      TripStage.inProgress when rider.pinLocked => Text(
        l10n.pinLocked,
        style: TextStyle(color: theme.colorScheme.error),
      ),
      TripStage.inProgress => OutlinedButton(
        key: Key('board-${rider.bookingId}'),
        onPressed: busy ? null : onBoard,
        child: Text(l10n.boardRider),
      ),
      TripStage.completed when !rider.boarded => Text(
        l10n.notBoarded,
        style: muted,
      ),
      TripStage.completed when rider.paidMethod != null => _Done(
        text: l10n.paidBy(
          switch (rider.paidMethod) { 'momo' => l10n.payMomo, 'bank' => l10n.payBank, _ => l10n.payCash },
        ),
      ),
      TripStage.completed when (rider.finalShare ?? 0) == 0 => _Done(
        text: l10n.onBoard,
      ),
      TripStage.completed => Text(formatRwf(rider.finalShare!), style: money),
    };

    return Card(
      key: Key('trip-rider-${rider.bookingId}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Avatar(
                  photoPath: rider.photoPath,
                  name: rider.firstName,
                  radius: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rider.seats > 1 ? l10n.riderWithSeats(rider.firstName, rider.seats) : rider.firstName,
                        key: Key('drive-rider-name-${rider.bookingId}'),
                        style: theme.textTheme.bodyLarge,
                      ),
                      RatingLabel(
                        average: rider.rating,
                        count: rider.ratingCount,
                      ),
                    ],
                  ),
                ),
                // Flexible: at large text sizes the status wraps instead of overflowing.
                Flexible(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: status,
                  ),
                ),
              ],
            ),
            // The trip ended and this rider still owes their share: the driver marks how they paid.
            if (stage == TripStage.completed && rider.owes) ...[
              // The rider tapped "I've paid": a hint for the driver, who still checks and confirms.
              if (rider.riderPaidMethod != null) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.riderSaysPaid(
                    rider.firstName,
                    switch (rider.riderPaidMethod) { 'momo' => l10n.payMomo, 'bank' => l10n.payBank, _ => l10n.payCash },
                  ),
                  key: Key('rider-says-paid-${rider.bookingId}'),
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.secondary),
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    key: Key('paid-momo-${rider.bookingId}'),
                    onPressed: busy ? null : () => onPaid('momo'),
                    child: Text(l10n.markPaidMomo),
                  ),
                  OutlinedButton(
                    key: Key('paid-bank-${rider.bookingId}'),
                    onPressed: busy ? null : () => onPaid('bank'),
                    child: Text(l10n.markPaidBank),
                  ),
                  OutlinedButton(
                    key: Key('paid-cash-${rider.bookingId}'),
                    onPressed: busy ? null : () => onPaid('cash'),
                    child: Text(l10n.markPaidCash),
                  ),
                ],
              ),
            ],
            // After the trip, the driver rates each rider who was on board, once.
            if (stage == TripStage.completed && rider.boarded) ...[
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: rider.myStars == null
                    ? OutlinedButton.icon(
                        key: Key('rate-${rider.bookingId}'),
                        onPressed: busy ? null : onRate,
                        icon: const Icon(Icons.star_outline_rounded),
                        label: Text(l10n.ratePerson(rider.firstName)),
                      )
                    : Text(
                        l10n.youRated(rider.myStars!),
                        key: Key('rated-${rider.bookingId}'),
                        style: muted,
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.check_circle_outline,
          size: 18,
          color: theme.colorScheme.secondary,
        ),
        const SizedBox(width: 4),
        Flexible(child: Text(text)),
      ],
    );
  }
}

/// The driver types the 4-digit PIN the rider shows. Pops true when the rider is on board.
class _PinDialog extends ConsumerStatefulWidget {
  const _PinDialog({required this.rider});

  final RideRider rider;

  @override
  ConsumerState<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends ConsumerState<_PinDialog> {
  final _pin = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final l10n = context.l10n;
    final name = widget.rider.firstName;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(rideRepositoryProvider)
          .boardRider(widget.rider.bookingId, _pin.text);
      if (!mounted) return;
      switch (result) {
        case BoardResult.boarded:
          Navigator.pop(context, true);
          return;
        case BoardResult.wrongPin:
          _error = l10n.wrongPin(name);
        case BoardResult.locked:
          _error = l10n.pinLockedNote(name);
      }
    } catch (e, stack) {
      reportProblem(e, stack);
      _error = l10n.errorGeneric;
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _pin.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = widget.rider.firstName;
    return AlertDialog(
      title: Text(l10n.boardTitle(name)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.boardHint(name)),
          const SizedBox(height: 12),
          TextField(
            key: const Key('pin-field'),
            controller: _pin,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 4,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(letterSpacing: 8),
            decoration: InputDecoration(
              labelText: l10n.pinField,
              errorText: _error,
              errorMaxLines: 3,
            ),
            // Typing again clears an old "Wrong PIN" message.
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: (_) =>
                _pin.text.length == 4 && !_busy ? _check() : null,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.cancel),
        ),
        TextButton(
          key: const Key('board-confirm'),
          onPressed: _pin.text.length == 4 && !_busy ? _check : null,
          child: Text(l10n.boardRider),
        ),
      ],
    );
  }
}
