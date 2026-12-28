import 'package:flutter/foundation.dart' show Factory;
import 'package:flutter/gestures.dart' show EagerGestureRecognizer, OneSequenceGestureRecognizer;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../l10n/kigali_time.dart';
import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';
import '../../theme/map_style.dart';
import '../profile/avatar.dart';
import '../ratings/rating_widgets.dart';
import '../safety/phone_actions.dart';
import '../safety/sos_button.dart';
import '../safety/trip_safety_repository.dart';
import 'trip_repository.dart';

/// The car's position, live, for a rider on the trip.
final carPositionProvider = StreamProvider.autoDispose.family<CarPosition?, String>(
  (ref, rideId) => ref.watch(tripSafetyRepositoryProvider).carPosition(rideId),
);

/// A rider's trip under way: where the car is, the driver and car, Share trip and SOS.
class FollowTripScreen extends ConsumerWidget {
  const FollowTripScreen({super.key, required this.rideId});

  final String rideId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final bookings = ref.watch(myBookingsProvider);
    final booking = bookings.value
        ?.where((b) => b.rideId == rideId && b.active)
        .firstOrNull;
    if (booking == null) {
      return KabScreen(
        title: l10n.followTitle,
        children: [
          if (bookings.isLoading)
            const Center(child: CircularProgressIndicator())
          else
            Text(l10n.followGone),
        ],
      );
    }
    final car = ref.watch(carPositionProvider(rideId)).value;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return KabScreen(
      label: booking.started ? l10n.tripStageInProgress : l10n.tripStageScheduled,
      title: l10n.followTitle,
      children: [
        Text('${booking.pickupLabel} → ${booking.dropoffLabel}', style: theme.textTheme.titleMedium),
        const SizedBox(height: 16),
        _CarMap(car: car),
        const SizedBox(height: 8),
        Text(
          car == null
              ? (booking.started ? l10n.followWaiting(booking.driverFirstName) : l10n.followNotStarted)
              : l10n.followSeenAt(formatKigaliTime(car.at)),
          key: const Key('follow-status'),
          style: muted,
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Avatar(photoPath: booking.driverPhotoPath, name: booking.driverFirstName, radius: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(booking.driverFirstName, style: theme.textTheme.bodyLarge),
                      RatingLabel(average: booking.driverRating, count: booking.driverRatingCount),
                      Text(l10n.carLine(booking.carMakeModel, booking.carColour), style: muted),
                      Text(l10n.plateLine(booking.carPlate), style: muted),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _ShareTripButton(rideId: rideId),
        const SizedBox(height: 8),
        Text(l10n.shareTripNote, style: muted),
        const SizedBox(height: 24),
        SosButton(rideId: rideId),
        const SizedBox(height: 8),
        Text(l10n.sosNote, style: muted),
      ],
    );
  }
}

class _CarMap extends StatelessWidget {
  const _CarMap({required this.car});

  final CarPosition? car;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final at = car == null ? null : LatLng(car!.point.lat, car!.point.lng);
    return SizedBox(
      height: 280,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: GoogleMap(
          key: const Key('follow-map'),
          // Kigali until the car's first position arrives.
          initialCameraPosition: CameraPosition(target: at ?? const LatLng(-1.9441, 30.0619), zoom: 14),
          onMapCreated: (map) {
            if (at != null) map.moveCamera(CameraUpdate.newLatLng(at));
          },
          gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)},
          style: kabMapStyle(theme.brightness),
          myLocationEnabled: true,
          myLocationButtonEnabled: false,
          mapToolbarEnabled: false,
          zoomControlsEnabled: false,
          markers: {
            if (at != null)
              Marker(
                markerId: const MarkerId('car'),
                position: at,
                icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueYellow),
              ),
          },
        ),
      ),
    );
  }
}

/// "Share trip": a private link for family, sent with the phone's share sheet.
class _ShareTripButton extends ConsumerStatefulWidget {
  const _ShareTripButton({required this.rideId});

  final String rideId;

  @override
  ConsumerState<_ShareTripButton> createState() => _ShareTripButtonState();
}

class _ShareTripButtonState extends ConsumerState<_ShareTripButton> {
  bool _busy = false;

  Future<void> _share() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    setState(() => _busy = true);
    try {
      final link = await ref
          .read(tripSafetyRepositoryProvider)
          .shareLink(widget.rideId, language: Localizations.localeOf(context).languageCode);
      await ref.read(phoneActionsProvider).share(l10n.shareTripMessage(link), origin: origin);
    } catch (e, stack) {
      reportProblem(e, stack);
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      key: const Key('share-trip'),
      onPressed: _busy ? null : _share,
      icon: const Icon(Icons.ios_share_outlined),
      label: Text(context.l10n.shareTrip),
    );
  }
}
