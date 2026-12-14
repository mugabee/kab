import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';
import '../rides/ride_time.dart';
import 'report_sheet.dart';
import 'safety_repository.dart';

/// Home, for admins: "Reports" with the number still open.
class ReportsCard extends ConsumerWidget {
  const ReportsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final open = ref.watch(openReportsProvider).value?.length;
    return Card(
      key: const Key('reports-card'),
      color: theme.colorScheme.secondaryContainer,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: const Icon(Icons.flag_outlined),
        title: Text(l10n.reportsTitle),
        subtitle: open == null ? null : Text(l10n.reportsWaiting(open)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          // Load the list afresh: this card keeps the last answer, which may be old.
          ref.invalidate(openReportsProvider);
          await context.push('/admin/reports');
          ref.invalidate(openReportsProvider); // refresh the count
        },
      ),
    );
  }
}

/// Admins: open reports, oldest first. Resolve them, and suspend the person if needed.
class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final reports = ref.watch(openReportsProvider);
    return KabScreen(
      title: l10n.reportsTitle,
      onRefresh: () => ref.refresh(openReportsProvider.future),
      children: switch (reports) {
        AsyncData(:final value) when value.isEmpty => [
          Text(l10n.noOpenReports, key: const Key('no-reports')),
        ],
        AsyncData(:final value) => [
          for (final r in value) ...[
            _ReportCard(report: r),
            const SizedBox(height: 12),
          ],
        ],
        AsyncError() => [Text(l10n.errorGeneric)],
        _ => [const Center(child: CircularProgressIndicator())],
      },
    );
  }
}

class _ReportCard extends ConsumerStatefulWidget {
  const _ReportCard({required this.report});

  final OpenReport report;

  @override
  ConsumerState<_ReportCard> createState() => _ReportCardState();
}

class _ReportCardState extends ConsumerState<_ReportCard> {
  bool _busy = false;

  OpenReport get _r => widget.report;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(openReportsProvider);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.errorCouldNotSave)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _suspend() async {
    final l10n = context.l10n;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.suspendQuestion(_r.reportedFirstName)),
        content: Text(l10n.suspendBody(_r.reportedFirstName)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            key: const Key('confirm-suspend'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.suspendUser(_r.reportedFirstName)),
          ),
        ],
      ),
    );
    if (sure == true) {
      await _run(
        () => ref
            .read(safetyRepositoryProvider)
            .setSuspended(_r.reportedId, true),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      key: Key('report-${_r.id}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rideWhen(context, _r.createdAt), style: muted),
            Text(
              l10n.reportLine(_r.reporterFirstName, _r.reportedFirstName),
              style: theme.textTheme.titleMedium,
            ),
            Text(
              reasonLabel(context, _r.reason),
              style: theme.textTheme.bodyLarge,
            ),
            if (_r.details != null) ...[
              const SizedBox(height: 4),
              Text(_r.details!),
            ],
            if (_r.rideLabel != null) ...[
              const SizedBox(height: 4),
              Text(
                '${_r.rideLabel} · ${rideWhen(context, _r.rideDepartureAt!)}',
                style: muted,
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              alignment: WrapAlignment.end,
              children: [
                if (_r.reportedSuspended)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      l10n.userSuspended,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  )
                else
                  TextButton(
                    key: Key('suspend-${_r.id}'),
                    onPressed: _busy ? null : _suspend,
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                    ),
                    child: Text(l10n.suspendUser(_r.reportedFirstName)),
                  ),
                OutlinedButton(
                  key: Key('resolve-${_r.id}'),
                  onPressed: _busy
                      ? null
                      : () => _run(
                          () =>
                              ref.read(safetyRepositoryProvider).resolve(_r.id),
                        ),
                  child: Text(l10n.markResolved),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
