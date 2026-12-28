import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../l10n/language.dart';
import 'auth_repository.dart';
import 'phone_number.dart';

/// "Sign-in" on the profile: the phone and email that open this account.
/// A missing one can be added (with a code), so either signs in to the same account.
/// Only the user sees these; other users never do.
class SignInMethods extends ConsumerWidget {
  const SignInMethods({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final contacts = ref.watch(contactsProvider);
    // While SMS codes can't reach real phones, only the email signs in.
    final smsOn = ref.watch(smsCodesOnProvider).value ?? false;
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    Widget row({required bool email, required String? value}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Icon(email ? Icons.mail_outline : Icons.phone_android_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value == null
                      ? (email ? l10n.noEmailYet : l10n.noPhoneYet)
                      : (email ? value : formatRwandanPhone(normalizeRwandanPhone(value) ?? value)),
                  key: Key(email ? 'account-email' : 'account-phone'),
                  style: value == null ? muted : theme.textTheme.bodyLarge,
                ),
              ),
              if (value == null)
                TextButton(
                  key: Key(email ? 'add-email' : 'add-phone'),
                  onPressed: () => addContact(context, ref, email: email),
                  child: Text(l10n.addContact),
                ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.signInMethods, style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(smsOn ? l10n.signInMethodsNote : l10n.signInEmailNote, style: muted),
        const SizedBox(height: 8),
        if (smsOn) row(email: false, value: contacts.phone),
        row(email: true, value: contacts.email),
      ],
    );
  }
}

/// Asks for a phone or email, sends a code to it and opens the code screen.
/// Returns true once it was added.
Future<bool> addContact(BuildContext context, WidgetRef ref, {required bool email}) async {
  final to = await showDialog<String>(context: context, builder: (_) => _AddContactDialog(email: email));
  if (to == null || !context.mounted) return false;
  final added = await context.push<bool>('/account/code', extra: to);
  return added ?? false;
}

class _AddContactDialog extends ConsumerStatefulWidget {
  const _AddContactDialog({required this.email});

  final bool email;

  @override
  ConsumerState<_AddContactDialog> createState() => _AddContactDialogState();
}

class _AddContactDialogState extends ConsumerState<_AddContactDialog> {
  final _controller = TextEditingController();
  bool _sending = false;
  String? _error;

  String? get _value {
    if (widget.email) {
      final e = _controller.text.trim().toLowerCase();
      return looksLikeEmail(e) ? e : null;
    }
    return normalizeRwandanPhone(_controller.text);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final to = _value;
    if (to == null || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).addContact(to);
      if (mounted) Navigator.of(context).pop(to);
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) {
        setState(() {
          _sending = false;
          _error = authErrorMessage(e, context.l10n, sendingTo: to);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(widget.email ? l10n.addEmailTitle : l10n.addPhoneTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const Key('contact-field'),
            controller: _controller,
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: widget.email ? TextInputType.emailAddress : TextInputType.phone,
            inputFormatters: widget.email ? null : [FilteringTextInputFormatter.allow(RegExp(r'[0-9 +\-]'))],
            decoration: InputDecoration(
              prefixText: widget.email ? null : '$rwandaPrefix ',
              hintText: widget.email ? 'name@example.com' : '78 123 4567',
              errorText: _error,
              errorMaxLines: 4, // the whole message, also with big text
            ),
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: (_) => _send(),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.cancel)),
        TextButton(
          key: const Key('contact-send'),
          onPressed: _value != null && !_sending ? _send : null,
          child: Text(l10n.sendCode),
        ),
      ],
    );
  }
}
