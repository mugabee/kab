import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';

/// Adds the licences of the fonts and code KAB includes to the "Open-source licences" page
/// (Flutter adds its own packages' licences). Their licences require the notice in the app.
void registerKabLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Inter (font)'], await rootBundle.loadString('assets/fonts/Inter-OFL.txt'));
    yield LicenseEntryWithLineBreaks(
      ['Playfair Display (font)'],
      await rootBundle.loadString('assets/fonts/PlayfairDisplay-OFL.txt'),
    );
    yield LicenseEntryWithLineBreaks(
      ['MOTIS ridesharing-flutter (ideas, rewritten)'],
      await rootBundle.loadString('assets/licenses/MOTIS-MIT.txt'),
    );
  });
}

/// KAB's commission percent, from the settings (never written in the app).
final commissionPctProvider = FutureProvider.autoDispose<int?>((ref) async {
  final row = await Supabase.instance.client.from('settings').select('commission_pct').single();
  return row['commission_pct'] as int?;
});

/// "About and help": how KAB works, what to do when something goes wrong, and the licences.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final pct = ref.watch(commissionPctProvider).value;
    final faq = [
      (l10n.faqCostQ, l10n.faqCostA),
      (l10n.faqDropQ, l10n.faqDropA),
      (l10n.faqPayQ, l10n.faqPayA),
      (l10n.faqPinQ, l10n.faqPinA),
      (l10n.faqEarnQ, pct == null ? l10n.faqEarnAGeneric : l10n.faqEarnA(pct)),
      (l10n.faqPrivacyQ, l10n.faqPrivacyA),
    ];
    return KabScreen(
      title: l10n.aboutTitle,
      children: [
        Text(l10n.aboutIntro, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 24),
        Text(l10n.faqTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final (i, (q, a)) in faq.indexed) ...[
          Card(
            child: ExpansionTile(
              key: Key('faq-$i'),
              shape: const Border(),
              collapsedShape: const Border(),
              title: Text(q),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(a)],
            ),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 16),
        Text(l10n.helpTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(l10n.helpBody),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          key: const Key('privacy-button'),
          onPressed: () => context.push('/legal/privacy'),
          icon: const Icon(Icons.privacy_tip_outlined),
          label: Text(l10n.privacyPolicy),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('terms-button'),
          onPressed: () => context.push('/legal/terms'),
          icon: const Icon(Icons.gavel_outlined),
          label: Text(l10n.termsOfUse),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('licences-button'),
          onPressed: () => showLicensePage(context: context, applicationName: 'KAB'),
          icon: const Icon(Icons.description_outlined),
          label: Text(l10n.licencesButton),
        ),
      ],
    );
  }
}
