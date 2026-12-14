import 'package:material_ui/material_ui.dart';

/// The layout every KAB screen shares (see "Layout and behaviour" in the
/// project guide):
///
///   [back arrow]                      [actions]
///   small grey label (optional)
///   Large title
///   ... content, scrolls ...
///   [ ====== one main button ====== ]   <- always visible, within thumb reach
///
/// The main button stays at the bottom while the content scrolls, and sits just
/// above the keyboard when one is open. With big text the content scrolls and the
/// button's words wrap, so nothing is cut off.
class KabScreen extends StatelessWidget {
  const KabScreen({
    super.key,
    this.label,
    this.title,
    this.header,
    required this.children,
    this.mainButton,
    this.actions,
    this.onRefresh,
    this.scrollKey,
  });

  /// Small grey text above the title, e.g. "Step 2 of 3". Optional.
  final String? label;

  /// The screen's one large title, e.g. "Post a ride".
  final String? title;

  /// Shown above the label and title, e.g. the KAB logo on the sign-in screen.
  final Widget? header;

  /// The screen's content, below the title.
  final List<Widget> children;

  /// The one full-width main action, kept at the bottom. Usually a FilledButton.
  final Widget? mainButton;

  /// Small actions at the top right (e.g. the language button).
  final List<Widget>? actions;

  /// Pull down to refresh, for screens that show server data.
  final Future<void> Function()? onRefresh;

  /// Key for the scrolling list, for tests.
  final Key? scrollKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget list = ListView(
      key: scrollKey,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        if (header != null) ...[header!, const SizedBox(height: 24)],
        if (label != null) ...[
          Text(label!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 4),
        ],
        if (title != null) ...[
          Text(title!, style: theme.textTheme.headlineLarge),
          const SizedBox(height: 24),
        ],
        ...children,
      ],
    );
    if (onRefresh != null) list = RefreshIndicator(onRefresh: onRefresh!, child: list);

    return Scaffold(
      appBar: AppBar(actions: actions),
      body: SafeArea(
        top: false, // the app bar already keeps clear of the status bar
        child: Column(
          children: [
            Expanded(child: list),
            if (mainButton != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(width: double.infinity, child: mainButton),
              ),
          ],
        ),
      ),
    );
  }
}
