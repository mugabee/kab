import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../theme/kab_screen.dart';
import '../../l10n/language.dart';
import 'auth_repository.dart';
import '../../theme/kab_theme.dart';
import 'phone_number.dart';

/// Step 1 of sign-in: the user types their phone number or email and we send a code.
/// While SMS codes can't reach real phones, only email is offered.
class PhoneScreen extends ConsumerStatefulWidget {
  const PhoneScreen({super.key});

  @override
  ConsumerState<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends ConsumerState<PhoneScreen> {
  final _controller = TextEditingController();
  final _emailController = TextEditingController();

  /// What the user picked with "Use email/phone instead", or null.
  bool? _picked;

  /// null while we don't know (still asking the server, or offline).
  bool? get _smsOn => ref.read(smsCodesOnProvider).value;

  /// Phone first when SMS codes work; otherwise email, which always does.
  bool get _useEmail => _smsOn == false || (_picked ?? _smsOn != true);

  bool _sending = false;
  String? _error;

  /// The full number (+250...) or the email, if what was typed is valid, otherwise null.
  String? get _phone {
    if (_useEmail) {
      final email = _emailController.text.trim().toLowerCase();
      return looksLikeEmail(email) ? email : null;
    }
    return normalizeRwandanPhone(_controller.text);
  }

  @override
  void dispose() {
    _controller.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final phone = _phone;
    if (phone == null || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).sendCode(phone);
      if (mounted) context.push('/sign-in/code', extra: phone);
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) setState(() => _error = authErrorMessage(e, context.l10n, sendingTo: phone));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(smsCodesOnProvider); // redraw once the answer arrives
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final otherLanguage = ref.watch(appLanguageProvider) == 'rw' ? 'en' : 'rw';
    final typed = _controller.text.trim();
    // Only complain about the format once something has been typed.
    final formatError = !_useEmail && typed.isNotEmpty && _phone == null && typed.length >= 9
        ? l10n.phoneFormatError
        : null;

    return KabScreen(
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Switch language before signing in, e.g. for people who don't read Kinyarwanda.
          // In the content (not the top bar) so that with big text its name can wrap.
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              key: const Key('language-button'),
              icon: const Icon(Icons.language),
              label: Text(languageNames[otherLanguage]!),
              onPressed: () => ref.read(signedOutLanguageProvider.notifier).choose(otherLanguage),
            ),
          ),
          const SizedBox(height: 8),
          const Align(alignment: AlignmentDirectional.centerStart, child: KabLogo(size: 44)),
        ],
      ),
      title: _useEmail ? l10n.emailTitle : l10n.phoneTitle,
      mainButton: FilledButton(
        key: const Key('send-code-button'),
        onPressed: _phone != null && !_sending ? _sendCode : null,
        child: _sending
            ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(l10n.sendCode),
      ),
      children: [
        Text(_useEmail ? l10n.emailSubtitle : l10n.phoneSubtitle, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 24),
        if (_useEmail)
          TextField(
            key: const Key('email-field'),
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            autofillHints: const [AutofillHints.email],
            textCapitalization: TextCapitalization.none,
            decoration: const InputDecoration(hintText: 'name@example.com', border: OutlineInputBorder()),
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: (_) => _sendCode(),
          )
        else
        TextField(
          key: const Key('phone-field'),
          controller: _controller,
          keyboardType: TextInputType.phone,
          autofocus: true,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9 +\-]')),
            LengthLimitingTextInputFormatter(16),
          ],
          decoration: InputDecoration(
            prefixText: '$rwandaPrefix ',
            hintText: '78 123 4567',
            border: const OutlineInputBorder(),
            errorText: formatError,
          ),
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: (_) => _sendCode(),
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
        if (_smsOn != false) ...[
        const SizedBox(height: 16),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: Key(_useEmail ? 'use-phone-button' : 'use-email-button'),
            icon: Icon(_useEmail ? Icons.phone_android_outlined : Icons.mail_outline),
            label: Text(_useEmail ? l10n.usePhoneInstead : l10n.useEmailInstead),
            onPressed: _sending ? null : () => setState(() {
              _picked = !_useEmail;
              _error = null;
            }),
          ),
        ),
        ],
        const SizedBox(height: 16),
        // Signing up means agreeing to the terms; both documents open without an account.
        Text(l10n.agreeToTerms, style: theme.textTheme.bodySmall),
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              key: const Key('sign-in-terms'),
              onPressed: () => context.push('/legal/terms'),
              child: Text(l10n.termsOfUse),
            ),
            TextButton(
              key: const Key('sign-in-privacy'),
              onPressed: () => context.push('/legal/privacy'),
              child: Text(l10n.privacyPolicy),
            ),
          ],
        ),
      ],
    );
  }
}
