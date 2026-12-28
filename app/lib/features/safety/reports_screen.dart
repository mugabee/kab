import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../l10n/kigali_time.dart';
import '../../l10n/language.dart';
import '../../theme/kab_colors.dart';
import '../../theme/kab_screen.dart';
import '../auth/phone_number.dart';
import '../rides/ride_time.dart';
import 'report_sheet.dart';
import 'phone_actions.dart';
import 'safety_repository.dart';
import 'trip_safety_repository.dart';

/// Home, for admins: "Reports" with the number still open.
class ReportsCard extends ConsumerWidget {
  const ReportsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final open = ref.watch(openReportsProvider).value?.length;
    final sos = ref.watch(openSosAlertsProvider).value?.length ?? 0;
    return Card(
      key: const Key('reports-card'),
      color: theme.colorScheme.secondaryContainer,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: const Icon(Icons.flag_outlined),
        title: Text(l10n.reportsTitle),
        subtitle: open == null
            ? null
            : Text(
                sos > 0 ? '${l10n.sosWaiting(sos)}\n${l10n.reportsWaiting(open)}' : l10n.reportsWaiting(open),
              ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          await context.push('/admin/reports'); // the screen loads its lists afresh
          ref.invalidate(openReportsProvider); // refresh the counts
          ref.invalidate(openSosAlertsProvider);
        },
      ),
    );
  }
}

/// Admins: open reports, oldest first. Resolve them, and suspend the person if needed.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  @override
  void initState() {
    super.initState();
    // Always load afresh: the screen can be opened from the Home card or straight from
    // an SOS notification, and Home may still hold lists loaded before the alert.
    // (Right after the first frame: lists can't be reloaded while the screen is building.)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.invalidate(openReportsProvider);
      ref.invalidate(openSosAlertsProvider);
      ref.invalidate(suspendedPeopleProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final reports = ref.watch(openReportsProvider);
    final sos = ref.watch(openSosAlertsProvider).value ?? const <SosAlert>[];
    final suspended = ref.watch(suspendedPeopleProvider).value ?? const <SuspendedPerson>[];
    return KabScreen(
      title: l10n.reportsTitle,
      onRefresh: () async {
        ref.invalidate(openSosAlertsProvider);
        ref.invalidate(openReportsProvider);
        ref.invalidate(suspendedPeopleProvider);
        await ref.read(openReportsProvider.future);
      },
      children: [
        // SOS alerts first: someone may be in danger now.
        if (sos.isNotEmpty) ...[
          Text(l10n.sosAlertsTitle, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final a in sos) ...[
            _SosCard(alert: a),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 12),
        ],
        ...switch (reports) {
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
        if (suspended.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(l10n.suspendedPeople, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final p in suspended) ...[
            _SuspendedCard(person: p),
            const SizedBox(height: 12),
          ],
        ],
      ],
    );
  }
}

/// Someone suspended, with the button to let them use KAB again.
class _SuspendedCard extends ConsumerStatefulWidget {
  const _SuspendedCard({required this.person});

  final SuspendedPerson person;

  @override
  ConsumerState<_SuspendedCard> createState() => _SuspendedCardState();
}

class _SuspendedCardState extends ConsumerState<_SuspendedCard> {
  bool _busy = false;

  Future<void> _lift() async {
    final l10n = context.l10n;
    final p = widget.person;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.liftSuspensionQuestion(p.firstName)),
        content: Text(l10n.liftSuspensionBody(p.firstName)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          TextButton(
            key: const Key('confirm-lift'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.liftSuspension),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(safetyRepositoryProvider).setSuspended(p.id, false);
      ref.invalidate(suspendedPeopleProvider);
      ref.invalidate(openReportsProvider); // its card can offer "Suspend" again
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.errorCouldNotSave)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      key: Key('suspended-${widget.person.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Expanded(child: Text(widget.person.firstName, style: Theme.of(context).textTheme.bodyLarge)),
            TextButton(
              key: Key('lift-${widget.person.id}'),
              onPressed: _busy ? null : _lift,
              child: Text(context.l10n.liftSuspension),
            ),
          ],
        ),
      ),
    );
  }
}

/// One SOS alert: who, when, which ride, where. The admin calls back, then marks it resolved.
class _SosCard extends ConsumerStatefulWidget {
  const _SosCard({required this.alert});

  final SosAlert alert;

  @override
  ConsumerState<_SosCard> createState() => _SosCardState();
}

class _SosCardState extends ConsumerState<_SosCard> {
  bool _busy = false;

  Future<void> _resolve() async {
    setState(() => _busy = true);
    try {
      await ref.read(tripSafetyRepositoryProvider).resolveSos(widget.alert.id);
      ref.invalidate(openSosAlertsProvider);
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.errorCouldNotSave)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final a = widget.alert;
    final phone = ref.read(phoneActionsProvider);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Card(
      key: Key('sos-${a.id}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.sosFrom(a.firstName, formatKigali(a.createdAt)),
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.brightness == Brightness.dark ? KabColors.redOnDark : KabColors.red,
              ),
            ),
            if (a.rideLabel != null) Text(a.rideLabel!, style: muted),
            if (a.phone != null) Text(a.phone!, style: muted),
            if (a.point == null) Text(l10n.sosNoPosition, style: muted),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (a.point != null)
                  OutlinedButton.icon(
                    key: Key('sos-map-${a.id}'),
                    onPressed: () => phone.open(mapsLink(a.point!.lat, a.point!.lng)),
                    icon: const Icon(Icons.map_outlined),
                    label: Text(l10n.openMap),
                  ),
                if (a.phone != null)
                  OutlinedButton.icon(
                    onPressed: () => phone.open(Uri(scheme: 'tel', path: a.phone)),
                    icon: const Icon(Icons.call_outlined),
                    label: Text(l10n.callBack),
                  ),
                TextButton(
                  key: Key('sos-resolve-${a.id}'),
                  onPressed: _busy ? null : _resolve,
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
      ref.invalidate(suspendedPeopleProvider);
    } catch (e, stack) {
      reportProblem(e, stack);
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
            // Both people's numbers, so the admin can hear each side.
            for (final (who, name, phone) in [
              ('reporter', _r.reporterFirstName, _r.reporterPhone),
              ('reported', _r.reportedFirstName, _r.reportedPhone),
            ])
              if (phone != null)
                TextButton.icon(
                  key: Key('call-$who-${_r.id}'),
                  icon: const Icon(Icons.call_outlined, size: 18),
                  label: Text(l10n.callPerson(name, formatRwandanPhone(phone))),
                  onPressed: () => ref
                      .read(phoneActionsProvider)
                      .open(Uri(scheme: 'tel', path: phone)),
                ),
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
