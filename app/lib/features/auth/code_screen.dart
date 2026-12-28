import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../theme/kab_screen.dart';
import '../../l10n/language.dart';
import 'auth_repository.dart';
import 'phone_number.dart';

/// How long the user waits before they can ask for a new code.
const resendWait = Duration(seconds: 60);

/// Step 2 of sign-in: the user types the 6-digit code from the SMS or email.
/// When the code is right, the router notices the sign-in and opens Home.
///
/// Also used by a signed-in user adding a phone or email to their account
/// ([addToAccount]): then a right code adds it and goes back to the profile.
class CodeScreen extends ConsumerStatefulWidget {
  const CodeScreen({super.key, required this.to, this.addToAccount = false});

  /// Full number, like "+250780000001", or an email address.
  final String to;
  final bool addToAccount;

  @override
  ConsumerState<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends ConsumerState<CodeScreen> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _info;
  Timer? _timer;
  int _secondsLeft = resendWait.inSeconds;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _secondsLeft = resendWait.inSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft <= 1) timer.cancel();
      setState(() => _secondsLeft--);
    });
  }

  Future<void> _verify() async {
    if (_controller.text.length != 6 || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final auth = ref.read(authRepositoryProvider);
      if (widget.addToAccount) {
        await auth.confirmContact(widget.to, _controller.text);
        ref.invalidate(contactsProvider);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.contactAdded)));
        context.pop(true);
        return;
      }
      await auth.verifyCode(widget.to, _controller.text);
      // Success: the router redirects to Home by itself.
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) setState(() => _error = authErrorMessage(e, context.l10n));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final auth = ref.read(authRepositoryProvider);
      await (widget.addToAccount ? auth.addContact(widget.to) : auth.sendCode(widget.to));
      if (mounted) {
        setState(() => _info = context.l10n.newCodeSent);
        _startCountdown();
      }
    } catch (e, stack) {
      reportProblem(e, stack);
      if (mounted) setState(() => _error = authErrorMessage(e, context.l10n, sendingTo: widget.to));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return KabScreen(
      title: l10n.codeTitle,
      mainButton: FilledButton(
        key: const Key('verify-button'),
        onPressed: _controller.text.length == 6 && !_busy ? _verify : null,
        child: _busy
            ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(l10n.continueButton),
      ),
      children: [
        Text(
          l10n.codeSentTo(isEmail(widget.to) ? widget.to : formatRwandanPhone(widget.to)),
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        TextField(
          key: const Key('code-field'),
          controller: _controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium?.copyWith(letterSpacing: 12),
          decoration: const InputDecoration(hintText: '------', border: OutlineInputBorder()),
          onChanged: (value) {
            setState(() => _error = null);
            if (value.length == 6) _verify(); // check as soon as 6 digits are in
          },
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
        if (_info != null) ...[
          const SizedBox(height: 16),
          Text(_info!),
        ],
        const SizedBox(height: 16),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: _secondsLeft <= 0 && !_busy ? _resend : null,
            child: Text(_secondsLeft > 0 ? l10n.resendIn(_secondsLeft) : l10n.resendCode),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: _busy ? null : () => context.pop(),
            child: Text(isEmail(widget.to) ? l10n.changeEmail : l10n.changePhone),
          ),
        ),
      ],
    );
  }
}
