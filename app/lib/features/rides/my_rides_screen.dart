import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../crash/crash_reports.dart';
import '../chat/chat_icon.dart';
import '../../l10n/kigali_time.dart';
import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';
import '../profile/avatar.dart';
import '../ratings/rating_widgets.dart';
import 'money.dart';
import '../driver/commission_repository.dart' show owedFromError;
import 'post_ride_screen.dart' show WeekdayChips, dateTimePickersProvider;
import 'ride_repository.dart';
import 'ride_time.dart';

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
String _when(BuildContext context, DateTime at) => rideWhen(context, at);

String _two(int n) => n.toString().padLeft(2, '0');

/// Riders asking to join a ride, for its sheet.
final rideRequestsProvider = FutureProvider.autoDispose.family<List<JoinRequest>, String>(
  (ref, rideId) => ref.watch(rideRepositoryProvider).requestsFor(rideId),
);

/// The riders who joined a ride, for its sheet.
final rideRidersProvider = FutureProvider.autoDispose.family<List<RideRider>, String>(
  (ref, rideId) => ref.watch(rideRepositoryProvider).ridersOf(rideId),
);

/// "Your rides": upcoming rides (tap one to change seats or time, or cancel it)
/// and repeating rides (stop one to cancel its upcoming rides too).
class MyRidesScreen extends ConsumerWidget {
  const MyRidesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final mine = ref.watch(myRidesProvider);
    // The main action of this screen: always at the bottom.
    final postRide = FilledButton(
      key: const Key('my-rides-post-ride'),
      onPressed: () => context.pushReplacement('/rides/new'),
      child: Text(l10n.postRide),
    );
    return mine.when(
      loading: () => KabScreen(title: l10n.myRides, children: const [Center(child: CircularProgressIndicator())]),
      error: (_, _) => KabScreen(
        title: l10n.myRides,
        children: [
          Text(l10n.errorGeneric),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(onPressed: () => ref.invalidate(myRidesProvider), child: Text(l10n.tryAgain)),
          ),
        ],
      ),
      data: (mine) => KabScreen(
        title: l10n.myRides,
        onRefresh: () => ref.refresh(myRidesProvider.future),
        mainButton: postRide,
        children: [
          if (mine.rides.isEmpty && mine.series.isEmpty)
            Text(l10n.noRidesYet, key: const Key('no-rides'), style: theme.textTheme.bodyLarge),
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
        // A started or finished trip opens its trip screen; an upcoming ride opens its options.
        onTap: () async {
          if (ride.stage == TripStage.scheduled) return _openRide(context, ref, ride);
          await context.push('/drive/${ride.id}');
          ref.invalidate(myRidesProvider);
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(_when(context, ride.departureAt), style: muted)),
                  if (ride.stage != TripStage.scheduled || ride.canStart)
                    Text(
                      switch (ride.stage) {
                        TripStage.inProgress => l10n.inProgressChip,
                        TripStage.completed => l10n.endedChip,
                        TripStage.scheduled => l10n.canStartChip,
                      },
                      key: Key('ride-stage-${ride.id}'),
                      style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.secondary),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text('${ride.pickupLabel} → ${ride.dropoffLabel}', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    ride.seatsBooked > 0 ? l10n.seatsTaken(ride.seatsBooked, ride.seats) : l10n.seatsCount(ride.seats),
                    key: Key('ride-seats-${ride.id}'),
                  ),
                  if (ride.requestsWaiting > 0)
                    Text(
                      l10n.requestsWaiting(ride.requestsWaiting),
                      key: Key('ride-requests-${ride.id}'),
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.secondary, fontWeight: FontWeight.w600),
                    ),
                  Text(
                    l10n.myRideFuel(formatRwf(ride.fuelCost)),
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
enum _RideOutcome { saved, cancelled, openTrip }

Future<void> _openRide(BuildContext context, WidgetRef ref, MyRide ride) async {
  final minNotice = ref.read(myRidesProvider).value?.minNoticeMinutes ?? 30;
  final outcome = await showModalBottomSheet<_RideOutcome>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _RideSheet(ride: ride, minNoticeMinutes: minNotice),
  );
  if (outcome == null || !context.mounted) return;
  if (outcome == _RideOutcome.openTrip) {
    // Open the trip screen from here, so the list reloads when the driver comes back.
    await context.push('/drive/${ride.id}');
    ref.invalidate(myRidesProvider);
    return;
  }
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
    } catch (e, stack) {
      reportProblem(e, stack);
      if (!mounted) return;
      final l10n = context.l10n;
      setState(() {
        _busy = false;
        _error = switch (e is PostgrestException ? postRideProblem(e) : PostRideProblem.other) {
          PostRideProblem.tooSoon => l10n.departureTooSoon(widget.minNoticeMinutes),
          PostRideProblem.tooManySeats => l10n.tooManySeats(_ride.carSeats),
          PostRideProblem.fewerThanBooked => l10n.fewerSeatsThanRiders(_ride.seatsBooked),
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
      body: _ride.seatsBooked > 0 ? '${l10n.cancelRideBody} ${l10n.cancelRideRidersNote}' : l10n.cancelRideBody,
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

            // Trip day: from a few minutes before departure, the driver can start the trip.
            if (_ride.canStart) ...[
              FilledButton.icon(
                key: const Key('open-trip'),
                onPressed: () => Navigator.of(context).pop(_RideOutcome.openTrip),
                icon: const Icon(Icons.directions_car_outlined),
                label: Text(l10n.startTrip),
              ),
              const SizedBox(height: 20),
            ],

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
                  // Never fewer seats than riders who have joined (the database refuses too).
                  onPressed: !_busy && _seats > 1 && _seats > _ride.seatsBooked ? () => setState(() => _seats--) : null,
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

            if (_ride.requestsWaiting > 0) ...[
              const SizedBox(height: 20),
              Text(l10n.askingToJoin, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              _RequestsList(rideId: _ride.id),
            ],

            if (_ride.seatsBooked > 0) ...[
              const SizedBox(height: 20),
              Text(l10n.ridersJoined, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              _RidersList(rideId: _ride.id),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  key: const Key('ride-chat'),
                  onPressed: () =>
                      context.push('/chat/${_ride.id}', extra: '${_ride.pickupLabel} → ${_ride.dropoffLabel}'),
                  icon: ChatIcon(rideId: _ride.id),
                  label: Text(l10n.groupChat),
                ),
              ),
            ],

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

/// First name, photo and fuel share of each rider who joined. No phone numbers, no PINs.
/// Riders asking to join: Accept gives them a booking and a PIN; Decline tells them.
class _RequestsList extends ConsumerStatefulWidget {
  const _RequestsList({required this.rideId});

  final String rideId;

  @override
  ConsumerState<_RequestsList> createState() => _RequestsListState();
}

class _RequestsListState extends ConsumerState<_RequestsList> {
  bool _busy = false;

  Future<void> _decide(JoinRequest request, bool accept) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(rideRepositoryProvider).decideRequest(request.id, accept: accept);
      messenger.showSnackBar(SnackBar(
        content: Text(accept ? l10n.requestAcceptedNote(request.firstName) : l10n.requestDeclinedDone(request.firstName)),
      ));
      ref.invalidate(rideRequestsProvider(widget.rideId));
      ref.invalidate(rideRidersProvider(widget.rideId));
      ref.invalidate(myRidesProvider);
      // The sheet shows the ride as it was opened: close it so the new seats show.
      if (accept && mounted) Navigator.of(context).pop();
    } catch (e, stack) {
      reportProblem(e, stack);
      final left = e is PostgrestException && e.message.contains('seats left');
      messenger.showSnackBar(SnackBar(content: Text(left ? l10n.requestNoSeats : l10n.errorGeneric)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return ref.watch(rideRequestsProvider(widget.rideId)).when(
          loading: () => const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator())),
          error: (_, _) => Text(l10n.errorGeneric),
          data: (requests) => Column(
            children: [
              for (final q in requests)
                Padding(
                  key: Key('join-request-${q.id}'),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Avatar(photoPath: q.photoPath, name: q.firstName, radius: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(q.seats > 1 ? l10n.riderWithSeats(q.firstName, q.seats) : q.firstName,
                                    style: theme.textTheme.bodyLarge),
                                RatingLabel(average: q.rating, count: q.ratingCount),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            key: Key('decline-${q.id}'),
                            onPressed: _busy ? null : () => _decide(q, false),
                            child: Text(l10n.declineRequest),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            key: Key('accept-${q.id}'),
                            onPressed: _busy ? null : () => _decide(q, true),
                            child: Text(l10n.acceptRequest),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
  }
}

class _RidersList extends ConsumerWidget {
  const _RidersList({required this.rideId});

  final String rideId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return ref.watch(rideRidersProvider(rideId)).when(
          loading: () => const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator())),
          error: (_, _) => Text(l10n.errorGeneric),
          data: (riders) => riders.isEmpty
              ? Text(l10n.noRidersYet, style: theme.textTheme.bodyMedium)
              : Column(
                  children: [
                    for (final rider in riders)
                      Padding(
                        key: Key('rider-${rider.bookingId}'),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Avatar(photoPath: rider.photoPath, name: rider.firstName, radius: 20),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                rider.seats > 1 ? l10n.riderWithSeats(rider.firstName, rider.seats) : rider.firstName,
                                style: theme.textTheme.bodyLarge,
                              ),
                            ),
                            Text(
                              l10n.riderShare(formatRwf(rider.share)),
                              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.secondary),
                            ),
                          ],
                        ),
                      ),
                  ],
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
    } catch (e, stack) {
      reportProblem(e, stack);
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final kept = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SeriesSheet(series: widget.series),
    );
    if (kept == null) return;
    messenger.showSnackBar(SnackBar(content: Text(kept == 0 ? l10n.seriesUpdated : l10n.seriesUpdatedKept(kept))));
    ref.invalidate(myRidesProvider);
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
              key: Key('edit-series-${s.id}'),
              onPressed: _busy ? null : _edit,
              child: Text(l10n.editSeries),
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

/// Editing a repeating ride: its days, time and seats. Upcoming rides nobody joined move to
/// the new schedule; rides riders joined keep their time (the database decides).
/// Pops with how many joined rides kept their old time.
class _SeriesSheet extends ConsumerStatefulWidget {
  const _SeriesSheet({required this.series});

  final MySeries series;

  @override
  ConsumerState<_SeriesSheet> createState() => _SeriesSheetState();
}

class _SeriesSheetState extends ConsumerState<_SeriesSheet> {
  late Set<int> _days = Set.of(widget.series.days);
  late int _hour = widget.series.hour;
  late int _minute = widget.series.minute;
  late int _seats = widget.series.seats.clamp(1, widget.series.carSeats);
  bool _busy = false;
  String? _error;

  MySeries get _s => widget.series;
  bool get _changed =>
      !(_days.length == _s.days.length && _days.containsAll(_s.days)) ||
      _hour != _s.hour ||
      _minute != _s.minute ||
      _seats != _s.seats;

  Future<void> _pickTime() async {
    final picked = await ref.read(dateTimePickersProvider).time(context, initial: TimeOfDay(hour: _hour, minute: _minute));
    if (picked != null) {
      setState(() {
        _hour = picked.hour;
        _minute = picked.minute;
      });
    }
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    if (_days.isEmpty) {
      setState(() => _error = l10n.daysRequired);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final kept = await ref
          .read(rideRepositoryProvider)
          .updateSeries(_s.id, days: _days, hour: _hour, minute: _minute, seats: _seats);
      if (mounted) Navigator.of(context).pop(kept);
    } catch (e, stack) {
      reportProblem(e, stack);
      if (!mounted) return;
      final owed = owedFromError(e);
      setState(() {
        _busy = false;
        _error = owed != null
            ? l10n.commissionBlocked(formatRwf(owed))
            : switch (postRideProblem(e)) {
                PostRideProblem.tooManySeats => l10n.tooManySeats(_s.carSeats),
                _ => l10n.errorGeneric,
              };
      });
    }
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
            Text('${_s.pickupLabel} → ${_s.dropoffLabel}', style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            Text(l10n.repeatOn, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            WeekdayChips(days: _days, onChanged: (days) => setState(() => _days = days)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: Text(l10n.departureTimeLabel, style: theme.textTheme.titleMedium)),
                OutlinedButton.icon(
                  key: const Key('series-time'),
                  onPressed: _busy ? null : _pickTime,
                  icon: const Icon(Icons.schedule_outlined),
                  label: Text('${_two(_hour)}:${_two(_minute)}'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: Text(l10n.seatsOffered, style: theme.textTheme.titleMedium)),
                IconButton(
                  key: const Key('series-seats-minus'),
                  onPressed: _seats > 1 ? () => setState(() => _seats--) : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                SizedBox(
                  width: 32,
                  child: Text('$_seats', key: const Key('series-seats-value'), textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
                ),
                IconButton(
                  key: const Key('series-seats-plus'),
                  onPressed: _seats < _s.carSeats ? () => setState(() => _seats++) : null,
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(l10n.seriesEditNote, style: theme.textTheme.bodySmall),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, key: const Key('series-error'), style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('series-save'),
              onPressed: _busy || !_changed ? null : _save,
              child: _busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l10n.saveChanges),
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
