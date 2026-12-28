import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The settings admins can change in the app. [column] is the name in the `settings` table;
/// the database checks the same limits again.
enum KabSetting {
  petrolPrice('petrol_price_rwf', 500, 10000),
  dieselPrice('diesel_price_rwf', 500, 10000),
  commissionPct('commission_pct', 0, 30),
  commissionCollectAt('commission_collect_at_rwf', 1000, 1000000);

  const KabSetting(this.column, this.min, this.max);

  final String column;
  final int min;
  final int max;
}

class AdminSettings {
  const AdminSettings({required this.values, required this.paidRides, required this.phoneBySms});

  final Map<KabSetting, int> values;

  /// Shown only: turning paid rides on needs RURA's approval first.
  final bool paidRides;

  /// Shown only: drivers confirm their phone by SMS (true) or an admin calls them (false).
  final bool phoneBySms;
}

/// One line of the history. [item] is a settings column, or 'blocked_word'.
class SettingChange {
  const SettingChange({required this.item, required this.changedAt, this.oldValue, this.newValue, this.changedBy});

  final String item;
  final String? oldValue;
  final String? newValue;

  /// First name; null when it was changed outside the app or the account is gone.
  final String? changedBy;
  final DateTime changedAt;
}

/// Admin-only (row-level security and the checks inside the functions).
class SettingsRepository {
  SettingsRepository(this._client);

  final SupabaseClient _client;

  Future<AdminSettings> load() async {
    final row = await _client
        .from('settings')
        .select('petrol_price_rwf, diesel_price_rwf, commission_pct, commission_collect_at_rwf, '
            'collect_fuel_shares, driver_phone_check')
        .single();
    return AdminSettings(
      values: {for (final s in KabSetting.values) s: row[s.column] as int},
      paidRides: row['collect_fuel_shares'] as bool,
      phoneBySms: row['driver_phone_check'] == 'sms',
    );
  }

  /// [expected] is the value the admin was looking at. If another admin changed it meanwhile,
  /// the database refuses with KB006.
  Future<void> change(KabSetting setting, {required int expected, required int value}) => _client.rpc(
        'change_setting',
        params: {'item': setting.column, 'expected': expected, 'new_value': value},
      );

  Future<List<String>> words() async {
    final rows = await _client.from('blocked_words').select('word').order('word', ascending: true);
    return [for (final row in rows) row['word'] as String];
  }

  /// False when the word was already in the list.
  Future<bool> addWord(String word) async =>
      await _client.rpc('add_blocked_word', params: {'word': word}) as bool;

  Future<void> removeWord(String word) => _client.rpc('remove_blocked_word', params: {'word': word});

  /// The latest changes, newest first.
  Future<List<SettingChange>> history() async {
    final rows = await _client
        .from('setting_changes')
        .select('item, old_value, new_value, changed_at, changer:profiles(first_name)')
        .order('id', ascending: false)
        .limit(30);
    return [
      for (final row in rows)
        SettingChange(
          item: row['item'] as String,
          oldValue: row['old_value'] as String?,
          newValue: row['new_value'] as String?,
          changedBy: (row['changer'] as Map?)?['first_name'] as String?,
          changedAt: DateTime.parse(row['changed_at'] as String),
        ),
    ];
  }
}

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(Supabase.instance.client),
);

// All three load afresh each time a settings screen opens.
final adminSettingsProvider =
    FutureProvider.autoDispose<AdminSettings>((ref) => ref.watch(settingsRepositoryProvider).load());
final blockedWordsProvider =
    FutureProvider.autoDispose<List<String>>((ref) => ref.watch(settingsRepositoryProvider).words());
final settingHistoryProvider =
    FutureProvider.autoDispose<List<SettingChange>>((ref) => ref.watch(settingsRepositoryProvider).history());
