import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../crash/crash_reports.dart';
import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';
import 'payout_repository.dart';

/// At most this many MoMo numbers and bank accounts (the database refuses more).
const maxPayoutAccounts = 5;

/// "How riders pay you": the driver's MoMo numbers, bank accounts and whether he accepts cash.
/// Riders see them only after a trip they were on, to pay the driver directly.
class PayoutScreen extends ConsumerWidget {
  const PayoutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final accounts = ref.watch(myPayoutAccountsProvider);
    final cash = ref.watch(acceptsCashProvider);
    final list = accounts.value ?? const <PayoutAccount>[];
    final full = list.length >= maxPayoutAccounts;
    return KabScreen(
      title: l10n.payoutTitle,
      onRefresh: () async {
        ref.invalidate(myPayoutAccountsProvider);
        ref.invalidate(acceptsCashProvider);
      },
      mainButton: FilledButton(
        key: const Key('payout-add'),
        onPressed: accounts.hasValue && !full
            ? () => _showAddSheet(context)
            : null,
        child: Text(l10n.payoutAdd),
      ),
      children: [
        Text(l10n.payoutIntro, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 16),
        switch (accounts) {
          AsyncError() => Text(l10n.errorGeneric),
          AsyncData() => Column(
            children: [
              for (final a in list) ...[
                _AccountCard(account: a),
                const SizedBox(height: 12),
              ],
            ],
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
        Card(
          child: SwitchListTile(
            key: const Key('payout-cash'),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
            secondary: const Icon(Icons.payments_outlined),
            title: Text(l10n.payoutAcceptsCash),
            value: cash.value ?? true,
            onChanged: cash.hasValue
                ? (value) async {
                    try {
                      await ref
                          .read(payoutRepositoryProvider)
                          .setAcceptsCash(value);
                    } catch (e, stack) {
                      reportProblem(e, stack);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.errorGeneric)),
                        );
                      }
                    }
                    ref.invalidate(acceptsCashProvider);
                  }
                : null,
          ),
        ),
        if (accounts.hasValue && list.isEmpty && cash.value == false) ...[
          const SizedBox(height: 12),
          Text(
            l10n.payoutNone,
            key: const Key('payout-none'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
        if (full) ...[
          const SizedBox(height: 12),
          Text(l10n.payoutLimit, style: theme.textTheme.bodySmall),
        ],
      ],
    );
  }

  Future<void> _showAddSheet(BuildContext context) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => const _AddAccountSheet(),
      );
}

/// How one account is shown: "MoMo · 078 123 4567 · Jean Habimana".
String payoutTitleLine(BuildContext context, PayoutAccount a) {
  final l10n = context.l10n;
  return switch (a.kind) {
    PayoutKind.momo =>
      '${l10n.payMomo} · ${formatPhoneLocal(a.accountNumber ?? '')}',
    PayoutKind.bank =>
      '${a.bankName ?? l10n.payBank} · ${a.accountNumber ?? ''}',
    PayoutKind.cash => l10n.payCash,
  };
}

/// 0781234567 → 078 123 4567, easier to read and to type into MoMo.
String formatPhoneLocal(String n) => n.length == 10
    ? '${n.substring(0, 3)} ${n.substring(3, 6)} ${n.substring(6)}'
    : n;

IconData payoutIcon(PayoutKind kind) => switch (kind) {
  PayoutKind.momo => Icons.phone_android_outlined,
  PayoutKind.bank => Icons.account_balance_outlined,
  PayoutKind.cash => Icons.payments_outlined,
};

class _AccountCard extends ConsumerWidget {
  const _AccountCard({required this.account});

  final PayoutAccount account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Card(
      key: Key('payout-${account.id}'),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(payoutIcon(account.kind)),
        title: Text(payoutTitleLine(context, account)),
        subtitle: Text(account.accountName ?? ''),
        trailing: IconButton(
          key: Key('payout-remove-${account.id}'),
          tooltip: l10n.payoutRemove,
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            final yes = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(l10n.payoutRemoveQuestion),
                content: Text(payoutTitleLine(context, account)),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(l10n.cancel),
                  ),
                  TextButton(
                    key: const Key('payout-remove-confirm'),
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(l10n.payoutRemove),
                  ),
                ],
              ),
            );
            if (yes != true) return;
            try {
              await ref.read(payoutRepositoryProvider).delete(account.id!);
            } catch (e, stack) {
              reportProblem(e, stack);
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
              }
            }
            ref.invalidate(myPayoutAccountsProvider);
          },
        ),
      ),
    );
  }
}

/// Add a MoMo number or a bank account.
class _AddAccountSheet extends ConsumerStatefulWidget {
  const _AddAccountSheet();

  @override
  ConsumerState<_AddAccountSheet> createState() => _AddAccountSheetState();
}

class _AddAccountSheetState extends ConsumerState<_AddAccountSheet> {
  PayoutKind _kind = PayoutKind.momo;
  final _bank = TextEditingController();
  final _name = TextEditingController();
  final _number = TextEditingController();
  bool _tried = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _bank.dispose();
    _name.dispose();
    _number.dispose();
    super.dispose();
  }

  bool get _isBank => _kind == PayoutKind.bank;

  String? get _cleanNumber => _isBank
      ? normalizeBankNumber(_number.text)
      : normalizeMomoNumber(_number.text);

  String? _bankError() => _isBank && _bank.text.trim().length < 2
      ? context.l10n.payoutBankNameInvalid
      : null;
  String? _nameError() =>
      _name.text.trim().length < 2 ? context.l10n.payoutNameInvalid : null;
  String? _numberError() => _cleanNumber == null
      ? (_isBank
            ? context.l10n.payoutBankInvalid
            : context.l10n.payoutMomoInvalid)
      : null;

  Future<void> _save() async {
    setState(() => _tried = true);
    if (_bankError() != null ||
        _nameError() != null ||
        _numberError() != null) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(payoutRepositoryProvider)
          .add(
            kind: _kind,
            bankName: _isBank ? _bank.text.trim() : null,
            accountName: _name.text.trim(),
            accountNumber: _cleanNumber!,
          );
      ref.invalidate(myPayoutAccountsProvider);
      if (mounted) Navigator.pop(context);
    } on PostgrestException catch (e) {
      // 23505: the same number twice; 42501: already 5 accounts.
      setState(
        () => _error = switch (e.code) {
          '23505' => context.l10n.payoutDuplicate,
          '42501' => context.l10n.payoutLimit,
          _ => context.l10n.errorGeneric,
        },
      );
    } catch (e, stack) {
      reportProblem(e, stack);
      setState(() => _error = context.l10n.errorGeneric);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.payoutAdd, style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            SegmentedButton<PayoutKind>(
              key: const Key('payout-kind'),
              segments: [
                ButtonSegment(
                  value: PayoutKind.momo,
                  label: Text(l10n.payMomo),
                  icon: Icon(payoutIcon(PayoutKind.momo)),
                ),
                ButtonSegment(
                  value: PayoutKind.bank,
                  label: Text(l10n.payBank),
                  icon: Icon(payoutIcon(PayoutKind.bank)),
                ),
              ],
              selected: {_kind},
              onSelectionChanged: (s) => setState(() => _kind = s.first),
            ),
            const SizedBox(height: 16),
            if (_isBank) ...[
              TextField(
                key: const Key('payout-bank-name'),
                controller: _bank,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: l10n.payoutBankName,
                  errorText: _tried ? _bankError() : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              key: const Key('payout-number'),
              controller: _number,
              keyboardType: _isBank ? TextInputType.text : TextInputType.phone,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: _isBank
                    ? l10n.payoutAccountNumber
                    : l10n.payoutMomoNumber,
                errorText: _tried ? _numberError() : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('payout-name'),
              controller: _name,
              textCapitalization: TextCapitalization.words,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: l10n.payoutAccountName,
                errorText: _tried ? _nameError() : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                key: const Key('payout-error'),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('payout-save'),
              onPressed: _saving ? null : _save,
              child: Text(l10n.save),
            ),
          ],
        ),
      ),
    );
  }
}
