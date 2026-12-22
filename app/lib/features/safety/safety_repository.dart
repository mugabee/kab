import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../notifications/notification_repository.dart';

/// Why someone is reported. The names match the database's report_reason.
enum ReportReason {
  unsafeDriving,
  harassment,
  inappropriateMessages,
  noShow,
  other,
}

String _dbName(ReportReason r) => switch (r) {
  ReportReason.unsafeDriving => 'unsafe_driving',
  ReportReason.harassment => 'harassment',
  ReportReason.inappropriateMessages => 'inappropriate_messages',
  ReportReason.noShow => 'no_show',
  ReportReason.other => 'other',
};

ReportReason _fromDb(String s) =>
    ReportReason.values.firstWhere((r) => _dbName(r) == s);

/// An open report, for admins (see open_reports() in the database).
class OpenReport {
  const OpenReport({
    required this.id,
    required this.reason,
    this.details,
    required this.createdAt,
    required this.reporterFirstName,
    required this.reportedId,
    required this.reportedFirstName,
    required this.reportedSuspended,
    this.rideLabel,
    this.rideDepartureAt,
    this.reporterPhone,
    this.reportedPhone,
  });

  factory OpenReport.fromJson(Map<String, dynamic> r) => OpenReport(
    id: r['report_id'] as String,
    reason: _fromDb(r['reason'] as String),
    details: r['details'] as String?,
    createdAt: DateTime.parse(r['created_at'] as String).toUtc(),
    reporterFirstName: r['reporter_first_name'] as String? ?? '',
    reportedId: r['reported_id'] as String,
    reportedFirstName: r['reported_first_name'] as String? ?? '',
    reportedSuspended: r['reported_is_suspended'] as bool,
    rideLabel: r['ride_pickup_label'] == null
        ? null
        : '${r['ride_pickup_label']} → ${r['ride_dropoff_label']}',
    rideDepartureAt: r['ride_departure_at'] == null
        ? null
        : DateTime.parse(r['ride_departure_at'] as String).toUtc(),
    reporterPhone: r['reporter_phone'] as String?,
    reportedPhone: r['reported_phone'] as String?,
  );

  final String id;
  final ReportReason reason;
  final String? details;
  final DateTime createdAt;
  final String reporterFirstName;
  final String reportedId;
  final String reportedFirstName;
  final bool reportedSuspended;
  final String? rideLabel;
  final DateTime? rideDepartureAt;

  /// For the admin to call them ("+2507xxxxxxxx"), if they gave a number.
  final String? reporterPhone;
  final String? reportedPhone;
}

/// Someone you blocked.
class BlockedPerson {
  const BlockedPerson({required this.id, required this.firstName});

  final String id;
  final String firstName;
}

/// A coming ride that you and the person you just blocked are both on.
class SharedRide {
  const SharedRide({
    this.bookingId,
    required this.pickupLabel,
    required this.dropoffLabel,
    required this.departureAt,
  });

  /// Your booking, to leave the ride; null when you are its driver.
  final String? bookingId;
  final String pickupLabel;
  final String dropoffLabel;
  final DateTime departureAt; // UTC
}

/// Someone who can't use KAB until an admin lifts the suspension.
class SuspendedPerson {
  const SuspendedPerson({required this.id, required this.firstName});

  final String id;
  final String firstName;
}

/// Reporting people, and the admins' review of reports. All checks are in the database.
class SafetyRepository {
  SafetyRepository(this._client);

  final SupabaseClient _client;

  Future<void> report({
    required String userId,
    required String rideId,
    required ReportReason reason,
    String? details,
  }) => _client.rpc(
    'report_user',
    params: {
      'reported': userId,
      'ride': rideId,
      'reason': _dbName(reason),
      'details': details,
    },
  );

  Future<List<OpenReport>> openReports() async {
    final rows = await _client.rpc('open_reports') as List;
    return [
      for (final r in rows.cast<Map<String, dynamic>>()) OpenReport.fromJson(r),
    ];
  }

  Future<void> resolve(String reportId, {String? note}) =>
      _client.rpc('resolve_report', params: {'report': reportId, 'note': note});

  /// Blocks someone (they are not told). Returns the coming rides you share with them.
  Future<List<SharedRide>> block(String userId) async {
    final rows = await _client.rpc('block_person', params: {'person': userId}) as List;
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        SharedRide(
          bookingId: r['booking_id'] as String?,
          pickupLabel: r['pickup_label'] as String,
          dropoffLabel: r['dropoff_label'] as String,
          departureAt: DateTime.parse(r['departure_at'] as String).toUtc(),
        ),
    ];
  }

  Future<void> unblock(String userId) => _client.rpc('unblock_person', params: {'person': userId});

  Future<List<BlockedPerson>> blockedPeople() async {
    final rows = await _client.rpc('my_blocked_people') as List;
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        BlockedPerson(id: r['user_id'] as String, firstName: r['first_name'] as String? ?? ''),
    ];
  }

  /// Everyone suspended now, for admins (deleted accounts are not listed).
  Future<List<SuspendedPerson>> suspendedPeople() async {
    final rows = await _client.rpc('suspended_people') as List;
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        SuspendedPerson(id: r['user_id'] as String, firstName: r['first_name'] as String? ?? ''),
    ];
  }

  Future<void> setSuspended(String userId, bool suspended) => _client.rpc(
    'set_user_suspended',
    params: {'target': userId, 'suspended': suspended},
  );
}

final safetyRepositoryProvider = Provider<SafetyRepository>(
  (ref) => SafetyRepository(Supabase.instance.client),
);

final openReportsProvider = FutureProvider.autoDispose<List<OpenReport>>((ref) {
  reloadOnNotification(ref, {NotificationKind.newReport}, ref.invalidateSelf);
  return ref.watch(safetyRepositoryProvider).openReports();
});

final suspendedPeopleProvider = FutureProvider.autoDispose<List<SuspendedPerson>>(
  (ref) => ref.watch(safetyRepositoryProvider).suspendedPeople(),
);

final blockedPeopleProvider = FutureProvider.autoDispose<List<BlockedPerson>>(
  (ref) => ref.watch(safetyRepositoryProvider).blockedPeople(),
);
