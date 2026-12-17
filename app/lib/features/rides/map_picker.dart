import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart' show Geolocator;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';
import '../../theme/kab_colors.dart';
import '../../theme/map_style.dart';
import 'my_location.dart';
import 'place_search.dart';
import 'ride_repository.dart';

/// Centre of Kigali, where the map starts when nothing is chosen yet.
const kigaliCentre = GeoPoint(-1.9441, 30.0619);

/// What the map returns: the point, and the place's name when it was found by search.
class PickedPlace {
  const PickedPlace(this.point, {this.name});

  final GeoPoint point;
  final String? name;
}

/// Opens the map and returns the chosen place (null if the driver goes back).
/// A provider so widget tests can replace the real map.
typedef PlacePicker = Future<PickedPlace?> Function(BuildContext context, {required String title, GeoPoint? start});

final placePickerProvider = Provider<PlacePicker>((ref) => _openMap);

Future<PickedPlace?> _openMap(BuildContext context, {required String title, GeoPoint? start}) async {
  final route = MaterialPageRoute<PickedPlace>(
    builder: (_) => MapPickerScreen(title: title, start: start ?? kigaliCentre),
  );
  final picked = await Navigator.of(context).push(route);
  // Return only when the closing animation is over: Flutter then gives focus back to the
  // form's last text field, and the caller can close the keyboard after that.
  final animation = route.animation;
  if (animation != null && animation.status != AnimationStatus.dismissed) {
    final done = Completer<void>();
    void listener(AnimationStatus status) {
      if (status == AnimationStatus.dismissed && !done.isCompleted) done.complete();
    }
    animation.addStatusListener(listener);
    await done.future.timeout(const Duration(seconds: 1), onTimeout: () {});
    animation.removeStatusListener(listener);
  }
  return picked;
}

/// A searched place's name is kept only while the pin stays this close to it.
const _sameplaceMetres = 100;

/// Full-screen map with a fixed pin in the middle: search for a place, use your
/// location, or move the map until the pin is on the place, then "Use this place".
class MapPickerScreen extends ConsumerStatefulWidget {
  const MapPickerScreen({super.key, required this.title, required this.start});

  final String title;
  final GeoPoint start;

  @override
  ConsumerState<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends ConsumerState<MapPickerScreen> {
  late LatLng _centre = LatLng(widget.start.lat, widget.start.lng);
  GoogleMapController? _map;
  PlaceHit? _found; // the last place picked from the search
  bool _locating = false;
  bool _showMyLocation = false; // the blue dot, once the phone allowed location
  // True while the map slides or is dragged. The pin's point is only final when the
  // map stops, so "Use this place" waits for that (otherwise a quick tap would save
  // a point halfway along the way to a searched place).
  bool _moving = false;

  GeoPoint get _centrePoint => GeoPoint(_centre.latitude, _centre.longitude);

  Future<void> _moveTo(GeoPoint point, {double zoom = 17}) async {
    _centre = LatLng(point.lat, point.lng);
    final map = _map;
    if (map == null) return;
    // Mark the move now: the map reports its own start a moment later.
    setState(() => _moving = true);
    await map.animateCamera(CameraUpdate.newLatLngZoom(_centre, zoom));
  }

  Future<void> _useMyLocation() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final location = ref.read(myLocationProvider);
    setState(() => _locating = true);
    final result = await location.find();
    if (!mounted) return;
    setState(() => _locating = false);
    if (result.point != null) {
      setState(() => _showMyLocation = true);
      await _moveTo(result.point!);
      return;
    }
    messenger.showSnackBar(SnackBar(
      content: Text(switch (result.problem!) {
        LocationProblem.serviceOff => l10n.locationOff,
        LocationProblem.denied => l10n.locationDenied,
        LocationProblem.deniedForever => l10n.locationDeniedForever,
        LocationProblem.failed => l10n.locationFailed,
      }),
      action: result.problem == LocationProblem.deniedForever
          ? SnackBarAction(label: l10n.openSettings, onPressed: location.openSettings)
          : null,
    ));
  }

  void _choose() {
    final hit = _found;
    // Keep the searched name only if the pin is still on that place.
    final sameplace = hit != null &&
        Geolocator.distanceBetween(hit.point.lat, hit.point.lng, _centre.latitude, _centre.longitude) <= _sameplaceMetres;
    Navigator.of(context).pop(PickedPlace(_centrePoint, name: sameplace ? hit.name : null));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(target: _centre, zoom: 15),
            onMapCreated: (controller) => _map = controller,
            onCameraMoveStarted: () => setState(() => _moving = true),
            onCameraMove: (position) => _centre = position.target,
            onCameraIdle: () => setState(() => _moving = false),
            myLocationEnabled: _showMyLocation,
            style: kabMapStyle(theme.brightness), // midnight map in the dark theme
            myLocationButtonEnabled: false,
            mapToolbarEnabled: false,
            zoomControlsEnabled: false,
          ),
          // The pin's point is at the centre of the map.
          IgnorePointer(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 48),
                // Red is kept for SOS and serious errors, so the pin uses the accent colour.
                child: Icon(
                  Icons.location_on_outlined,
                  size: 48,
                  color: theme.brightness == Brightness.dark ? KabColors.gold : KabColors.deepGold,
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            top: 12,
            child: PlaceSearchBox(
              near: () => _centrePoint,
              onPicked: (hit) {
                _found = hit;
                _moveTo(hit.point);
              },
            ),
          ),
          // Hidden while the keyboard is open: the driver is searching, and the
          // list of places found needs the room.
          if (!keyboardOpen)
          Positioned(
            left: 20,
            right: 20,
            bottom: 24,
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FloatingActionButton.small(
                    key: const Key('use-my-location'),
                    heroTag: null,
                    tooltip: l10n.useMyLocation,
                    backgroundColor: theme.colorScheme.surfaceContainerLow,
                    foregroundColor: theme.colorScheme.onSurface,
                    onPressed: _locating ? null : _useMyLocation,
                    child: _locating
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.my_location),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('use-this-place'),
                      onPressed: _moving ? null : _choose,
                      child: Text(l10n.useThisPlace),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
