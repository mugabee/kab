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
import '../rides/money.dart';
import '../rides/ride_time.dart';
import 'pay_options.dart';
import 'ride_widgets.dart';
import 'trip_repository.dart';

/// "Your trips": the rides the rider has joined. Upcoming ones show the boarding PIN,
/// the driver, car and plate, and the rider's fuel share; the rider can leave before departure.
class MyTripsScreen extends ConsumerWidget {
  const MyTripsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final bookings = ref.watch(myBookingsProvider);
    // Requests to drivers who approve each rider: shown first while they wait.
    final requests = ref.watch(myRequestsProvider).value ?? const <RideRequest>[];
    final requestCards = [
      if (requests.isNotEmpty) ...[
        Text(l10n.yourRequests, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final r in requests) ...[
          _RequestCard(request: r),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 12),
      ],
    ];
    return KabScreen(
      title: l10n.yourTrips,
      onRefresh: () {
        ref.invalidate(myRequestsProvider);
        return ref.refresh(myBookingsProvider.future);
      },
      children: switch (bookings) {
        AsyncData(:final value) when value.isEmpty && requests.isEmpty => [
          Text(
            l10n.noTripsYet,
            key: const Key('no-trips'),
            style: theme.textTheme.bodyLarge,
          ),
        ],
        AsyncData(:final value) => () {
          final upcoming = value.where((b) => b.upcoming).toList()
            ..sort((a, b) => a.departureAt.compareTo(b.departureAt));
          final earlier = value.where((b) => !b.upcoming).toList();
          return [
            ...requestCards,
            if (upcoming.isNotEmpty) ...[
              Text(l10n.upcomingTrips, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final b in upcoming) ...[
                _TripCard(booking: b),
                const SizedBox(height: 12),
              ],
            ],
            if (earlier.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(l10n.pastTrips, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final b in earlier) ...[
                _TripCard(booking: b),
                const SizedBox(height: 12),
              ],
            ],
          ];
        }(),
        AsyncError() => [
          Text(l10n.errorGeneric),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              onPressed: () => ref.invalidate(myBookingsProvider),
              child: Text(l10n.tryAgain),
            ),
          ),
        ],
        _ => [
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          ),
        ],
      },
    );
  }
}

/// A request to join a ride: waiting for the driver (the rider can withdraw it), declined,
/// or closed because the ride left or was cancelled.
class _RequestCard extends ConsumerStatefulWidget {
  const _RequestCard({required this.request});

  final RideRequest request;

  @override
  ConsumerState<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends ConsumerState<_RequestCard> {
  bool _busy = false;

  Future<void> _withdraw() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(tripRepositoryProvider).withdrawRequest(widget.request.id);
      messenger.showSnackBar(SnackBar(content: Text(l10n.requestWithdrawn)));
      ref.invalidate(myRequestsProvider);
    } catch (e, stack) {
      reportProblem(e, stack);
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final r = widget.request;
    return Card(
      key: Key('request-${r.id}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rideWhen(context, r.departureAt), style: muted),
            const SizedBox(height: 2),
            Text('${r.pickupLabel} → ${r.dropoffLabel}', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Row(
              children: [
                Avatar(photoPath: r.driverPhotoPath, name: r.driverFirstName, radius: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    switch (r.status) {
                      RequestStatus.pending => l10n.requestWaiting(r.driverFirstName),
                      RequestStatus.declined => l10n.requestDeclinedNote(r.driverFirstName),
                      RequestStatus.closed => l10n.requestClosedNote,
                    },
                    key: Key('request-status-${r.id}'),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
            if (r.status == RequestStatus.pending) ...[
              const SizedBox(height: 8),
              Text(
                r.seats > 1
                    ? l10n.requestAtMostSeats(formatRwf(r.quotedTotal), r.seats)
                    : l10n.requestAtMost(formatRwf(r.quotedTotal)),
                style: muted,
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  key: Key('withdraw-${r.id}'),
                  onPressed: _busy ? null : _withdraw,
                  child: Text(l10n.withdrawRequest),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TripCard extends ConsumerStatefulWidget {
  const _TripCard({required this.booking});

  final MyBooking booking;

  @override
  ConsumerState<_TripCard> createState() => _TripCardState();
}

class _TripCardState extends ConsumerState<_TripCard> {
  Future<void> _rate() async {
    final stars = await showRateSheet(
      context,
      rideId: _b.rideId,
      personId: _b.driverId,
      firstName: _b.driverFirstName,
    );
    if (stars != null) ref.invalidate(myBookingsProvider);
  }

  bool _leaving = false;

  MyBooking get _b => widget.booking;

  Future<void> _leave() async {
    final l10n = context.l10n;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.leaveRideQuestion),
        content: Text(l10n.leaveRideBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.keepSeat),
          ),
          TextButton(
            key: const Key('confirm-leave'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.leaveRide),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _leaving = true);
    try {
      await ref.read(tripRepositoryProvider).leave(_b.bookingId);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.rideLeft)));
      ref.invalidate(myBookingsProvider);
    } catch (e, stack) {
      reportProblem(e, stack);
      if (!mounted) return;
      setState(() => _leaving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.errorCouldNotSave)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final upcoming = _b.upcoming;
    return Card(
      key: Key('trip-${_b.bookingId}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rideWhen(context, _b.departureAt), style: muted),
            const SizedBox(height: 2),
            Text(
              '${_b.pickupLabel} → ${_b.dropoffLabel}',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            // Tapping the driver opens their profile page.
            InkWell(
              key: Key('trip-driver-${_b.bookingId}'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => context.push('/person/${_b.driverId}'),
              child: Row(
              children: [
                Avatar(
                  photoPath: _b.driverPhotoPath,
                  name: _b.driverFirstName,
                  radius: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _b.driverFirstName,
                        style: theme.textTheme.bodyLarge,
                      ),
                      RatingLabel(
                        average: _b.driverRating,
                        count: _b.driverRatingCount,
                      ),
                      Text(
                        l10n.carLine(_b.carMakeModel, _b.carColour),
                        style: muted,
                      ),
                      Text(
                        l10n.plateLine(_b.carPlate),
                        key: Key('trip-plate-${_b.bookingId}'),
                        style: muted,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
              ],
            ),
            ),
            if (_b.womenOnly) ...[
              const SizedBox(height: 8),
              const WomenOnlyLabel(),
            ],
            if (upcoming) ...[
              const SizedBox(height: 16),
              // Share on the left, PIN on the right; one under the other when the text is very large.
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(l10n.yourFuelShare, style: muted),
                        Text(
                          formatRwf(_b.share),
                          key: Key('trip-share-${_b.bookingId}'),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: theme.colorScheme.secondary,
                          ),
                        ),
                        if (_b.seats > 1)
                          Text(l10n.forSeats(_b.seats), key: Key('trip-seats-${_b.bookingId}'), style: muted),
                      ],
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(l10n.boardingPin, style: muted),
                        Text(
                          _b.pin,
                          key: Key('trip-pin-${_b.bookingId}'),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            letterSpacing: 6,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (_b.started)
                Text(
                  _b.boarded ? l10n.tripOnBoard : l10n.tripStartedShowPin(_b.driverFirstName),
                  key: Key('trip-stage-${_b.bookingId}'),
                  style: theme.textTheme.titleMedium,
                )
              else ...[
                if (_b.waitingForDriver)
                  Text(
                    l10n.tripWaitingForDriver(_b.driverFirstName),
                    key: Key('trip-late-${_b.bookingId}'),
                    style: theme.textTheme.titleMedium,
                  ),
                Text(l10n.pinNote, style: muted),
              ],
              Text(
                _b.collectShares ? l10n.payDriverDirectly(_b.driverFirstName) : l10n.freeDuringBeta,
                style: muted,
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  // Follow the car once the trip has started; before that, share the trip.
                  OutlinedButton.icon(
                    key: Key('follow-${_b.bookingId}'),
                    onPressed: () => context.push('/follow/${_b.rideId}'),
                    icon: Icon(_b.started ? Icons.map_outlined : Icons.ios_share_outlined),
                    label: Text(_b.started ? l10n.followCar : l10n.shareTrip),
                  ),
                  OutlinedButton.icon(
                    key: Key('chat-${_b.bookingId}'),
                    onPressed: () => context.push(
                      '/chat/${_b.rideId}',
                      extra: '${_b.pickupLabel} → ${_b.dropoffLabel}',
                    ),
                    icon: ChatIcon(rideId: _b.rideId),
                    label: Text(l10n.groupChat),
                  ),
                  // Once the trip has started, nobody can leave (the database refuses too).
                  // A rider whose driver is late can still leave.
                  if (!_b.started)
                  TextButton(
                    key: Key('leave-${_b.bookingId}'),
                    onPressed: _leaving ? null : _leave,
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                    ),
                    child: Text(l10n.leaveRide),
                  ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 8),
              Text(
                _b.status == BookingStatus.cancelled
                    ? l10n.tripYouLeft
                    : _b.rideStatus == RideStatus.cancelled
                    ? l10n.tripCancelledByDriver
                    : _b.rideStatus != RideStatus.completed
                    ? '${l10n.yourFuelShare} ${formatRwf(_b.share)}'
                    : !_b.boarded
                    ? l10n.tripNoShow
                    : (_b.finalShare ?? 0) == 0
                    ? l10n.freeDuringBeta
                    : _b.paidMethod != null
                    ? l10n.tripPaid(
                        formatRwf(_b.finalShare!),
                        switch (_b.paidMethod) { 'momo' => l10n.payMomo, 'bank' => l10n.payBank, _ => l10n.payCash },
                      )
                    : l10n.tripPayNow(_b.driverFirstName, formatRwf(_b.finalShare!)),
                key: Key('trip-result-${_b.bookingId}'),
                style: _b.owes
                    ? theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.secondary)
                    : muted,
              ),
              if (_b.owes)
                PayOptions(
                  bookingId: _b.bookingId,
                  driverFirstName: _b.driverFirstName,
                  amount: _b.finalShare!,
                  riderPaidMethod: _b.riderPaidMethod,
                ),
              // After the trip, a rider who was on board rates the driver once.
              if (_b.canRate) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: Key('rate-${_b.bookingId}'),
                  onPressed: _rate,
                  icon: const Icon(Icons.star_outline_rounded),
                  label: Text(l10n.ratePerson(_b.driverFirstName)),
                ),
              ] else if (_b.myStars != null) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.youRated(_b.myStars!),
                  key: Key('rated-${_b.bookingId}'),
                  style: muted,
                ),
              ],
              // The same route again, tomorrow at the same time.
              if (_b.pickup != null && _b.dropoff != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: Key('again-${_b.bookingId}'),
                    icon: const Icon(Icons.replay_outlined),
                    label: Text(l10n.findTripAgain),
                    onPressed: () => context.push(
                      '/find',
                      extra: RideSearch(
                        pickup: _b.pickup!,
                        pickupName: _b.pickupLabel,
                        dropoff: _b.dropoff!,
                        dropoffName: _b.dropoffLabel,
                        leaveAt: sameTimeTomorrow(_b.departureAt),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// The same Kigali time of day as [at], tomorrow (UTC).
DateTime sameTimeTomorrow(DateTime at) {
  final kigali = at.toUtc().add(const Duration(hours: 2));
  final today = nowInKigali();
  return kigaliToUtc(DateTime(today.year, today.month, today.day + 1), kigali.hour, kigali.minute);
}
