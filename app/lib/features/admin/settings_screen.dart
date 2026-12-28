import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../l10n/app_localizations.dart';
import '../../l10n/kigali_time.dart';
import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';
import '../crash/crash_reports.dart';
import '../rides/money.dart';
import 'settings_repository.dart';

String _name(AppLocalizations l10n, KabSetting s) => switch (s) {
      KabSetting.petrolPrice => l10n.petrol,
      KabSetting.dieselPrice => l10n.diesel,
      KabSetting.commissionPct => l10n.settingCommissionPct,
      KabSetting.commissionCollectAt => l10n.settingCollectAt,
    };

String _value(AppLocalizations l10n, KabSetting s, int value) => switch (s) {
      KabSetting.petrolPrice || KabSetting.dieselPrice => l10n.pricePerLitre(formatRwf(value)),
      KabSetting.commissionPct => '$value%',
      KabSetting.commissionCollectAt => formatRwf(value),
    };

/// Home, for admins: opens the settings.
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      key: const Key('settings-card'),
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: const Icon(Icons.tune_outlined),
        title: Text(l10n.adminSettingsTitle),
        subtitle: Text(l10n.adminSettingsNote),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/admin/settings'),
      ),
    );
  }
}

/// Admins: fuel prices, the commission, the chat word list, and who changed what.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settings = ref.watch(adminSettingsProvider);
    final history = ref.watch(settingHistoryProvider);
    return KabScreen(
      title: l10n.adminSettingsTitle,
      onRefresh: () {
        ref.invalidate(settingHistoryProvider);
        return ref.refresh(adminSettingsProvider.future);
      },
      children: switch (settings) {
        AsyncValue(:final value?) => [
            _Section(l10n.settingFuelPrices, note: l10n.settingFuelNote),
            _SettingRow(KabSetting.petrolPrice, value.values[KabSetting.petrolPrice]!),
            _SettingRow(KabSetting.dieselPrice, value.values[KabSetting.dieselPrice]!),
            const SizedBox(height: 24),
            _Section(l10n.settingCommission, note: l10n.settingCommissionNote),
            _SettingRow(KabSetting.commissionPct, value.values[KabSetting.commissionPct]!),
            _SettingRow(KabSetting.commissionCollectAt, value.values[KabSetting.commissionCollectAt]!),
            const SizedBox(height: 24),
            _Section(l10n.settingChat),
            Card(
              child: ListTile(
                key: const Key('settings-words'),
                title: Text(l10n.wordsTitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await context.push('/admin/settings/words');
                  ref.invalidate(settingHistoryProvider);
                },
              ),
            ),
            const SizedBox(height: 24),
            _Section(l10n.settingFixed, note: l10n.settingFixedNote),
            _FixedRow(l10n.settingPaidRides, value.paidRides ? l10n.settingOn : l10n.settingOff),
            _FixedRow(l10n.settingPhoneCheck, value.phoneBySms ? l10n.settingBySms : l10n.settingByCall),
            const SizedBox(height: 24),
            _Section(l10n.settingHistory),
            ...switch (history) {
              AsyncValue(:final value?) when value.isEmpty => [
                  Text(l10n.settingHistoryNone, key: const Key('history-none')),
                ],
              AsyncValue(:final value?) => [for (final c in value) _HistoryLine(c)],
              AsyncError() => [Text(l10n.errorGeneric)],
              _ => [const Center(child: CircularProgressIndicator())],
            },
          ],
        AsyncError() => [Text(l10n.errorGeneric)],
        _ => [const Center(child: CircularProgressIndicator())],
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, {this.note});

  final String title;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          if (note != null) ...[
            const SizedBox(height: 4),
            Text(note!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ],
      ),
    );
  }
}

/// A setting with its value; tapping it opens the sheet to change it.
class _SettingRow extends ConsumerWidget {
  const _SettingRow(this.setting, this.value);

  final KabSetting setting;
  final int value;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          key: Key('setting-${setting.name}'),
          title: Text(_name(l10n, setting)),
          subtitle: Text(_value(l10n, setting, value)),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () async {
            final result = await showModalBottomSheet<_Result>(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              builder: (_) => _ChangeSheet(setting: setting, current: value),
            );
            if (result == null || !context.mounted) return;
            ref.invalidate(adminSettingsProvider);
            ref.invalidate(settingHistoryProvider);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(result == _Result.saved ? l10n.settingSaved : l10n.settingChangedMeanwhile),
            ));
          },
        ),
      ),
    );
  }
}

class _FixedRow extends StatelessWidget {
  const _FixedRow(this.title, this.value);

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Card(child: ListTile(title: Text(title), subtitle: Text(value))),
      );
}

enum _Result { saved, changedMeanwhile }

class _ChangeSheet extends ConsumerStatefulWidget {
  const _ChangeSheet({required this.setting, required this.current});

  final KabSetting setting;
  final int current;

  @override
  ConsumerState<_ChangeSheet> createState() => _ChangeSheetState();
}

class _ChangeSheetState extends ConsumerState<_ChangeSheet> {
  late final _field = TextEditingController(text: '${widget.current}');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final s = widget.setting;
    final value = int.tryParse(_field.text);
    if (value == null || value < s.min || value > s.max) {
      setState(() => _error = l10n.settingRange(_value(l10n, s, s.min), _value(l10n, s, s.max)));
      return;
    }
    if (value == widget.current) {
      Navigator.pop(context);
      return;
    }
    setState(() => _error = null);
    // Old and new side by side: a last chance to notice a typing mistake.
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(_name(l10n, s)),
        content: Text(l10n.settingConfirm(_value(l10n, s, widget.current), _value(l10n, s, value))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(l10n.cancel)),
          TextButton(
            key: const Key('setting-confirm'),
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l10n.change),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(settingsRepositoryProvider).change(s, expected: widget.current, value: value);
      if (mounted) Navigator.pop(context, _Result.saved);
    } catch (e, stack) {
      reportProblem(e, stack);
      if (!mounted) return;
      if (e is PostgrestException && e.code == 'KB006') {
        Navigator.pop(context, _Result.changedMeanwhile);
      } else {
        setState(() {
          _saving = false;
          _error = l10n.errorGeneric;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final fuel = widget.setting == KabSetting.petrolPrice || widget.setting == KabSetting.dieselPrice;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_name(l10n, widget.setting), style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(l10n.settingNow(_value(l10n, widget.setting, widget.current))),
            if (!fuel) ...[
              const SizedBox(height: 8),
              // The terms of use give these numbers to drivers.
              Text(l10n.settingTermsNote, style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: 16),
            TextField(
              key: const Key('setting-field'),
              controller: _field,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: l10n.settingNewValue,
                suffixText: widget.setting == KabSetting.commissionPct ? '%' : 'RWF',
                errorText: _error,
                errorMaxLines: 4,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('setting-save'),
              onPressed: _saving ? null : _save,
              child: Text(l10n.save),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryLine extends StatelessWidget {
  const _HistoryLine(this.change);

  final SettingChange change;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final known = KabSetting.values.where((s) => s.column == change.item).firstOrNull;
    String show(String? raw) {
      final number = int.tryParse(raw ?? '');
      return known != null && number != null ? _value(l10n, known, number) : raw ?? '';
    }

    final what = switch (change) {
      SettingChange(item: 'blocked_word', :final newValue?) => l10n.historyWordAdded(newValue),
      SettingChange(item: 'blocked_word') => l10n.historyWordRemoved(change.oldValue ?? ''),
      // Settings the app doesn't show keep their database name; only admins see this.
      _ => '${known == null ? change.item : _name(l10n, known)}: '
          '${show(change.oldValue)} → ${show(change.newValue)}',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(what),
          Text(
            '${change.changedBy ?? l10n.historyOutsideApp} · ${formatKigali(change.changedAt)}',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Admins: words that chat messages may not contain.
class BlockedWordsScreen extends ConsumerStatefulWidget {
  const BlockedWordsScreen({super.key});

  @override
  ConsumerState<BlockedWordsScreen> createState() => _BlockedWordsScreenState();
}

class _BlockedWordsScreenState extends ConsumerState<BlockedWordsScreen> {
  final _field = TextEditingController();
  bool _busy = false;
  String? _error;

  /// Shown under the field, not in a bar at the bottom: that would cover "Add word".
  String? _done;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final l10n = context.l10n;
    final word = _field.text.trim();
    // One word: letters, numbers and apostrophes, as the database accepts them.
    if (!RegExp(r"^[\p{L}\p{N}'’]{2,40}$", unicode: true).hasMatch(word)) {
      setState(() {
        _error = l10n.wordInvalid;
        _done = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _done = null;
    });
    try {
      final added = await ref.read(settingsRepositoryProvider).addWord(word);
      if (!mounted) return;
      if (!added) {
        setState(() => _error = l10n.wordAlready);
        return;
      }
      _field.clear();
      ref.invalidate(blockedWordsProvider);
      setState(() => _done = l10n.wordAdded(word.toLowerCase()));
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) setState(() => _error = l10n.errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(String word) async {
    final l10n = context.l10n;
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        content: Text(l10n.wordRemoveAsk(word)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(l10n.cancel)),
          TextButton(
            key: const Key('word-remove-confirm'),
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l10n.wordRemove),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    try {
      await ref.read(settingsRepositoryProvider).removeWord(word);
      if (!mounted) return;
      ref.invalidate(blockedWordsProvider);
      setState(() {
        _error = null;
        _done = l10n.wordRemoved(word);
      });
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) setState(() => _error = l10n.errorGeneric);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final words = ref.watch(blockedWordsProvider);
    return KabScreen(
      title: l10n.wordsTitle,
      onRefresh: () => ref.refresh(blockedWordsProvider.future),
      mainButton: FilledButton(
        key: const Key('word-add'),
        onPressed: _busy ? null : _add,
        child: Text(l10n.wordAdd),
      ),
      children: [
        Text(l10n.wordsNote),
        const SizedBox(height: 16),
        TextField(
          key: const Key('word-field'),
          controller: _field,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(labelText: l10n.wordNew, helperText: _done, errorText: _error, errorMaxLines: 4),
          onSubmitted: (_) => _busy ? null : _add(),
        ),
        const SizedBox(height: 24),
        ...switch (words) {
          AsyncValue(:final value?) => [
              for (final word in value)
                Card(
                  child: ListTile(
                    key: Key('word-$word'),
                    title: Text(word),
                    trailing: IconButton(
                      key: Key('word-remove-$word'),
                      tooltip: l10n.wordRemove,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _remove(word),
                    ),
                  ),
                ),
            ],
          AsyncError() => [Text(l10n.errorGeneric)],
          _ => [const Center(child: CircularProgressIndicator())],
        },
      ],
    );
  }
}
