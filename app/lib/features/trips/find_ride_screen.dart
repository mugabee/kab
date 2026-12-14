import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/kigali_time.dart';
import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';
import '../rides/map_picker.dart';
import '../rides/post_ride_screen.dart' show dateTimePickersProvider;
import '../rides/ride_time.dart';
import 'trip_repository.dart';

/// "Where to?": the rider's pickup, destination and time. "Find rides" opens the results.
class FindRideScreen extends ConsumerStatefulWidget {
  const FindRideScreen({super.key});

  @override
  ConsumerState<FindRideScreen> createState() => _FindRideScreenState();
}

class _FindRideScreenState extends ConsumerState<FindRideScreen> {
  PickedPlace? _pickup;
  PickedPlace? _dropoff;
  // Leave around: 15 minutes from now, on a 5-minute mark (UTC).
  late DateTime _leaveAt = () {
    final soon = DateTime.now().toUtc().add(const Duration(minutes: 15));
    return DateTime.utc(soon.year, soon.month, soon.day, soon.hour, soon.minute - soon.minute % 5);
  }();
  bool _tried = false;

  Future<void> _pick({required bool pickup}) async {
    final l10n = context.l10n;
    final picked = await ref.read(placePickerProvider)(
      context,
      title: pickup ? l10n.pickupPlace : l10n.destinationPlace,
      start: (pickup ? _pickup?.point : _dropoff?.point) ?? (pickup ? _dropoff?.point : _pickup?.point),
    );
    if (picked == null || !mounted) return;
    setState(() => pickup ? _pickup = picked : _dropoff = picked);
  }

  Future<void> _pickDate() async {
    final today = nowInKigali();
    final first = DateTime(today.year, today.month, today.day);
    final shown = _leaveAt.add(const Duration(hours: 2)); // Kigali wall clock
    final picked = await ref.read(dateTimePickersProvider).date(
      context,
      initial: DateTime(shown.year, shown.month, shown.day),
      first: first,
      last: first.add(const Duration(days: 30)),
    );
    if (picked != null) setState(() => _leaveAt = kigaliToUtc(picked, shown.hour, shown.minute));
  }

  Future<void> _pickTime() async {
    final shown = _leaveAt.add(const Duration(hours: 2));
    final picked = await ref.read(dateTimePickersProvider).time(
      context,
      initial: TimeOfDay(hour: shown.hour, minute: shown.minute),
    );
    if (picked != null) {
      setState(() => _leaveAt = kigaliToUtc(DateTime(shown.year, shown.month, shown.day), picked.hour, picked.minute));
    }
  }

  void _find() {
    setState(() => _tried = true);
    final pickup = _pickup, dropoff = _dropoff;
    if (pickup == null || dropoff == null) return;
    final l10n = context.l10n;
    context.push(
      '/find/results',
      extra: RideSearch(
        pickup: pickup.point,
        pickupName: pickup.name ?? l10n.placeChosen,
        dropoff: dropoff.point,
        dropoffName: dropoff.name ?? l10n.placeChosen,
        leaveAt: _leaveAt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final missing = _tried && (_pickup == null || _dropoff == null);
    return KabScreen(
      title: l10n.whereTo,
      scrollKey: const Key('find-ride-form'),
      mainButton: FilledButton(key: const Key('find-rides-button'), onPressed: _find, child: Text(l10n.findRides)),
      children: [
        _PlaceTile(
          keyName: 'find-pickup',
          title: l10n.pickupPlace,
          place: _pickup,
          onTap: () => _pick(pickup: true),
        ),
        const SizedBox(height: 12),
        _PlaceTile(
          keyName: 'find-dropoff',
          title: l10n.destinationPlace,
          place: _dropoff,
          onTap: () => _pick(pickup: false),
        ),
        if (missing) ...[
          const SizedBox(height: 8),
          Text(l10n.searchNeedsPlaces, key: const Key('find-missing'), style: TextStyle(color: theme.colorScheme.error)),
        ],
        const SizedBox(height: 24),
        Text(l10n.leaveAround, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('find-date'),
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(formatKigaliDate(_leaveAt)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('find-time'),
                onPressed: _pickTime,
                icon: const Icon(Icons.schedule),
                label: Text(formatKigaliTime(_leaveAt)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(rideWhen(context, _leaveAt), style: theme.textTheme.bodySmall),
      ],
    );
  }
}

/// A place to choose: tap to open the map (with search).
class _PlaceTile extends StatelessWidget {
  const _PlaceTile({required this.keyName, required this.title, required this.place, required this.onTap});

  final String keyName;
  final String title;
  final PickedPlace? place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final chosen = place != null;
    return Card(
      key: Key(keyName),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(chosen ? Icons.location_on_outlined : Icons.location_off_outlined,
                  color: chosen ? theme.colorScheme.primary : theme.colorScheme.outline),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.bodySmall),
                    Text(
                      chosen ? (place!.name ?? l10n.placeChosen) : l10n.chooseOnMap,
                      key: Key('$keyName-name'),
                      style: theme.textTheme.titleMedium?.copyWith(color: chosen ? null : theme.colorScheme.secondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
