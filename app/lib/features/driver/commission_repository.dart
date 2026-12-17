import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// What the signed-in driver owes KAB: 10% of every boarded rider's share, counted when the
/// trip ends. The database counts it (see 20261217000002_commission.sql); the app only shows it.
class CommissionStatus {
  const CommissionStatus({
    required this.owed,
    required this.collectAt,
    required this.pct,
    required this.blocked,
  });

  factory CommissionStatus.fromJson(Map<String, dynamic> r) => CommissionStatus(
    owed: r['owed_rwf'] as int,
    collectAt: r['collect_at_rwf'] as int,
    pct: r['pct'] as int,
    blocked: r['blocked'] as bool,
  );

  /// RWF owed now.
  final int owed;

  /// KAB collects once this much is owed (and blocks new rides until it is paid).
  final int collectAt;
  final int pct;
  final bool blocked;
}

/// One driver's balance, for admins.
class CommissionBalance {
  const CommissionBalance({
    required this.driverId,
    required this.firstName,
    required this.owed,
    required this.blocked,
  });

  factory CommissionBalance.fromJson(Map<String, dynamic> r) => CommissionBalance(
    driverId: r['driver_id'] as String,
    firstName: r['first_name'] as String? ?? '',
    owed: r['owed_rwf'] as int,
    blocked: r['blocked'] as bool,
  );

  final String driverId;
  final String firstName;
  final int owed;
  final bool blocked;
}

/// The database error when a driver who owes KAB tries to post a ride (see check_commission_paid()).
const commissionBlockedCode = 'KB001';

/// What the driver owes, from that error; null if the error is something else.
int? owedFromError(Object error) => error is PostgrestException && error.code == commissionBlockedCode
    ? int.tryParse('${error.details}')
    : null;

class CommissionRepository {
  CommissionRepository(this._client);

  final SupabaseClient _client;

  /// Null when the user isn't a driver.
  Future<CommissionStatus?> mine() async {
    final rows = await _client.rpc('my_commission') as List;
    return rows.isEmpty ? null : CommissionStatus.fromJson(rows.first as Map<String, dynamic>);
  }

  /// Admins: drivers who owe something, most first.
  Future<List<CommissionBalance>> balances() async {
    final rows = await _client.rpc('commission_balances') as List;
    return [for (final r in rows.cast<Map<String, dynamic>>()) CommissionBalance.fromJson(r)];
  }

  /// Admins: a payment received from a driver ('momo', 'bank' or 'cash').
  Future<void> recordPayment(String driverId, int amount, String method) => _client.rpc(
    'record_commission_payment',
    params: {'driver': driverId, 'amount': amount, 'method': method},
  );
}

final commissionRepositoryProvider = Provider<CommissionRepository>(
  (ref) => CommissionRepository(Supabase.instance.client),
);

final myCommissionProvider = FutureProvider.autoDispose<CommissionStatus?>(
  (ref) => ref.watch(commissionRepositoryProvider).mine(),
);

final commissionBalancesProvider = FutureProvider.autoDispose<List<CommissionBalance>>(
  (ref) => ref.watch(commissionRepositoryProvider).balances(),
);
