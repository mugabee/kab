import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The totals at the top of the wallet (see wallet_summary() in the database).
class WalletSummary {
  const WalletSummary({
    this.oweNow = 0,
    this.paidThisMonth = 0,
    this.receivedThisMonth = 0,
    this.stillDueFromRiders = 0,
    this.commissionOwed = 0,
  });

  final int oweNow; // rider: travel costs not paid yet
  final int paidThisMonth; // rider
  final int receivedThisMonth; // driver: what he marked as received
  final int stillDueFromRiders; // driver
  final int commissionOwed; // driver: what he owes KAB
}

/// A trip the rider boarded that had a travel cost.
class Payment {
  const Payment({
    required this.rideId,
    required this.departureAt,
    required this.pickupLabel,
    required this.dropoffLabel,
    required this.driverFirstName,
    required this.amount,
    this.seats = 1,
    this.paidMethod,
  });

  final String rideId;
  final DateTime departureAt;
  final String pickupLabel;
  final String dropoffLabel;
  final String driverFirstName;
  final int amount;
  final int seats;
  final String? paidMethod; // momo, bank, cash; null = not paid yet

  bool get paid => paidMethod != null;
}

/// A finished trip of the driver's, with riders on board.
class Earning {
  const Earning({
    required this.rideId,
    required this.departureAt,
    required this.pickupLabel,
    required this.dropoffLabel,
    required this.seatsBoarded,
    required this.due,
    required this.received,
    required this.commission,
  });

  final String rideId;
  final DateTime departureAt;
  final String pickupLabel;
  final String dropoffLabel;
  final int seatsBoarded;
  final int due;
  final int received;
  final int commission;
}

/// A payment the driver made to KAB.
class CommissionPayment {
  const CommissionPayment({required this.paidAt, required this.amount, required this.method});

  final DateTime paidAt;
  final int amount;
  final String method;
}

class Wallet {
  const Wallet({
    this.summary = const WalletSummary(),
    this.payments = const [],
    this.earnings = const [],
    this.commissionPayments = const [],
  });

  final WalletSummary summary;
  final List<Payment> payments;
  final List<Earning> earnings;
  final List<CommissionPayment> commissionPayments;
}

/// Reads the wallet. KAB never holds money: all of this is added up by the
/// database from the trips already recorded, for the signed-in user only.
class WalletRepository {
  WalletRepository(this._client);

  final SupabaseClient _client;

  Future<Wallet> load() async {
    final results = await Future.wait([
      _client.rpc('wallet_summary'),
      _client.rpc('my_payments'),
      _client.rpc('my_earnings'),
      _client.rpc('my_commission_payments'),
    ]);
    List<Map<String, dynamic>> rows(int i) => (results[i] as List).cast<Map<String, dynamic>>();
    DateTime at(Object? v) => DateTime.parse(v as String).toUtc();
    final s = rows(0).firstOrNull ?? const {};
    return Wallet(
      summary: WalletSummary(
        oweNow: s['owe_now_rwf'] as int? ?? 0,
        paidThisMonth: s['paid_this_month_rwf'] as int? ?? 0,
        receivedThisMonth: s['received_this_month_rwf'] as int? ?? 0,
        stillDueFromRiders: s['still_due_from_riders_rwf'] as int? ?? 0,
        commissionOwed: s['commission_owed_rwf'] as int? ?? 0,
      ),
      payments: [
        for (final r in rows(1))
          Payment(
            rideId: r['ride_id'] as String,
            departureAt: at(r['departure_at']),
            pickupLabel: r['pickup_label'] as String,
            dropoffLabel: r['dropoff_label'] as String,
            driverFirstName: r['driver_first_name'] as String? ?? '',
            amount: r['amount_rwf'] as int,
            seats: r['seats'] as int? ?? 1,
            paidMethod: r['paid_method'] as String?,
          ),
      ],
      earnings: [
        for (final r in rows(2))
          Earning(
            rideId: r['ride_id'] as String,
            departureAt: at(r['departure_at']),
            pickupLabel: r['pickup_label'] as String,
            dropoffLabel: r['dropoff_label'] as String,
            seatsBoarded: r['seats_boarded'] as int,
            due: r['due_rwf'] as int,
            received: r['received_rwf'] as int,
            commission: r['commission_rwf'] as int,
          ),
      ],
      commissionPayments: [
        for (final r in rows(3))
          CommissionPayment(paidAt: at(r['paid_at']), amount: r['amount_rwf'] as int, method: r['method'] as String),
      ],
    );
  }
}

final walletRepositoryProvider = Provider<WalletRepository>(
  (ref) => WalletRepository(Supabase.instance.client),
);

final walletProvider = FutureProvider.autoDispose<Wallet>((ref) => ref.watch(walletRepositoryProvider).load());
