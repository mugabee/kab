import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';
import '../profile/avatar.dart';
import '../profile/preferences.dart';
import '../ratings/rating_widgets.dart';
import '../rides/money.dart';
import '../rides/ride_time.dart';
import 'ride_widgets.dart';
import 'trip_repository.dart';

/// One ride found by the search: who drives, which car, and the rider's fuel share (the
/// biggest number). "Reserve seat" joins it; the database checks the seat is still free.
class RideDetailsScreen extends ConsumerStatefulWidget {
  const RideDetailsScreen({super.key, required this.match});

  final RideMatch match;

  @override
  ConsumerState<RideDetailsScreen> createState() => _RideDetailsScreenState();
}

class _RideDetailsScreenState extends ConsumerState<RideDetailsScreen> {
  bool _joining = false;
  String? _error;
  int _seats = 1; // seats the rider reserves (for a child or a friend without the app)

  RideMatch get _m => widget.match;

  void _openTrips() {
    // Home first, so "back" from Your trips goes home and not to an old search.
    context.go('/');
    context.push('/trips');
  }

  Future<void> _join() async {
    final l10n = context.l10n;
    setState(() {
      _joining = true;
      _error = null;
    });
    try {
      final trips = ref.read(tripRepositoryProvider);
      if (_m.approveRiders) {
        // The driver accepts each rider: send a request; no seat is taken yet.
        await trips.request(_m.rideId, seats: _seats);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.requestSent(_m.driverFirstName))));
      } else {
        final booked = await trips.join(_m.rideId, seats: _seats);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.seatReserved(booked.pin))));
      }
      _openTrips();
    } catch (e, stack) {
      reportProblem(e, stack);
      if (!mounted) return;
      setState(() {
        _joining = false;
        _error = switch (joinProblem(e)) {
          JoinProblem.full => l10n.joinFull,
          JoinProblem.notEnoughSeats => l10n.joinNotEnoughSeats,
          JoinProblem.gone => l10n.joinGone,
          JoinProblem.alreadyJoined => l10n.alreadyJoinedNote,
          JoinProblem.womenOnly => l10n.joinWomenOnly,
          JoinProblem.other => l10n.errorCouldNotSave,
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    // One seat: the search's price. More seats: the database's quote for that many.
    final maxSeats = _m.seatsLeft.clamp(1, 7);
    final quote = _seats == 1 ? null : ref.watch(joinQuoteProvider((_m.rideId, _seats)));
    final total = _seats == 1 ? _m.shareIfJoin : quote?.value?.total;
    final perSeat = _seats == 1 ? _m.shareIfJoin : quote?.value?.perSeat;
    return KabScreen(
      label: rideWhen(context, _m.departureAt),
      title: '${_m.pickupLabel} → ${_m.dropoffLabel}',
      scrollKey: const Key('ride-details'),
      mainButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            Text(_error!, key: const Key('join-error'), style: TextStyle(color: theme.colorScheme.error)),
            const SizedBox(height: 8),
          ],
          if (_m.alreadyJoined || _m.alreadyRequested)
            FilledButton(key: const Key('open-trips'), onPressed: _openTrips, child: Text(l10n.openYourTrips))
          else
            FilledButton(
              key: const Key('reserve-seat'),
              onPressed: _joining ? null : _join,
              child: _joining
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_m.approveRiders ? l10n.requestSeat : l10n.reserveSeat),
            ),
        ],
      ),
      children: [
        // Tapping the driver opens their profile page.
        InkWell(
          key: const Key('details-driver'),
          borderRadius: BorderRadius.circular(14),
          onTap: _m.driverId == null ? null : () => context.push('/person/${_m.driverId}'),
          child: Row(
          children: [
            Avatar(photoPath: _m.driverPhotoPath, name: _m.driverFirstName, radius: 28),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_m.driverFirstName, style: theme.textTheme.titleMedium),
                  RatingLabel(
                    key: const Key('details-rating'),
                    average: _m.driverRating,
                    count: _m.driverRatingCount,
                  ),
                  Text(l10n.carLine(_m.carMakeModel, _m.carColour), key: const Key('details-car'), style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            if (_m.driverId != null) Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
          ],
        ),
        ),
        if (_m.driverPreferences.isNotEmpty) ...[
          const SizedBox(height: 16),
          PreferenceChips(preferences: _m.driverPreferences),
        ],
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SeatIndicator(offered: _m.seatsOffered, left: _m.seatsLeft),
            if (_m.womenOnly) const WomenOnlyLabel(),
          ],
        ),
        const SizedBox(height: 24),

        if (_m.approveRiders) ...[
          Text(
            _m.alreadyRequested ? l10n.alreadyRequestedNote(_m.driverFirstName) : l10n.approvesRidersNote(_m.driverFirstName),
            key: const Key('details-approval'),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
        ],
        // Seats: only when more than one is left and the rider hasn't joined yet.
        if (!_m.alreadyJoined && !_m.alreadyRequested && maxSeats > 1) ...[
          Row(
            children: [
              Expanded(child: Text(l10n.seatsToReserve, style: theme.textTheme.titleMedium)),
              IconButton(
                key: const Key('details-seats-minus'),
                onPressed: _seats > 1 && !_joining ? () => setState(() => _seats--) : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              SizedBox(
                width: 32,
                child: Text('$_seats', key: const Key('details-seats-value'), textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
              ),
              IconButton(
                key: const Key('details-seats-plus'),
                onPressed: _seats < maxSeats && !_joining ? () => setState(() => _seats++) : null,
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],

        // The rider's travel cost: the biggest number on the screen.
        Text(l10n.yourFuelShare, style: muted),
        Text(
          total == null ? '…' : formatRwf(total),
          key: const Key('details-share'),
          style: theme.textTheme.displaySmall?.copyWith(color: theme.colorScheme.secondary),
        ),
        if (_seats > 1 && perSeat != null)
          Text(l10n.seatsEach(_seats, formatRwf(perSeat)), key: const Key('details-per-seat'), style: muted),
        const SizedBox(height: 4),
        Text(l10n.shareNote, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 4),
        Text(l10n.tripFuelTotal(formatRwf(_m.fuelCost)), style: muted),
        const SizedBox(height: 16),
        // During the free beta riders pay nothing, so don't ask them to.
        Text(
          ref.watch(collectFuelSharesProvider).value ?? false
              ? l10n.payDriverDirectly(_m.driverFirstName)
              : l10n.freeDuringBeta,
          key: const Key('details-pay'),
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        Text(l10n.walkToRoute(_m.pickupWalkM), style: muted),
        if (_m.alreadyJoined) ...[
          const SizedBox(height: 16),
          Text(l10n.alreadyJoinedNote, style: theme.textTheme.bodyMedium),
        ],
      ],
    );
  }
}
