import 'package:flutter/foundation.dart' show Factory;
import 'package:flutter/gestures.dart' show EagerGestureRecognizer, OneSequenceGestureRecognizer;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../crash/crash_reports.dart';
import '../../l10n/kigali_time.dart';
import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';
import '../../theme/map_style.dart';
import '../../l10n/app_localizations.dart';
import '../profile/avatar.dart';
import '../profile/my_profile.dart';
import '../profile/preferences.dart';
import '../ratings/rating_widgets.dart';
import '../rides/money.dart';
import '../rides/ride_repository.dart' show GeoPoint;
import 'places_repository.dart';
import 'results_filter.dart';
import 'ride_widgets.dart';
import 'trip_repository.dart';

/// The rides found for a search, as a list or on the map. Tap one to see it and join.
class RideResultsScreen extends ConsumerStatefulWidget {
  const RideResultsScreen({super.key, required this.search});

  final RideSearch search;

  @override
  ConsumerState<RideResultsScreen> createState() => _RideResultsScreenState();
}

class _RideResultsScreenState extends ConsumerState<RideResultsScreen> {
  bool _onMap = false;
  ResultsFilter _filter = const ResultsFilter();

  Future<void> _openFilters() async {
    final isFemale = ref.read(myProfileProvider).value?.isFemale ?? false;
    final picked = await showModalBottomSheet<ResultsFilter>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FiltersSheet(initial: _filter, showWomenOnly: isFemale),
    );
    if (picked != null && mounted) setState(() => _filter = picked);
  }

  void _open(RideMatch match) => context.push('/find/ride', extra: match);

  /// An alert already exists for this route (same place names).
  bool _hasAlert(WidgetRef ref) => (ref.watch(rideAlertsProvider).value ?? const <RideAlert>[]).any(
        (a) => a.pickupName == widget.search.pickupName && a.dropoffName == widget.search.dropoffName,
      );

  Future<void> _createAlert() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(placesRepositoryProvider).createAlert(widget.search);
      ref.invalidate(rideAlertsProvider);
      messenger.showSnackBar(SnackBar(content: Text(l10n.alertCreated)));
    } on PostgrestException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.code == '23514' ? l10n.alertsFull : l10n.errorGeneric)));
    } catch (e, stack) {
      reportProblem(e, stack);
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final found = ref.watch(rideSearchProvider(widget.search));
    final label = '${widget.search.pickupName} → ${widget.search.dropoffName}';

    return found.when(
      loading: () => KabScreen(label: label, title: l10n.whereTo, children: const [
        Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
      ]),
      error: (_, _) => KabScreen(label: label, title: l10n.whereTo, children: [
        Text(l10n.errorGeneric),
        const SizedBox(height: 12),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton(
            onPressed: () => ref.invalidate(rideSearchProvider(widget.search)),
            child: Text(l10n.tryAgain),
          ),
        ),
      ]),
      data: (all) {
        final matches = _filter.apply(all);
        return KabScreen(
        label: label,
        title: l10n.ridesFound(matches.length),
        onRefresh: () => ref.refresh(rideSearchProvider(widget.search).future),
        children: [
          if (all.isEmpty)
            Text(l10n.noRidesFound, key: const Key('no-rides-found'), style: theme.textTheme.bodyLarge)
          else ...[
            SegmentedButton<bool>(
              key: const Key('results-view'),
              segments: [
                ButtonSegment(value: false, label: Text(l10n.listView), icon: const Icon(Icons.list_outlined)),
                ButtonSegment(value: true, label: Text(l10n.mapView), icon: const Icon(Icons.map_outlined)),
              ],
              selected: {_onMap},
              onSelectionChanged: (s) => setState(() => _onMap = s.first),
            ),
            const SizedBox(height: 12),
            // Order and filters (only change what is shown here).
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PopupMenuButton<ResultsSort>(
                  key: const Key('results-sort'),
                  initialValue: _filter.sort,
                  onSelected: (s) => setState(() => _filter = _filter.copyWith(sort: s)),
                  itemBuilder: (_) => [
                    for (final s in ResultsSort.values)
                      PopupMenuItem(value: s, key: Key('sort-${s.name}'), child: Text(_sortLabel(l10n, s))),
                  ],
                  child: Chip(
                    avatar: const Icon(Icons.swap_vert, size: 18),
                    label: Text(_sortLabel(l10n, _filter.sort)),
                  ),
                ),
                ActionChip(
                  key: const Key('results-filters'),
                  avatar: const Icon(Icons.tune_outlined, size: 18),
                  label: Text(_filter.activeCount == 0 ? l10n.filters : l10n.filtersOn(_filter.activeCount)),
                  onPressed: _openFilters,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (matches.isEmpty) ...[
              Text(l10n.noRidesMatchFilters, key: const Key('no-rides-match'), style: theme.textTheme.bodyLarge),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton(
                  key: const Key('clear-filters'),
                  onPressed: () => setState(() => _filter = ResultsFilter(sort: _filter.sort)),
                  child: Text(l10n.clearFilters),
                ),
              ),
            ] else if (_onMap)
              _ResultsMap(search: widget.search, matches: matches, onOpen: _open)
            else
              for (final match in matches) ...[
                _MatchCard(match: match, onTap: () => _open(match)),
                const SizedBox(height: 12),
              ],
          ],
          // Nothing (suitable) yet: the rider is told when a driver posts a ride on this route.
          // Once an alert exists for this route, it says so instead of offering another.
          const SizedBox(height: 24),
          if (_hasAlert(ref))
            Row(
              key: const Key('alert-on'),
              children: [
                const Icon(Icons.notifications_none_outlined),
                const SizedBox(width: 8),
                Expanded(child: Text(l10n.alertOn, style: theme.textTheme.bodyMedium)),
              ],
            )
          else ...[
            Text(all.isEmpty ? l10n.alertNoneYet : l10n.alertNoneSuit, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                key: const Key('create-alert'),
                onPressed: _createAlert,
                icon: const Icon(Icons.notifications_none_outlined),
                label: Text(l10n.alertCreate),
              ),
            ),
          ],
        ],
      );
      },
    );
  }
}

String _sortLabel(AppLocalizations l10n, ResultsSort s) => switch (s) {
      ResultsSort.bestMatch => l10n.sortBestMatch,
      ResultsSort.earliest => l10n.sortEarliest,
      ResultsSort.lowestCost => l10n.sortLowestCost,
      ResultsSort.bestRated => l10n.sortBestRated,
    };

/// The filters, in a sheet: women-only rides (shown to women only), drivers rated 4+, and
/// ride preferences the driver must have.
class _FiltersSheet extends StatefulWidget {
  const _FiltersSheet({required this.initial, required this.showWomenOnly});

  final ResultsFilter initial;
  final bool showWomenOnly;

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  late ResultsFilter _f = widget.initial;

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
            Text(l10n.filters, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            if (widget.showWomenOnly)
              SwitchListTile(
                key: const Key('filter-women-only'),
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.filterWomenOnly),
                value: _f.womenOnly,
                onChanged: (v) => setState(() => _f = _f.copyWith(womenOnly: v)),
              ),
            SwitchListTile(
              key: const Key('filter-rating'),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.filterRating4),
              value: _f.minRating4,
              onChanged: (v) => setState(() => _f = _f.copyWith(minRating4: v)),
            ),
            const SizedBox(height: 8),
            Text(l10n.ridePreferencesTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final key in ridePreferences)
                  FilterChip(
                    key: Key('filter-pref-$key'),
                    avatar: Icon(preferenceIcon(key), size: 18),
                    showCheckmark: false,
                    label: Text(preferenceLabel(l10n, key)),
                    selected: _f.preferences.contains(key),
                    onSelected: (on) => setState(() => _f = _f.copyWith(
                          preferences: on ? {..._f.preferences, key} : (Set.of(_f.preferences)..remove(key)),
                        )),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('filters-apply'),
              onPressed: () => Navigator.of(context).pop(_f),
              child: Text(l10n.showRides),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('filters-clear'),
              onPressed: () => Navigator.of(context).pop(ResultsFilter(sort: _f.sort)),
              child: Text(l10n.clearFilters),
            ),
          ],
        ),
      ),
    );
  }
}

/// One ride in the list: driver, car, time, seats, and what the rider would pay.
class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.match, required this.onTap});

  final RideMatch match;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Card(
      key: Key('match-${match.rideId}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Avatar(photoPath: match.driverPhotoPath, name: match.driverFirstName, radius: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(match.driverFirstName, style: theme.textTheme.titleMedium),
                        RatingLabel(
                          key: Key('rating-${match.rideId}'),
                          average: match.driverRating,
                          count: match.driverRatingCount,
                        ),
                        Text(l10n.carLine(match.carMakeModel, match.carColour), style: muted),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // The rider's fuel share: the number that matters most on this card.
                  // Flexible: with very large text it wraps instead of running off the card.
                  Flexible(
                    child: Text(
                      formatRwf(match.shareIfJoin),
                      key: Key('match-share-${match.rideId}'),
                      textAlign: TextAlign.end,
                      style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.secondary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(l10n.leavesAt(formatKigaliTime(match.departureAt)), style: theme.textTheme.bodyLarge),
              Text('${match.pickupLabel} → ${match.dropoffLabel}', style: theme.textTheme.bodyMedium),
              Text(l10n.walkToRoute(match.pickupWalkM), style: muted),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SeatIndicator(offered: match.seatsOffered, left: match.seatsLeft),
                  if (match.womenOnly) const WomenOnlyLabel(),
                  if (match.alreadyJoined)
                    Text(l10n.joinedLabel, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.secondary)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The rides on a map: each driver's route as a line from their pickup, and the rider's own
/// pickup and destination. Tap a ride's label to open it.
class _ResultsMap extends StatelessWidget {
  const _ResultsMap({required this.search, required this.matches, required this.onOpen});

  final RideSearch search;
  final List<RideMatch> matches;
  final ValueChanged<RideMatch> onOpen;

  static LatLng _ll(GeoPoint p) => LatLng(p.lat, p.lng);

  /// The smallest box holding the rider's two places and every ride's route.
  LatLngBounds _bounds() {
    final points = [search.pickup, search.dropoff, for (final m in matches) ...[m.pickup, m.dropoff]];
    var south = points.first.lat, north = south, west = points.first.lng, east = west;
    for (final p in points) {
      if (p.lat < south) south = p.lat;
      if (p.lat > north) north = p.lat;
      if (p.lng < west) west = p.lng;
      if (p.lng > east) east = p.lng;
    }
    return LatLngBounds(southwest: LatLng(south, west), northeast: LatLng(north, east));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final route = theme.colorScheme.secondary;
    return SizedBox(
      height: 420,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: GoogleMap(
          key: const Key('results-map'),
          initialCameraPosition: CameraPosition(target: _ll(search.pickup), zoom: 13),
          // Zoom so every route and the rider's own places are in view.
          onMapCreated: (map) => Future<void>.delayed(
            const Duration(milliseconds: 300),
            () => map.animateCamera(CameraUpdate.newLatLngBounds(_bounds(), 48)),
          ),
          // The map sits in a scrolling page: let it have the drag gestures.
          gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)},
          style: kabMapStyle(theme.brightness),
          myLocationButtonEnabled: false,
          mapToolbarEnabled: false,
          zoomControlsEnabled: false,
          markers: {
            Marker(
              markerId: const MarkerId('you-pickup'),
              position: _ll(search.pickup),
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
              infoWindow: InfoWindow(title: l10n.pickupPlace, snippet: search.pickupName),
            ),
            Marker(
              markerId: const MarkerId('you-dropoff'),
              position: _ll(search.dropoff),
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
              infoWindow: InfoWindow(title: l10n.destinationPlace, snippet: search.dropoffName),
            ),
            for (final m in matches)
              Marker(
                markerId: MarkerId('ride-${m.rideId}'),
                position: _ll(m.pickup),
                icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
                infoWindow: InfoWindow(
                  title: '${formatKigaliTime(m.departureAt)} · ${m.driverFirstName}',
                  snippet: formatRwf(m.shareIfJoin),
                  onTap: () => onOpen(m),
                ),
              ),
          },
          polylines: {
            for (final m in matches)
              Polyline(
                polylineId: PolylineId('route-${m.rideId}'),
                points: [_ll(m.pickup), _ll(m.dropoff)],
                color: route,
                width: 4,
              ),
          },
        ),
      ),
    );
  }
}
