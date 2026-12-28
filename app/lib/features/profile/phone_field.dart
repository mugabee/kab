import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../l10n/language.dart';
import '../auth/phone_number.dart';
import 'my_profile.dart';

/// "+250788123456" -> "0788123456", as people write it.
String localPhone(String full) => '0${full.substring(rwandaPrefix.length)}';

/// A text field for a Rwandan mobile number ("078 123 4567").
class PhoneField extends StatelessWidget {
  const PhoneField({
    super.key,
    required this.controller,
    this.errorText,
    this.enabled = true,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String? errorText;
  final bool enabled;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        enabled: enabled,
        autofocus: autofocus,
        keyboardType: TextInputType.phone,
        autocorrect: false,
        autofillHints: const [AutofillHints.telephoneNumber],
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9 +\-]')),
          LengthLimitingTextInputFormatter(16),
        ],
        decoration: InputDecoration(
          labelText: context.l10n.driverPhoneLabel,
          hintText: '078 123 4567',
          border: const OutlineInputBorder(),
          errorText: errorText,
          errorMaxLines: 3,
        ),
        onChanged: onChanged,
        onSubmitted: onSubmitted,
      );
}

/// "Your phone number" on the profile: how the KAB team reaches this person.
class ContactPhoneSection extends ConsumerWidget {
  const ContactPhoneSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final phone = ref.watch(myProfileProvider).value?.contactPhone;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.driverPhoneSection, style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(l10n.contactPhoneNote, style: theme.textTheme.bodySmall),
        Row(
          children: [
            const Icon(Icons.phone_android_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                phone == null ? l10n.noPhoneYet : formatRwandanPhone(phone),
                key: const Key('contact-phone'),
                style: theme.textTheme.bodyLarge,
              ),
            ),
            TextButton(
              key: const Key('change-contact-phone'),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => _ChangePhoneDialog(current: phone),
              ),
              child: Text(l10n.change),
            ),
          ],
        ),
      ],
    );
  }
}

class _ChangePhoneDialog extends ConsumerStatefulWidget {
  const _ChangePhoneDialog({this.current});

  final String? current;

  @override
  ConsumerState<_ChangePhoneDialog> createState() => _ChangePhoneDialogState();
}

class _ChangePhoneDialogState extends ConsumerState<_ChangePhoneDialog> {
  late final _controller = TextEditingController(
    text: widget.current == null ? null : localPhone(widget.current!),
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final l10n = context.l10n;
    final phone = normalizeRwandanPhone(_controller.text);
    if (phone == null) {
      setState(() => _error = l10n.phoneMobileInvalid);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(myProfileProvider.notifier).saveContactPhone(phone);
      if (mounted) Navigator.of(context).pop();
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) {
        setState(() {
          _saving = false;
          _error = l10n.errorCouldNotSave;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.driverPhoneSection),
      content: PhoneField(
        key: const Key('contact-phone-field'),
        controller: _controller,
        autofocus: true,
        errorText: _error,
        onChanged: (_) => setState(() => _error = null),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.cancel)),
        TextButton(
          key: const Key('save-contact-phone'),
          onPressed: _saving ? null : _save,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
