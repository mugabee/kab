import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../trips/places_repository.dart';
import '../trips/trip_repository.dart' show RideSearch;
import '../../l10n/kigali_time.dart';
import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';
import '../rides/money.dart';
import '../rides/ride_time.dart';
import 'notification_repository.dart';

/// Home's top bar: a bell with the number of unread notifications. It updates live.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread =
        ref
            .watch(notificationsProvider)
            .value
            ?.where((n) => !n.isRead)
            .length ??
        0;
    return IconButton(
      key: const Key('notifications-button'),
      tooltip: context.l10n.notificationsTitle,
      onPressed: () async {
        await context.push('/notifications');
        // Some may have arrived while the list was open, and the user saw them too.
        try {
          await ref.read(notificationRepositoryProvider).markAllRead();
        } catch (_) {
          // Offline: they stay unread for next time.
        }
        ref.invalidate(notificationsProvider); // clear the count
      },
      icon: Badge(
        key: const Key('notifications-badge'),
        isLabelVisible: unread > 0,
        // Not red: the guide keeps red for SOS and serious errors.
        backgroundColor: Theme.of(context).colorScheme.primary,
        textColor: Theme.of(context).colorScheme.onPrimary,
        label: Text('$unread'),
        child: const Icon(Icons.notifications_none_outlined),
      ),
    );
  }
}

/// "Notifications": newest first. Opening it marks them all read; the new ones keep
/// their dot until the user leaves the screen.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    // Not awaited: if it fails, they simply stay unread for next time.
    ref.read(notificationRepositoryProvider).markAllRead().ignore();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final list = ref.watch(notificationsProvider);
    return KabScreen(
      title: l10n.notificationsTitle,
      onRefresh: () => ref.refresh(notificationsProvider.future),
      children: switch (list) {
        AsyncData(:final value) when value.isEmpty => [
          Text(l10n.noNotifications, key: const Key('no-notifications')),
        ],
        AsyncData(:final value) => [
          for (final n in value) ...[
            _NotificationCard(n: n),
            const SizedBox(height: 12),
          ],
        ],
        AsyncError() => [Text(l10n.errorGeneric)],
        _ => [const Center(child: CircularProgressIndicator())],
      },
    );
  }
}

class _NotificationCard extends ConsumerWidget {
  const _NotificationCard({required this.n});

  final KabNotification n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final name = n.actorName ?? '';
    final (icon, text) = switch (n.kind) {
      NotificationKind.riderJoined => (
        Icons.person_add_alt_outlined,
        l10n.notifRiderJoined(name),
      ),
      NotificationKind.riderLeft => (
        Icons.person_remove_outlined,
        l10n.notifRiderLeft(name),
      ),
      NotificationKind.shareDropped => (
        Icons.trending_down_outlined,
        l10n.notifShareDropped(formatRwf(n.amountRwf ?? 0)),
      ),
      NotificationKind.rideCancelled => (
        Icons.event_busy_outlined,
        l10n.notifRideCancelled,
      ),
      NotificationKind.tripStarted => (
        Icons.directions_car_outlined,
        l10n.notifTripStarted,
      ),
      NotificationKind.sos => (
        Icons.warning_amber_outlined,
        l10n.notifSos(name),
      ),
      NotificationKind.commissionDue => (
        Icons.account_balance_wallet_outlined,
        l10n.notifCommissionDue(formatRwf(n.amountRwf ?? 0)),
      ),
      NotificationKind.rideRequested => (
        Icons.how_to_reg_outlined,
        l10n.notifRideRequested(name),
      ),
      NotificationKind.requestAccepted => (
        Icons.check_circle_outline,
        l10n.notifRequestAccepted,
      ),
      NotificationKind.requestDeclined => (
        Icons.do_not_disturb_on_outlined,
        l10n.notifRequestDeclined,
      ),
      NotificationKind.rideAlert => (
        Icons.directions_car_outlined,
        l10n.notifRideAlert(name, formatRwf(n.amountRwf ?? 0)),
      ),
      NotificationKind.riderPaid => (
        Icons.payments_outlined,
        l10n.notifRiderPaid(name, formatRwf(n.amountRwf ?? 0)),
      ),
      NotificationKind.driverApproved => (
        Icons.verified_outlined,
        l10n.notifDriverApproved,
      ),
      NotificationKind.driverRejected => (
        Icons.edit_note_outlined,
        l10n.notifDriverRejected,
      ),
      NotificationKind.newApplication => (
        Icons.badge_outlined,
        l10n.notifNewApplication(name),
      ),
      NotificationKind.newReport => (
        Icons.flag_outlined,
        l10n.notifNewReport,
      ),
      NotificationKind.chatMessage => (
        Icons.chat_bubble_outline,
        l10n.notifChatMessage(name),
      ),
      NotificationKind.driverReminder || NotificationKind.riderReminder => (
        Icons.schedule_outlined,
        l10n.notifReminder(n.departureAt == null ? '' : formatKigaliTime(n.departureAt!)),
      ),
      NotificationKind.rideNotStarted => (
        Icons.event_busy_outlined,
        l10n.notifRideNotStarted,
      ),
      NotificationKind.myRideNotStarted => (
        Icons.event_busy_outlined,
        l10n.notifMyRideNotStarted,
      ),
      NotificationKind.tripNotEnded => (
        Icons.flag_outlined,
        l10n.notifTripNotEnded,
      ),
      NotificationKind.tripAutoEnded => (
        Icons.flag_outlined,
        l10n.notifTripAutoEnded,
      ),
      NotificationKind.other => (
        Icons.notifications_none_outlined,
        l10n.notifOther,
      ),
      NotificationKind.tripEnded => (
        Icons.flag_outlined,
        (n.amountRwf ?? 0) > 0
            ? l10n.notifTripEndedPay(formatRwf(n.amountRwf!))
            : l10n.notifTripEndedFree,
      ),
    };
    return Card(
      key: Key('notification-${n.id}'),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(icon),
        title: Text(
          text,
          style: n.isRead ? null : const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          n.departureAt == null
              ? formatKigali(n.createdAt) // not about a ride
              : '${n.pickupLabel} → ${n.dropoffLabel}\n${rideWhen(context, n.departureAt!)}',
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
        ),
        isThreeLine: n.departureAt != null,
        trailing: n.isRead
            ? null
            : Semantics(
                label: l10n.notifNew,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox(width: 10, height: 10),
                ),
              ),
        onTap: () => openNotificationTarget(
          router: GoRouter.of(context),
          places: ref.read(placesRepositoryProvider),
          kind: n.kind,
          rideId: n.rideId,
          title: n.pickupLabel == null ? null : '${n.pickupLabel} → ${n.dropoffLabel}',
        ),
      ),
    );
  }
}

/// Opens the screen a notification is about. Used by the bell's list and when a
/// phone notification is tapped.
Future<void> openNotificationTarget({
  required GoRouter router,
  required PlacesRepository places,
  required NotificationKind kind,
  String? rideId,
  String? title, // the ride's route, when known (the chat shows it)
}) async {
  switch (kind) {
    case NotificationKind.rideAlert when rideId != null:
      await _openAlert(router, places, rideId);
    case NotificationKind.chatMessage when rideId != null:
      router.push('/chat/$rideId', extra: title);
    case NotificationKind.newApplication:
      router.push('/admin/drivers');
    case NotificationKind.driverRejected:
      router.push('/driver/apply'); // shows the reason, and the form to send again
    case NotificationKind.driverApproved || NotificationKind.other:
      router.go('/');
    case NotificationKind.commissionDue:
      router.go('/'); // the driver card on Home shows what he owes
    case NotificationKind.sos || NotificationKind.newReport:
      router.push('/admin/reports'); // admins: SOS alerts are at the top
    default:
      router.push(isDriverNotification(kind) ? '/rides' : '/trips');
  }
}

/// A ride alert opens the search for the alert's route at the ride's time, so the new
/// ride shows among the results. If the alert was removed since, "Where to?" opens.
Future<void> _openAlert(GoRouter router, PlacesRepository places, String rideId) async {
  RideSearch? search;
  try {
    search = await places.alertSearchFor(rideId);
  } catch (_) {
    search = null;
  }
  if (search == null) {
    router.push('/find');
  } else {
    router.push('/find/results', extra: search);
  }
}
