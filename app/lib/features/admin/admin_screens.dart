import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../l10n/kigali_time.dart';
import '../../l10n/language.dart';
import '../driver/my_driver.dart';
import '../driver/plate.dart';
import '../profile/avatar.dart';
import '../profile/my_profile.dart';
import '../safety/phone_actions.dart';
import '../../theme/kab_colors.dart';
import '../../theme/kab_screen.dart';
import 'admin_repository.dart';

// Temporary admin screens for approving drivers, inside the app until the
// admin web page (Phase 3). Only shown to admins; the database checks again.

/// The "Driver applications" card on Home. Shown to admins only.
class AdminCard extends ConsumerWidget {
  const AdminCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final waiting = ref.watch(pendingApplicationsProvider).value?.length;

    return Card(
      key: const Key('admin-card'),
      color: theme.colorScheme.secondaryContainer,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: const Icon(Icons.admin_panel_settings_outlined),
        title: Text(l10n.adminCardTitle),
        subtitle: waiting == null ? null : Text(l10n.adminWaiting(waiting)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          // Load the list afresh: this card keeps the last answer, which may be old.
          ref.invalidate(pendingApplicationsProvider);
          await context.push('/admin/drivers');
          ref.invalidate(pendingApplicationsProvider); // refresh the count
        },
      ),
    );
  }
}

/// The list of applications waiting for review, oldest first.
class ApplicationsScreen extends ConsumerWidget {
  const ApplicationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final applications = ref.watch(pendingApplicationsProvider);

    return applications.when(
      loading: () => KabScreen(title: l10n.adminCardTitle, children: const [Center(child: CircularProgressIndicator())]),
      error: (_, _) => KabScreen(
        title: l10n.adminCardTitle,
        children: [
          Text(l10n.errorGeneric),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              onPressed: () => ref.invalidate(pendingApplicationsProvider),
              child: Text(l10n.tryAgain),
            ),
          ),
        ],
      ),
      data: (list) => KabScreen(
        title: l10n.adminCardTitle,
        onRefresh: () => ref.refresh(pendingApplicationsProvider.future),
        children: [
          if (list.isEmpty) Text(l10n.adminNoPending, key: const Key('admin-empty')),
          for (final app in list)
            Card(
              child: ListTile(
                key: Key('application-${app.userId}'),
                leading: Avatar(photoPath: app.photoPath, name: app.firstName),
                title: Text(app.firstName),
                subtitle: Text(
                  '${app.vehicle == null ? l10n.adminNoCar : '${formatPlate(app.vehicle!.plate)} · ${app.vehicle!.makeModel}'}\n'
                  '${l10n.adminSentAt(formatKigali(app.submittedAt))}',
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/admin/drivers/${app.userId}'),
              ),
            ),
        ],
      ),
    );
  }
}

/// One application: details, the document photos, and Approve / Reject.
class ApplicationScreen extends ConsumerStatefulWidget {
  const ApplicationScreen({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<ApplicationScreen> createState() => _ApplicationScreenState();
}

class _ApplicationScreenState extends ConsumerState<ApplicationScreen> {
  bool _busy = false;

  Future<void> _decide(PendingApplication app, {required bool approve}) async {
    final l10n = context.l10n;
    String? reason;

    if (approve) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(l10n.adminApproveConfirm(app.firstName)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
            FilledButton(
              key: const Key('confirm-approve'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.adminApprove),
            ),
          ],
        ),
      );
      if (ok != true) return;
    } else {
      reason = await showDialog<String>(context: context, builder: (_) => const _RejectDialog());
      if (reason == null) return;
    }

    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(adminRepositoryProvider).decide(app.userId, approve: approve, reason: reason);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(approve ? l10n.adminApproved(app.firstName) : l10n.adminRejected)),
      );
      ref.invalidate(pendingApplicationsProvider);
      context.pop();
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _markPhoneChecked(PendingApplication app) async {
    setState(() => _busy = true);
    try {
      await ref.read(adminRepositoryProvider).markPhoneChecked(app.userId);
      ref.invalidate(pendingApplicationsProvider);
      await ref.read(pendingApplicationsProvider.future);
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.errorGeneric)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final list = ref.watch(pendingApplicationsProvider);
    final app = list.value?.where((a) => a.userId == widget.userId).firstOrNull;

    if (app == null) {
      return KabScreen(
        children: [list.isLoading ? const Center(child: CircularProgressIndicator()) : Text(l10n.adminNoPending)],
      );
    }

    final car = app.vehicle;
    // The database refuses reviewing your own application; say so instead of offering buttons.
    final isMine = app.userId == ref.watch(myProfileProvider).value?.id;
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: Text(label, style: theme.textTheme.bodySmall)),
              const SizedBox(width: 12),
              Expanded(flex: 3, child: Text(value, style: theme.textTheme.bodyLarge)),
            ],
          ),
        );

    return KabScreen(
      scrollKey: const Key('application-details'),
      header: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Avatar(photoPath: app.photoPath, name: app.firstName, radius: 32),
      ),
      label: l10n.adminSentAt(formatKigali(app.submittedAt)),
      title: app.firstName,
      // Approving is the main action; rejecting stays in the page, quieter.
      mainButton: isMine
          ? null
          : FilledButton(
              key: const Key('approve-button'),
              // The phone must be checked first (by SMS, or by calling it below).
              onPressed: _busy || !app.phoneOk ? null : () => _decide(app, approve: true),
              child: Text(l10n.adminApprove),
            ),
      children: [
        if (!isMine) ...[
          _PhoneCheck(app: app, busy: _busy, onChecked: () => _markPhoneChecked(app)),
          const SizedBox(height: 24),
        ],
        Text(l10n.adminDocuments, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        row(l10n.licenceNumber, app.licenceNumber),
        const SizedBox(height: 8),
        _DocumentPhoto(label: l10n.nationalIdPhoto, path: app.idDocumentPath),
        _DocumentPhoto(label: l10n.licencePhoto, path: app.licenceDocPath),
        const SizedBox(height: 16),
        Text(l10n.adminCar, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (car == null)
          Text(l10n.adminNoCar)
        else ...[
          row(l10n.plate, formatPlate(car.plate)),
          row(l10n.makeModel, car.makeModel),
          row(l10n.colour, car.colour),
          row(l10n.passengerSeats, '${car.passengerSeats}'),
          const SizedBox(height: 8),
          _DocumentPhoto(label: l10n.registrationPhoto, path: car.registrationDocPath),
        ],
        const SizedBox(height: 24),
        if (isMine)
          Text(l10n.adminOwnApplication, key: const Key('own-application'), textAlign: TextAlign.center)
        else
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              key: const Key('reject-button'),
              style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
              onPressed: _busy ? null : () => _decide(app, approve: false),
              child: Text(l10n.adminReject),
            ),
          ),
      ],
    );
  }
}

/// The driver's phone: confirmed by SMS, or a number to call (Call), then
/// "I called and this number is correct". Approve waits for one of the two.
class _PhoneCheck extends ConsumerWidget {
  const _PhoneCheck({required this.app, required this.busy, required this.onChecked});

  final PendingApplication app;
  final bool busy;
  final VoidCallback onChecked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final phone = app.contactPhone;
    // "+250788123456" as people read it: "0788 123 456".
    final shown = phone == null ? null : '0${phone.substring(4, 7)} ${phone.substring(7, 10)} ${phone.substring(10)}';

    if (app.phoneConfirmedBySms) {
      return Row(children: [
        const Icon(Icons.verified_outlined, size: 20),
        const SizedBox(width: 8),
        Expanded(child: Text(l10n.adminPhoneBySms, key: const Key('phone-by-sms'))),
      ]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.adminPhoneToCall, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (shown != null)
          Row(children: [
            Expanded(child: Text(shown, key: const Key('phone-to-call'), style: theme.textTheme.bodyLarge)),
            OutlinedButton.icon(
              key: const Key('call-driver'),
              icon: const Icon(Icons.call_outlined, size: 18),
              label: Text(l10n.adminCall),
              onPressed: () => ref.read(phoneActionsProvider).open(Uri(scheme: 'tel', path: phone)),
            ),
          ]),
        const SizedBox(height: 8),
        if (app.phoneCheckedAt != null)
          Row(children: [
            const Icon(Icons.check_circle_outline, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(l10n.adminPhoneChecked, key: const Key('phone-checked'))),
          ])
        else ...[
          Text(l10n.adminCallFirst, style: theme.textTheme.bodySmall),
          if (shown != null) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('mark-phone-checked'),
              onPressed: busy ? null : onChecked,
              child: Text(l10n.adminPhoneCheckButton),
            ),
          ],
        ],
      ],
    );
  }
}

/// A document photo; tap to see it full screen and zoom in.
class _DocumentPhoto extends ConsumerWidget {
  const _DocumentPhoto({required this.label, required this.path});

  final String label;
  final String? path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final url = path == null ? null : ref.watch(documentUrlProvider(path!)).value;

    Widget image(BoxFit fit) => url == null
        ? const Center(child: Icon(Icons.image_not_supported_outlined))
        : Image.network(url, fit: fit, errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined));

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          InkWell(
            onTap: url == null
                ? null
                : () => showDialog<void>(
                      context: context,
                      useSafeArea: false, // dark edge to edge, no grey bands
                      builder: (context) => Dialog.fullscreen(
                        backgroundColor: KabColors.midnight,
                        child: Stack(
                          children: [
                            InteractiveViewer(maxScale: 6, child: Center(child: image(BoxFit.contain))),
                            SafeArea(
                              child: IconButton(
                                color: KabColors.ivory,
                                icon: const Icon(Icons.close),
                                onPressed: () => Navigator.pop(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 180,
                width: double.infinity,
                color: theme.colorScheme.surfaceContainerHighest,
                child: image(BoxFit.cover),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks for the rejection reason; Reject stays off until something is written.
class _RejectDialog extends StatefulWidget {
  const _RejectDialog();

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = _reason.text.trim();
    return AlertDialog(
      title: Text(l10n.adminRejectTitle),
      content: TextField(
        key: const Key('reject-reason'),
        controller: _reason,
        autofocus: true,
        maxLines: 3,
        maxLength: 300,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(helperText: l10n.adminRejectHint, border: const OutlineInputBorder()),
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(
          key: const Key('confirm-reject'),
          onPressed: text.isEmpty ? null : () => Navigator.pop(context, text),
          child: Text(l10n.adminReject),
        ),
      ],
    );
  }
}
