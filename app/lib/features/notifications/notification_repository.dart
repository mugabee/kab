import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// What happened (see the notification_kind enum in the database).
enum NotificationKind {
  riderJoined,
  riderLeft,
  shareDropped,
  rideCancelled,
  tripStarted,
  tripEnded,
  sos,
  commissionDue,
  rideRequested,
  requestAccepted,
  requestDeclined,
  riderPaid,
  rideAlert,
  driverApproved,
  driverRejected,
  newApplication,
  newReport,
  chatMessage,
  driverReminder,
  riderReminder,
  rideNotStarted,
  myRideNotStarted,
  tripNotEnded,
  tripAutoEnded,

  /// A kind this version of the app doesn't know yet (the server can be newer).
  other,
}

/// The app's kind for the database's notification_kind name (also used by phone notifications).
NotificationKind notificationKindFrom(String k) => switch (k) {
  'rider_joined' => NotificationKind.riderJoined,
  'rider_left' => NotificationKind.riderLeft,
  'share_dropped' => NotificationKind.shareDropped,
  'trip_started' => NotificationKind.tripStarted,
  'trip_ended' => NotificationKind.tripEnded,
  'sos' => NotificationKind.sos,
  'commission_due' => NotificationKind.commissionDue,
  'ride_requested' => NotificationKind.rideRequested,
  'request_accepted' => NotificationKind.requestAccepted,
  'request_declined' => NotificationKind.requestDeclined,
  'rider_paid' => NotificationKind.riderPaid,
  'ride_alert' => NotificationKind.rideAlert,
  'ride_cancelled' => NotificationKind.rideCancelled,
  'driver_approved' => NotificationKind.driverApproved,
  'driver_rejected' => NotificationKind.driverRejected,
  'new_application' => NotificationKind.newApplication,
  'new_report' => NotificationKind.newReport,
  'chat_message' => NotificationKind.chatMessage,
  'driver_reminder' => NotificationKind.driverReminder,
  'rider_reminder' => NotificationKind.riderReminder,
  'ride_not_started' => NotificationKind.rideNotStarted,
  'my_ride_not_started' => NotificationKind.myRideNotStarted,
  'trip_not_ended' => NotificationKind.tripNotEnded,
  'trip_auto_ended' => NotificationKind.tripAutoEnded,
  _ => NotificationKind.other,
};

/// One notification, with the ride it is about (if any). The app writes the sentence in the
/// user's language from these fields.
class KabNotification {
  const KabNotification({
    required this.id,
    required this.kind,
    this.rideId,
    this.pickupLabel,
    this.dropoffLabel,
    this.departureAt,
    this.actorName,
    this.amountRwf,
    required this.createdAt,
    required this.isRead,
  });

  factory KabNotification.fromJson(Map<String, dynamic> r) => KabNotification(
    id: r['notification_id'] as String,
    kind: notificationKindFrom(r['kind'] as String),
    rideId: r['ride_id'] as String?,
    pickupLabel: r['pickup_label'] as String?,
    dropoffLabel: r['dropoff_label'] as String?,
    departureAt: r['departure_at'] == null ? null : DateTime.parse(r['departure_at'] as String).toUtc(),
    actorName: r['actor_name'] as String?,
    amountRwf: r['amount_rwf'] as int?,
    createdAt: DateTime.parse(r['created_at'] as String).toUtc(),
    isRead: r['is_read'] as bool,
  );

  final String id;
  final NotificationKind kind;
  final String? rideId; // null when it isn't about a ride (an application, for example)
  final String? pickupLabel;
  final String? dropoffLabel;
  final DateTime? departureAt; // UTC
  final String? actorName;
  final int? amountRwf;
  final DateTime createdAt; // UTC
  final bool isRead;

  /// Riders' notifications lead to "Your trips"; drivers' to "Your rides".
  bool get forDriver => isDriverNotification(kind);
}

/// Notifications about the driver's own ride (they lead to "Your rides").
bool isDriverNotification(NotificationKind kind) =>
    kind == NotificationKind.riderJoined ||
    kind == NotificationKind.riderLeft ||
    kind == NotificationKind.rideRequested ||
    kind == NotificationKind.driverReminder ||
    kind == NotificationKind.myRideNotStarted ||
    kind == NotificationKind.tripNotEnded ||
    kind == NotificationKind.tripAutoEnded ||
    kind == NotificationKind.riderPaid;

/// The signed-in user's notifications. The database makes them (when someone joins,
/// leaves or a ride is cancelled); the app only reads them and marks them read.
class NotificationRepository {
  NotificationRepository(this._client);

  final SupabaseClient _client;

  Future<List<KabNotification>> mine() async {
    final rows = await _client.rpc('my_notifications') as List;
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        KabNotification.fromJson(r),
    ];
  }

  Future<void> markAllRead() => _client.rpc('mark_notifications_read');

  /// Fires whenever a new notification arrives for the signed-in user, while listened to.
  Stream<void> arrivals() {
    final me = _client.auth.currentUser?.id;
    if (me == null) return const Stream.empty();
    late final RealtimeChannel channel;
    final controller = StreamController<void>(
      onCancel: () => _client.removeChannel(channel),
    );
    channel = _client
        .channel('notifications-$me')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: me,
          ),
          callback: (_) => controller.add(null),
        )
        .subscribe();
    return controller.stream;
  }
}

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => NotificationRepository(Supabase.instance.client),
);

/// The user's notifications, newest first. Loads again whenever a new one arrives.
final notificationsProvider = StreamProvider.autoDispose<List<KabNotification>>(
  (ref) async* {
    final repo = ref.watch(notificationRepositoryProvider);
    yield await repo.mine();
    await for (final _ in repo.arrivals()) {
      yield await repo.mine();
    }
  },
);

/// Calls [reload] when a new notification of one of these [kinds] arrives.
void reloadOnNotification(Ref ref, Set<NotificationKind> kinds, void Function() reload) =>
    ref.listen(notificationsProvider, (previous, next) {
      if (hasNew(previous, next, kinds)) reload();
    });

/// Whether [next] has a notification of one of these [kinds] that [previous] didn't have.
bool hasNew(
  AsyncValue<List<KabNotification>>? previous,
  AsyncValue<List<KabNotification>> next,
  Set<NotificationKind> kinds,
) {
  if (previous is! AsyncData<List<KabNotification>> || next is! AsyncData<List<KabNotification>>) return false;
  final seen = {for (final n in previous.value) n.id};
  return next.value.any((n) => kinds.contains(n.kind) && !seen.contains(n.id));
}
