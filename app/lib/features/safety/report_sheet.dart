import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../l10n/language.dart';
import 'safety_repository.dart';

String reasonLabel(BuildContext context, ReportReason r) {
  final l10n = context.l10n;
  return switch (r) {
    ReportReason.unsafeDriving => l10n.reasonUnsafeDriving,
    ReportReason.harassment => l10n.reasonHarassment,
    ReportReason.inappropriateMessages => l10n.reasonInappropriateMessages,
    ReportReason.noShow => l10n.reasonNoShow,
    ReportReason.other => l10n.reasonOther,
  };
}

/// "Report Jean": a reason and optional details. The person never sees who reported them.
Future<void> showReportSheet(
  BuildContext context, {
  required String userId,
  required String firstName,
  required String rideId,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) =>
      _ReportSheet(userId: userId, firstName: firstName, rideId: rideId),
);

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet({
    required this.userId,
    required this.firstName,
    required this.rideId,
  });

  final String userId;
  final String firstName;
  final String rideId;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  ReportReason? _reason;
  final _details = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _reason;
    if (reason == null) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref
          .read(safetyRepositoryProvider)
          .report(
            userId: widget.userId,
            rideId: widget.rideId,
            reason: reason,
            details: _details.text.trim().isEmpty ? null : _details.text.trim(),
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text(l10n.reportSent)));
    } catch (e, stack) {
      reportProblem(e, stack);
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = l10n.errorCouldNotSave;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.reportPerson(widget.firstName),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.reportIntro(widget.firstName),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            RadioGroup<ReportReason>(
              groupValue: _reason,
              onChanged: (r) => setState(() => _reason = r),
              child: Column(
                children: [
                  for (final r in ReportReason.values)
                    RadioListTile<ReportReason>(
                      key: Key('reason-${r.name}'),
                      value: r,
                      contentPadding: EdgeInsets.zero,
                      title: Text(reasonLabel(context, r)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('report-details'),
              controller: _details,
              maxLength: 1000,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.reportDetails,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('send-report'),
              onPressed: _reason == null || _sending ? null : _send,
              child: Text(l10n.sendReport),
            ),
          ],
        ),
      ),
    );
  }
}
