import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';
import '../driver/commission_repository.dart';
import '../rides/money.dart';

/// Home, for admins: "What drivers owe", with how many owe something.
class CommissionCard extends ConsumerWidget {
  const CommissionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final count = ref.watch(commissionBalancesProvider).value?.length;
    return Card(
      key: const Key('commission-card'),
      color: theme.colorScheme.secondaryContainer,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: const Icon(Icons.account_balance_wallet_outlined),
        title: Text(l10n.adminCommissionTitle),
        subtitle: count == null
            ? null
            : Text(count == 0 ? l10n.adminCommissionNone : l10n.adminCommissionCount(count)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          ref.invalidate(commissionBalancesProvider);
          await context.push('/admin/commission');
          ref.invalidate(commissionBalancesProvider);
        },
      ),
    );
  }
}

/// Admins: drivers who owe KAB, most first. Record a payment received by hand
/// (until MoMo "request to pay" is built).
class CommissionScreen extends ConsumerWidget {
  const CommissionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final balances = ref.watch(commissionBalancesProvider);
    return KabScreen(
      title: l10n.adminCommissionTitle,
      onRefresh: () => ref.refresh(commissionBalancesProvider.future),
      children: switch (balances) {
        AsyncData(:final value) when value.isEmpty => [
          Text(l10n.adminCommissionNone, key: const Key('commission-none')),
        ],
        AsyncData(:final value) => [
          for (final b in value) ...[
            Card(
              key: Key('commission-${b.driverId}'),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.firstName, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      formatRwf(b.owed),
                      style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.secondary),
                    ),
                    if (b.blocked) ...[
                      const SizedBox(height: 4),
                      Text(l10n.adminBlocked, style: theme.textTheme.bodySmall),
                    ],
                    const SizedBox(height: 8),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: OutlinedButton(
                        key: Key('record-${b.driverId}'),
                        onPressed: () => _record(context, ref, b),
                        child: Text(l10n.adminRecordPayment),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
        AsyncError() => [Text(l10n.errorGeneric)],
        _ => [const Center(child: CircularProgressIndicator())],
      },
    );
  }

  Future<void> _record(BuildContext context, WidgetRef ref, CommissionBalance b) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _RecordPaymentSheet(balance: b),
    );
    if (done == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.adminPaymentRecorded)));
      ref.invalidate(commissionBalancesProvider);
    }
  }
}

class _RecordPaymentSheet extends ConsumerStatefulWidget {
  const _RecordPaymentSheet({required this.balance});

  final CommissionBalance balance;

  @override
  ConsumerState<_RecordPaymentSheet> createState() => _RecordPaymentSheetState();
}

class _RecordPaymentSheetState extends ConsumerState<_RecordPaymentSheet> {
  late final _amount = TextEditingController(text: '${widget.balance.owed}');
  String _method = 'momo';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final amount = int.tryParse(_amount.text);
    if (amount == null || amount < 1 || amount > widget.balance.owed) {
      setState(() => _error = l10n.adminAmountInvalid(formatRwf(widget.balance.owed)));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(commissionRepositoryProvider).recordPayment(widget.balance.driverId, amount, _method);
      if (mounted) Navigator.pop(context, true);
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) setState(() => _error = l10n.errorGeneric);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.adminRecordPaymentFor(widget.balance.firstName), style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(
              key: const Key('record-amount'),
              controller: _amount,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: l10n.adminAmount, errorText: _error),
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              key: const Key('record-method'),
              segments: [
                ButtonSegment(value: 'momo', label: Text(l10n.payMomo)),
                ButtonSegment(value: 'bank', label: Text(l10n.payBank)),
                ButtonSegment(value: 'cash', label: Text(l10n.payCash)),
              ],
              selected: {_method},
              onSelectionChanged: (s) => setState(() => _method = s.first),
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('record-save'),
              onPressed: _saving ? null : _save,
              child: Text(l10n.adminRecordPayment),
            ),
          ],
        ),
      ),
    );
  }
}
