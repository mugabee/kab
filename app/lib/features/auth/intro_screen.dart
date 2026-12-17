import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';
import '../../theme/kab_theme.dart';
import 'phone_screen.dart';

/// Whether the "How KAB works" pages were seen (or skipped) since the app opened.
/// Kept in memory only: someone signed out who reopens the app sees them again,
/// which is rare and harmless.
final introSeenProvider = NotifierProvider<IntroSeen, bool>(IntroSeen.new);

class IntroSeen extends Notifier<bool> {
  IntroSeen({this.initial = false});

  final bool initial;

  @override
  bool build() => initial;

  void done() => state = true;
}

/// The start of sign-in: "How KAB works" first, then the phone (or email) screen.
class SignInStart extends ConsumerWidget {
  const SignInStart({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(introSeenProvider) ? const PhoneScreen() : const IntroScreen();
}

/// Three short pages for someone new: share the cost, the boarding PIN, pay the driver.
class IntroScreen extends ConsumerStatefulWidget {
  const IntroScreen({super.key});

  @override
  ConsumerState<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends ConsumerState<IntroScreen> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _finish() => ref.read(introSeenProvider.notifier).done();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final otherLanguage = ref.watch(appLanguageProvider) == 'rw' ? 'en' : 'rw';
    final pages = [
      (Icons.people_outline, l10n.introShareTitle, l10n.introShareText),
      (Icons.pin_outlined, l10n.introPinTitle, l10n.introPinText),
      (Icons.payments_outlined, l10n.introPayTitle, l10n.introPayText),
    ];
    final last = _page == pages.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  TextButton.icon(
                    key: const Key('intro-language'),
                    icon: const Icon(Icons.language),
                    label: Text(languageNames[otherLanguage]!),
                    onPressed: () => ref.read(signedOutLanguageProvider.notifier).choose(otherLanguage),
                  ),
                  const Spacer(),
                  if (!last)
                    TextButton(key: const Key('intro-skip'), onPressed: _finish, child: Text(l10n.introSkip)),
                ],
              ),
              const SizedBox(height: 16),
              const Align(alignment: AlignmentDirectional.centerStart, child: KabLogo(size: 44)),
              Expanded(
                child: PageView(
                  key: const Key('intro-pages'),
                  controller: _pages,
                  onPageChanged: (i) => setState(() => _page = i),
                  children: [
                    for (final (icon, title, text) in pages)
                      SingleChildScrollView(
                        padding: const EdgeInsets.only(top: 48),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(icon, size: 48, color: theme.colorScheme.secondary),
                            const SizedBox(height: 24),
                            Text(title, style: theme.textTheme.headlineMedium),
                            const SizedBox(height: 12),
                            Text(text, style: theme.textTheme.bodyLarge),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              // Which page we are on.
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < pages.length; i++)
                    Container(
                      margin: const EdgeInsets.all(4),
                      width: i == _page ? 20 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 52,
                child: FilledButton(
                  key: const Key('intro-next'),
                  onPressed: last
                      ? _finish
                      : () => _pages.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                  child: Text(last ? l10n.introStart : l10n.introNext),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
