import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// How a rider can pay the driver. The names match the database's payout_kind, plus cash.
enum PayoutKind { momo, bank, cash }

/// One way to pay a driver: a MoMo number, a bank account, or cash (no number).
class PayoutAccount {
  const PayoutAccount({
    this.id,
    required this.kind,
    this.bankName,
    this.accountName,
    this.accountNumber,
  });

  factory PayoutAccount.fromJson(Map<String, dynamic> r) => PayoutAccount(
    id: r['id'] as String?,
    kind: PayoutKind.values.byName(r['kind'] as String),
    bankName: r['bank_name'] as String?,
    accountName: r['account_name'] as String?,
    accountNumber: r['account_number'] as String?,
  );

  final String? id;
  final PayoutKind kind;
  final String? bankName;
  final String? accountName;
  final String? accountNumber;
}

/// A Rwandan mobile number as the database keeps it (07XXXXXXXX), or null if it isn't one.
/// Accepts spaces and dashes, and +250 or 250 in front.
String? normalizeMomoNumber(String input) {
  var n = input.replaceAll(RegExp(r'[\s-]'), '');
  if (n.startsWith('+250')) n = '0${n.substring(4)}';
  if (n.startsWith('250') && n.length == 12) n = '0${n.substring(3)}';
  return RegExp(r'^07[2389][0-9]{7}$').hasMatch(n) ? n : null;
}

/// A bank account number without spaces, or null if it can't be one.
String? normalizeBankNumber(String input) {
  final n = input.replaceAll(' ', '');
  return RegExp(r'^[0-9A-Za-z-]{5,34}$').hasMatch(n) ? n : null;
}

/// The driver's payment accounts, and what a rider sees after a trip.
/// The database decides who sees what (see 20261217000001_payout_accounts.sql).
class PayoutRepository {
  PayoutRepository(this._client);

  final SupabaseClient _client;

  /// The signed-in driver's MoMo numbers and bank accounts, oldest first.
  Future<List<PayoutAccount>> mine() async {
    final rows = await _client
        .from('payout_accounts')
        .select()
        .order('created_at');
    return [for (final r in rows) PayoutAccount.fromJson(r)];
  }

  Future<void> add({
    required PayoutKind kind,
    String? bankName,
    required String accountName,
    required String accountNumber,
  }) => _client.from('payout_accounts').insert({
    'kind': kind.name,
    'bank_name': bankName,
    'account_name': accountName,
    'account_number': accountNumber,
  });

  Future<void> delete(String id) =>
      _client.from('payout_accounts').delete().eq('id', id);

  Future<bool> acceptsCash() async =>
      await _client.rpc('my_accepts_cash') as bool? ?? true;

  Future<void> setAcceptsCash(bool accepts) =>
      _client.rpc('set_accepts_cash', params: {'accepts': accepts});

  /// How the rider of [bookingId] can pay the driver. Empty when there is nothing to pay.
  Future<List<PayoutAccount>> tripOptions(String bookingId) async {
    final rows = await _client.rpc(
      'trip_payment_options',
      params: {'booking': bookingId},
    ) as List;
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        PayoutAccount.fromJson(r),
    ];
  }
}

final payoutRepositoryProvider = Provider<PayoutRepository>(
  (ref) => PayoutRepository(Supabase.instance.client),
);

final myPayoutAccountsProvider =
    FutureProvider.autoDispose<List<PayoutAccount>>(
      (ref) => ref.watch(payoutRepositoryProvider).mine(),
    );

final acceptsCashProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(payoutRepositoryProvider).acceptsCash(),
);

final tripPaymentOptionsProvider = FutureProvider.autoDispose
    .family<List<PayoutAccount>, String>(
      (ref, bookingId) =>
          ref.watch(payoutRepositoryProvider).tripOptions(bookingId),
    );
