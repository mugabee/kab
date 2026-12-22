import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';
import '../auth/auth_repository.dart';
import 'my_profile.dart';

/// Shown for a moment after sign-in while the profile loads.
/// If loading fails (for example, no connection), it says so and offers to try again.
/// The app also keeps trying by itself, and opens Home as soon as the profile arrives.
class LoadingScreen extends ConsumerStatefulWidget {
  const LoadingScreen({super.key});

  @override
  ConsumerState<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends ConsumerState<LoadingScreen> {
  /// True for a second after "Try again", so the tap is seen to do something.
  bool _trying = false;
  Timer? _tryingTimer;

  @override
  void dispose() {
    _tryingTimer?.cancel();
    super.dispose();
  }

  void _tryAgain() {
    setState(() => _trying = true);
    ref.invalidate(myProfileProvider);
    _tryingTimer = Timer(const Duration(seconds: 1), () => setState(() => _trying = false));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // While the app retries by itself, the profile is "loading" and still has the last
    // error: show the message then too, not an endless spinner.
    final error = ref.watch(myProfileProvider).error;
    return Scaffold(
      body: Center(
        child: error == null
            ? const CircularProgressIndicator()
            : SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isConnectionError(error) ? l10n.errorNoConnection : l10n.profileLoadError,
                      key: const Key('profile-load-error'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      key: const Key('profile-try-again'),
                      onPressed: _trying ? null : _tryAgain,
                      child: _trying
                          ? const SizedBox.square(
                              dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(l10n.tryAgain),
                    ),
                    TextButton(
                      onPressed: () => ref.read(authRepositoryProvider).signOut(),
                      child: Text(l10n.signOut),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
