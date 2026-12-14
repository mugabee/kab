import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../l10n/kigali_time.dart';
import '../../l10n/language.dart';
import 'money.dart';
import 'post_ride_screen.dart' show dateTimePickersProvider;
import 'ride_repository.dart';

/// The driver's upcoming rides and repeating rides. Reloaded every time the screen opens.
final myRidesProvider = FutureProvider.autoDispose<MyRides>(
  (ref) => ref.watch(rideRepositoryProvider).loadMine(),
);

/// "Mon–Fri", "Mon, Wed, Fri" or "Every day" style text for a set of weekdays.
String formatDays(Set<int> days, List<String> names, String everyDay) {
  final sorted = days.toList()..sort();
  if (sorted.length == 7) return everyDay;
  final inARow = sorted.last - sorted.first == sorted.length - 1;
  if (inARow && sorted.length >= 3) return '${names[sorted.first - 1]}–${names[sorted.last - 1]}';
  return [for (final d in sorted) names[d - 1]].join(', ');
}

List<String> _dayNames(BuildContext context) => [for (final n in context.l10n.weekdaysShort.split(',')) n.trim()];

/// "Tue 15/12/2026 · 07:00" in Kigali time.
String _when(BuildContext context, DateTime at) =>
    '${_dayNames(context)[kigaliWeekday(at) - 1]} ${formatKigaliDate(at)} · ${formatKigaliTime(at)}';

String _two(int n) => n.toString().padLeft(2, '0');

/// "Your rides": upcoming rides (tap one to change seats or time, or cancel it)
/// and repeating rides (stop one to cancel its upcoming rides too).
class MyRidesScreen extends ConsumerWidget {
  const MyRidesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final mine = ref.watch(myRidesProvider);
    return Scaffold(
      appBar: AppBar(),
      body: mine.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.errorGeneric),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () => ref.invalidate(myRidesProvider), child: Text(l10n.tryAgain)),
            ],
          ),
        ),
        data: (mine) => RefreshIndicator(
          onRefresh: () => ref.refresh(myRidesProvider.future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              Text(l10n.myRides, style: theme.textTheme.headlineMedium),
              const SizedBox(height: 24),
              if (mine.rides.isEmpty && mine.series.isEmpty) ...[
                Text(l10n.noRidesYet, key: const Key('no-rides'), style: theme.textTheme.bodyLarge),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => context.pushReplacement('/rides/new'),
                  child: Text(l10n.postRide),
                ),
              ],
              for (final ride in mine.rides) ...[
                _RideCard(ride: ride, series: _seriesOf(mine, ride)),
                const SizedBox(height: 12),
              ],
              if (mine.series.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(l10n.repeatingRides, style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                for (final series in mine.series) ...[
                  _SeriesCard(series: series, upcoming: mine.upcomingIn(series.id)),
                  const SizedBox(height: 12),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  static MySeries? _seriesOf(MyRides mine, MyRide ride) {
    for (final s in mine.series) {
      if (s.id == ride.seriesId) return s;
    }
    return null;
  }
}

/// One upcoming ride. Tap to open its options.
class _RideCard extends ConsumerWidget {
  const _RideCard({required this.ride, required this.series});

  final MyRide ride;
  final MySeries? series;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall;
    return Card(
      key: Key('ride-${ride.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openRide(context, ref, ride),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_when(context, ride.departureAt), style: muted),
              const SizedBox(height: 4),
              Text('${ride.pickupLabel} → ${ride.dropoffLabel}', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(l10n.seatsCount(ride.seats)),
                  Text(
                    formatRwf(ride.tripFare),
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.secondary, fontWeight: FontWeight.w600),
                  ),
                  if (series != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.repeat, size: 16, color: muted?.color),
                        const SizedBox(width: 4),
                        // Flexible: with large text the days wrap instead of running off the card.
                        Flexible(
                          child: Text(l10n.everyDays(formatDays(series!.days, _dayNames(context), l10n.everyDay)),
                              style: muted),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What happened in the ride sheet, so the list can say so and reload.
enum _RideOutcome { saved, cancelled }

Future<void> _openRide(BuildContext context, WidgetRef ref, MyRide ride) async {
  final minNotice = ref.read(myRidesProvider).value?.minNoticeMinutes ?? 30;
  final outcome = await showModalBottomSheet<_RideOutcome>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _RideSheet(ride: ride, minNoticeMinutes: minNotice),
  );
  if (outcome == null || !context.mounted) return;
  final l10n = context.l10n;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(outcome == _RideOutcome.saved ? l10n.rideSaved : l10n.rideCancelled)),
  );
  ref.invalidate(myRidesProvider);
}

/// Change seats (and the time, for a one-off ride), or cancel the ride.
class _RideSheet extends ConsumerStatefulWidget {
  const _RideSheet({required this.ride, required this.minNoticeMinutes});

  final MyRide ride;
  final int minNoticeMinutes;

  @override
  ConsumerState<_RideSheet> createState() => _RideSheetState();
}

class _RideSheetState extends ConsumerState<_RideSheet> {
  late int _seats = widget.ride.seats;
  late DateTime _departure = widget.ride.departureAt; // UTC
  bool _busy = false;
  String? _error;

  MyRide get _ride => widget.ride;
  bool get _changed => _seats != _ride.seats || _departure != _ride.departureAt;

  Future<void> _pickDate() async {
    final today = nowInKigali();
    final first = DateTime(today.year, today.month, today.day);
    final shown = _departure.add(const Duration(hours: 2)); // Kigali wall clock
    final current = DateTime(shown.year, shown.month, shown.day);
    final picked = await ref.read(dateTimePickersProvider).date(
      context,
      initial: current.isBefore(first) ? first : current,
      first: first,
      last: first.add(const Duration(days: 30)),
    );
    if (picked != null) setState(() => _departure = kigaliToUtc(picked, shown.hour, shown.minute));
  }

  Future<void> _pickTime() async {
    final shown = _departure.add(const Duration(hours: 2));
    final picked = await ref.read(dateTimePickersProvider).time(
      context,
      initial: TimeOfDay(hour: shown.hour, minute: shown.minute),
    );
    if (picked != null) {
      setState(() => _departure = kigaliToUtc(DateTime(shown.year, shown.month, shown.day), picked.hour, picked.minute));
    }
  }

  Future<void> _run(Future<void> Function() action, _RideOutcome outcome) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) Navigator.of(context).pop(outcome);
    } catch (e) {
      if (!mounted) return;
      final l10n = context.l10n;
      setState(() {
        _busy = false;
        _error = switch (e is PostgrestException ? postRideProblem(e) : PostRideProblem.other) {
          PostRideProblem.tooSoon => l10n.departureTooSoon(widget.minNoticeMinutes),
          PostRideProblem.tooManySeats => l10n.tooManySeats(_ride.carSeats),
          _ => l10n.errorGeneric,
        };
      });
    }
  }

  Future<void> _save() => _run(
        () => ref.read(rideRepositoryProvider).updateRide(
              _ride.id,
              seats: _seats,
              departureAt: _departure != _ride.departureAt ? _departure : null,
            ),
        _RideOutcome.saved,
      );

  Future<void> _cancel() async {
    final l10n = context.l10n;
    final sure = await _confirm(
      context,
      title: l10n.cancelRideQuestion,
      body: l10n.cancelRideBody,
      keep: l10n.keepRide,
      go: l10n.cancelRide,
      goKey: 'confirm-cancel-ride',
    );
    if (sure) await _run(() => ref.read(rideRepositoryProvider).cancelRide(_ride.id), _RideOutcome.cancelled);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${_ride.pickupLabel} → ${_ride.dropoffLabel}', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(_when(context, _departure), key: const Key('sheet-when'), style: theme.textTheme.bodySmall),
            const SizedBox(height: 20),

            // When: one-off rides only. Moving one day of a repeating ride would make
            // the nightly job add that day again at the old time.
            if (_ride.repeats)
              Text(l10n.seriesTimeNote, key: const Key('series-time-note'), style: theme.textTheme.bodySmall)
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('edit-date'),
                      onPressed: _busy ? null : _pickDate,
                      icon: const Icon(Icons.calendar_today_outlined),
                      label: Text(formatKigaliDate(_departure)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('edit-time'),
                      onPressed: _busy ? null : _pickTime,
                      icon: const Icon(Icons.schedule),
                      label: Text(formatKigaliTime(_departure)),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(child: Text(l10n.seatsOffered)),
                IconButton.outlined(
                  key: const Key('edit-seats-minus'),
                  onPressed: !_busy && _seats > 1 ? () => setState(() => _seats--) : null,
                  icon: const Icon(Icons.remove),
                ),
                SizedBox(
                  width: 40,
                  child: Text('$_seats', key: const Key('edit-seats-value'), textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
                ),
                IconButton.outlined(
                  key: const Key('edit-seats-plus'),
                  onPressed: !_busy && _seats < _ride.carSeats ? () => setState(() => _seats++) : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),

            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, key: const Key('sheet-error'), style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('save-ride'),
              onPressed: _busy || !_changed ? null : _save,
              child: Text(l10n.saveChanges),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('cancel-ride'),
              style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
              onPressed: _busy ? null : _cancel,
              child: Text(l10n.cancelRide),
            ),
          ],
        ),
      ),
    );
  }
}

/// A repeating ride, with a button to stop it.
class _SeriesCard extends ConsumerStatefulWidget {
  const _SeriesCard({required this.series, required this.upcoming});

  final MySeries series;
  final int upcoming; // its rides still to come, cancelled when it stops

  @override
  ConsumerState<_SeriesCard> createState() => _SeriesCardState();
}

class _SeriesCardState extends ConsumerState<_SeriesCard> {
  bool _busy = false;

  Future<void> _stop() async {
    final l10n = context.l10n;
    final sure = await _confirm(
      context,
      title: l10n.stopSeriesQuestion,
      body: l10n.stopSeriesBody(widget.upcoming),
      keep: l10n.keepSeries,
      go: l10n.stopSeries,
      goKey: 'confirm-stop-series',
    );
    if (!sure || !mounted) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(rideRepositoryProvider).stopSeries(widget.series.id);
      messenger.showSnackBar(SnackBar(content: Text(l10n.seriesStopped)));
      ref.invalidate(myRidesProvider);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final s = widget.series;
    final days = formatDays(s.days, _dayNames(context), l10n.everyDay);
    return Card(
      key: Key('series-${s.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${s.pickupLabel} → ${s.dropoffLabel}', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text('$days · ${_two(s.hour)}:${_two(s.minute)}', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            TextButton(
              key: Key('stop-series-${s.id}'),
              style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
              onPressed: _busy ? null : _stop,
              child: Text(l10n.stopSeries),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Are you sure?" for actions that can't be undone. True if the driver goes ahead.
Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String keep,
  required String go,
  required String goKey,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(keep)),
        TextButton(
          key: Key(goKey),
          style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(go),
        ),
      ],
    ),
  );
  return answer ?? false;
}
