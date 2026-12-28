import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../crash/crash_reports.dart';
import '../../l10n/kigali_time.dart';
import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';
import '../rides/map_picker.dart';
import '../rides/post_ride_screen.dart' show dateTimePickersProvider;
import '../rides/ride_time.dart';
import 'places_repository.dart';
import 'trip_repository.dart';

/// "Where to?": the rider's pickup, destination and time. "Find rides" opens the results.
class FindRideScreen extends ConsumerStatefulWidget {
  const FindRideScreen({super.key, this.initial});

  /// Places and time to start with ("Find this trip again").
  final RideSearch? initial;

  @override
  ConsumerState<FindRideScreen> createState() => _FindRideScreenState();
}

class _FindRideScreenState extends ConsumerState<FindRideScreen> {
  late PickedPlace? _pickup =
      widget.initial == null ? null : PickedPlace(widget.initial!.pickup, name: widget.initial!.pickupName);
  late PickedPlace? _dropoff =
      widget.initial == null ? null : PickedPlace(widget.initial!.dropoff, name: widget.initial!.dropoffName);
  // Leave around: 15 minutes from now, on a 5-minute mark (UTC).
  late DateTime _leaveAt = widget.initial?.leaveAt ?? () {
    final soon = DateTime.now().toUtc().add(const Duration(minutes: 15));
    return DateTime.utc(soon.year, soon.month, soon.day, soon.hour, soon.minute - soon.minute % 5);
  }();
  bool _tried = false;

  Future<void> _pick({required bool pickup}) async {
    final l10n = context.l10n;
    // With saved places, offer them first; "Choose on the map" opens the map as before.
    final saved = ref.read(savedPlacesProvider).value ?? const <SavedPlace>[];
    if (saved.isNotEmpty) {
      final choice = await showModalBottomSheet<Object>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _SavedPlacesSheet(title: pickup ? l10n.pickupPlace : l10n.destinationPlace),
      );
      if (choice == null || !mounted) return;
      if (choice is SavedPlace) {
        final place = PickedPlace(choice.point, name: choice.placeName);
        setState(() => pickup ? _pickup = place : _dropoff = place);
        return;
      }
    }
    if (!mounted) return;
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
    final pickupName = pickup.name ?? l10n.placeChosen;
    final dropoffName = dropoff.name ?? l10n.placeChosen;
    // Remember the route for "Recent" (a failure here must not stop the search).
    ref
        .read(placesRepositoryProvider)
        .recordSearch(pickupName, pickup.point, dropoffName, dropoff.point)
        .then((_) => ref.invalidate(recentSearchesProvider), onError: (_) {});
    context.push(
      '/find/results',
      extra: RideSearch(
        pickup: pickup.point,
        pickupName: pickupName,
        dropoff: dropoff.point,
        dropoffName: dropoffName,
        leaveAt: _leaveAt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final missing = _tried && (_pickup == null || _dropoff == null);
    ref.watch(savedPlacesProvider); // loaded early, so tapping a place can offer them
    final recent = ref.watch(recentSearchesProvider).value ?? const <RecentSearch>[];
    final alerts = ref.watch(rideAlertsProvider).value ?? const <RideAlert>[];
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
          onSave: _pickup == null ? null : () => _save(_pickup!),
        ),
        const SizedBox(height: 12),
        _PlaceTile(
          keyName: 'find-dropoff',
          title: l10n.destinationPlace,
          place: _dropoff,
          onTap: () => _pick(pickup: false),
          onSave: _dropoff == null ? null : () => _save(_dropoff!),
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
        // The last routes searched: one tap fills both places (the time stays).
        if (recent.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(l10n.recentSearches, style: theme.textTheme.titleMedium),
          for (final (i, r) in recent.indexed)
            ListTile(
              key: Key('recent-$i'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history),
              title: Text('${r.pickupName} → ${r.dropoffName}'),
              onTap: () => setState(() {
                _pickup = PickedPlace(r.pickup, name: r.pickupName);
                _dropoff = PickedPlace(r.dropoff, name: r.dropoffName);
              }),
            ),
        ],
        // "Tell me when a ride is posted", from earlier searches.
        if (alerts.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(l10n.alertsTitle, style: theme.textTheme.titleMedium),
          for (final a in alerts)
            ListTile(
              key: Key('alert-${a.id}'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.notifications_none_outlined),
              title: Text('${a.pickupName} → ${a.dropoffName}'),
              subtitle: Text(l10n.alertAround(a.time)),
              trailing: IconButton(
                key: Key('alert-delete-${a.id}'),
                tooltip: l10n.removePlace,
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await ref.read(placesRepositoryProvider).removeAlert(a.id);
                  ref.invalidate(rideAlertsProvider);
                },
              ),
            ),
        ],
      ],
    );
  }

  /// "Save": as Home, Work or a place with its own name.
  Future<void> _save(PickedPlace place) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final result = await showDialog<(SavedPlaceKind, String)>(
      context: context,
      builder: (_) => _SavePlaceDialog(placeName: place.name ?? l10n.placeChosen),
    );
    if (result == null) return;
    try {
      await ref
          .read(placesRepositoryProvider)
          .save(result.$1, result.$2, place.name ?? result.$2, place.point);
      ref.invalidate(savedPlacesProvider);
      messenger.showSnackBar(SnackBar(content: Text(l10n.placeSaved(result.$2))));
    } on PostgrestException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(e.code == '23514' ? l10n.placesFull : l10n.errorGeneric)),
      );
    } catch (e, stack) {
      reportProblem(e, stack);
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
    }
  }
}

IconData savedPlaceIcon(SavedPlaceKind kind) => switch (kind) {
  SavedPlaceKind.home => Icons.home_outlined,
  SavedPlaceKind.work => Icons.work_outline,
  SavedPlaceKind.other => Icons.bookmark_border,
};

/// The saved places to pick from, each with a delete button, and "Choose on the map".
/// Pops a [SavedPlace], the string 'map', or nothing.
class _SavedPlacesSheet extends ConsumerWidget {
  const _SavedPlacesSheet({required this.title});

  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final saved = ref.watch(savedPlacesProvider).value ?? const <SavedPlace>[];
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            ListTile(title: Text(title, style: Theme.of(context).textTheme.titleMedium)),
            for (final p in saved)
              ListTile(
                key: Key('saved-${p.id}'),
                leading: Icon(savedPlaceIcon(p.kind)),
                title: Text(p.label),
                subtitle: p.placeName == p.label ? null : Text(p.placeName),
                onTap: () => Navigator.of(context).pop(p),
                trailing: IconButton(
                  key: Key('saved-delete-${p.id}'),
                  tooltip: l10n.removePlace,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await ref.read(placesRepositoryProvider).remove(p.id);
                    ref.invalidate(savedPlacesProvider);
                  },
                ),
              ),
            ListTile(
              key: const Key('choose-on-map'),
              leading: const Icon(Icons.map_outlined),
              title: Text(l10n.chooseOnMap),
              onTap: () => Navigator.of(context).pop('map'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks how to save a place: Home, Work, or another with a name.
class _SavePlaceDialog extends StatefulWidget {
  const _SavePlaceDialog({required this.placeName});

  final String placeName;

  @override
  State<_SavePlaceDialog> createState() => _SavePlaceDialogState();
}

class _SavePlaceDialogState extends State<_SavePlaceDialog> {
  SavedPlaceKind _kind = SavedPlaceKind.home;
  late final _label = TextEditingController(text: widget.placeName);

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String name(SavedPlaceKind k) => switch (k) {
      SavedPlaceKind.home => l10n.placeHome,
      SavedPlaceKind.work => l10n.placeWork,
      SavedPlaceKind.other => l10n.placeOther,
    };
    return AlertDialog(
      title: Text(l10n.savePlaceTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.placeName),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in SavedPlaceKind.values)
                ChoiceChip(
                  key: Key('save-kind-${k.name}'),
                  showCheckmark: false, // the icon stays visible; the chip's colour shows the choice
                  avatar: Icon(savedPlaceIcon(k), size: 18),
                  label: Text(name(k)),
                  selected: _kind == k,
                  onSelected: (_) => setState(() => _kind = k),
                ),
            ],
          ),
          if (_kind == SavedPlaceKind.other) ...[
            const SizedBox(height: 12),
            TextField(
              key: const Key('save-label'),
              controller: _label,
              maxLength: 40,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l10n.placeName),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.cancel)),
        FilledButton(
          key: const Key('save-place-confirm'),
          onPressed: () {
            final label = _kind == SavedPlaceKind.other ? _label.text.trim() : name(_kind);
            if (label.isEmpty) return;
            Navigator.of(context).pop((_kind, label));
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

/// A place to choose: tap to open the map (with search).
class _PlaceTile extends StatelessWidget {
  const _PlaceTile({
    required this.keyName,
    required this.title,
    required this.place,
    required this.onTap,
    this.onSave,
  });

  final String keyName;
  final String title;
  final PickedPlace? place;
  final VoidCallback onTap;
  final VoidCallback? onSave; // "Save this place", once one is chosen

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
              if (onSave != null)
                IconButton(
                  key: Key('$keyName-save'),
                  tooltip: l10n.savePlaceTitle,
                  icon: const Icon(Icons.bookmark_add_outlined),
                  onPressed: onSave,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
