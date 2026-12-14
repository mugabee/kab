import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/kab_screen.dart';
import '../../l10n/language.dart';
import 'auth_repository.dart';
import 'phone_number.dart';

/// How long the user waits before they can ask for a new code.
const resendWait = Duration(seconds: 60);

/// Step 2 of sign-in: the user types the 6-digit code from the SMS.
/// When the code is right, the router notices the sign-in and opens Home.
class CodeScreen extends ConsumerStatefulWidget {
  const CodeScreen({super.key, required this.phone});

  /// Full number, like "+250780000001".
  final String phone;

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
      await ref.read(authRepositoryProvider).verifyCode(widget.phone, _controller.text);
      // Success: the router redirects to Home by itself.
    } catch (e) {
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
      await ref.read(authRepositoryProvider).sendCode(widget.phone);
      if (mounted) {
        setState(() => _info = context.l10n.newCodeSent);
        _startCountdown();
      }
    } catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(e, context.l10n));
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
        Text(l10n.codeSentTo(formatRwandanPhone(widget.phone)), style: theme.textTheme.bodyMedium),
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
            child: Text(l10n.changePhone),
          ),
        ),
      ],
    );
  }
}
