import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';
import '../../theme/kab_screen.dart';

/// The two legal documents, kept as Markdown in assets/legal/ (the same files
/// are the web version on kabshare.com, see website/build.py).
enum LegalDoc {
  privacy('assets/legal/privacy-policy.md'),
  terms('assets/legal/terms-of-use.md');

  const LegalDoc(this.asset);
  final String asset;
}

final legalTextProvider = FutureProvider.family<String, LegalDoc>(
  (ref, doc) => rootBundle.loadString(doc.asset, cache: false), // small files; a cached load can outlive a test
);

/// Shows a legal document. Only the bits of Markdown these files use: "# " (skipped:
/// the screen has its own title), "## " headings, "- " bullets, **bold** and paragraphs.
class LegalScreen extends ConsumerWidget {
  const LegalScreen({super.key, required this.doc});

  final LegalDoc doc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final text = ref.watch(legalTextProvider(doc));
    return KabScreen(
      title: doc == LegalDoc.privacy ? l10n.privacyPolicy : l10n.termsOfUse,
      children: switch (text) {
        AsyncData(:final value) => [
          if (Localizations.localeOf(context).languageCode != 'en') ...[
            Text(l10n.legalEnglishOnly, style: theme.textTheme.bodySmall),
            const SizedBox(height: 16),
          ],
          for (final block in _blocks(value)) block.build(theme),
        ],
        AsyncError() => [Text(l10n.errorGeneric)],
        _ => [const Center(child: CircularProgressIndicator())],
      },
    );
  }
}

sealed class _Block {
  Widget build(ThemeData theme);
}

class _Heading extends _Block {
  _Heading(this.text);
  final String text;

  @override
  Widget build(ThemeData theme) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(text, style: theme.textTheme.titleMedium),
      );
}

class _Paragraph extends _Block {
  _Paragraph(this.text, {this.bullet = false});
  final String text;
  final bool bullet;

  @override
  Widget build(ThemeData theme) {
    final body = Text.rich(TextSpan(children: _spans(text)), style: theme.textTheme.bodyMedium);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: bullet
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [const Text('•  '), Expanded(child: body)],
            )
          : body,
    );
  }
}

/// "**bold**" parts in bold, the rest plain.
List<TextSpan> _spans(String text) {
  final parts = text.split('**');
  return [
    for (var i = 0; i < parts.length; i++)
      TextSpan(text: parts[i], style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w600) : null),
  ];
}

List<_Block> _blocks(String markdown) {
  final blocks = <_Block>[];
  for (final raw in markdown.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('# ')) continue;
    if (line.startsWith('## ')) {
      blocks.add(_Heading(line.substring(3)));
    } else if (line.startsWith('- ')) {
      blocks.add(_Paragraph(line.substring(2), bullet: true));
    } else {
      blocks.add(_Paragraph(line));
    }
  }
  return blocks;
}
