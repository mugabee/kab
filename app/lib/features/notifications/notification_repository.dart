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
  _ => NotificationKind.rideCancelled,
};

/// One notification, with the ride it is about. The app writes the sentence in the
/// user's language from these fields.
class KabNotification {
  const KabNotification({
    required this.id,
    required this.kind,
    required this.rideId,
    required this.pickupLabel,
    required this.dropoffLabel,
    required this.departureAt,
    this.actorName,
    this.amountRwf,
    required this.createdAt,
    required this.isRead,
  });

  factory KabNotification.fromJson(Map<String, dynamic> r) => KabNotification(
    id: r['notification_id'] as String,
    kind: notificationKindFrom(r['kind'] as String),
    rideId: r['ride_id'] as String,
    pickupLabel: r['pickup_label'] as String,
    dropoffLabel: r['dropoff_label'] as String,
    departureAt: DateTime.parse(r['departure_at'] as String).toUtc(),
    actorName: r['actor_name'] as String?,
    amountRwf: r['amount_rwf'] as int?,
    createdAt: DateTime.parse(r['created_at'] as String).toUtc(),
    isRead: r['is_read'] as bool,
  );

  final String id;
  final NotificationKind kind;
  final String rideId;
  final String pickupLabel;
  final String dropoffLabel;
  final DateTime departureAt; // UTC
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
