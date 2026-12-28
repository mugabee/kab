import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reports.dart';
import '../../l10n/language.dart';
import 'rating_repository.dart';

/// "★ 4.8 · 12": a person's average rating, or "New" before their first rating.
class RatingLabel extends StatelessWidget {
  const RatingLabel({super.key, required this.average, required this.count});

  final double? average;
  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final avg = average;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.star_outline_rounded,
          size: 16,
          color: theme.colorScheme.secondary,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            avg == null || count == 0
                ? l10n.ratingNew
                : l10n.ratingAverage(avg.toStringAsFixed(1), count),
            style: style,
          ),
        ),
      ],
    );
  }
}

/// Five outline stars; the chosen ones are gold. Tapping a star picks that many.
class StarPicker extends StatelessWidget {
  const StarPicker({super.key, required this.stars, required this.onChanged});

  final int stars;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 1; i <= 5; i++)
          IconButton(
            key: Key('star-$i'),
            tooltip: l10n.starsLabel(i),
            iconSize: 40,
            onPressed: () => onChanged(i),
            // Outline stars only (the guide never mixes filled icons); the chosen
            // ones are gold, and the count is written underneath.
            icon: Icon(
              Icons.star_outline_rounded,
              color: i <= stars
                  ? theme.colorScheme.secondary
                  : theme.colorScheme.outline,
            ),
          ),
      ],
    );
  }
}

/// "Rate Jean": stars and an optional comment. Returns the stars given, or null if
/// the sheet was closed.
Future<int?> showRateSheet(
  BuildContext context, {
  required String rideId,
  required String personId,
  required String firstName,
}) => showModalBottomSheet<int>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) =>
      _RateSheet(rideId: rideId, personId: personId, firstName: firstName),
);

class _RateSheet extends ConsumerStatefulWidget {
  const _RateSheet({
    required this.rideId,
    required this.personId,
    required this.firstName,
  });

  final String rideId;
  final String personId;
  final String firstName;

  @override
  ConsumerState<_RateSheet> createState() => _RateSheetState();
}

class _RateSheetState extends ConsumerState<_RateSheet> {
  int _stars = 0;
  final _comment = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final comment = _comment.text.trim();
      await ref
          .read(ratingRepositoryProvider)
          .rate(
            rideId: widget.rideId,
            personId: widget.personId,
            stars: _stars,
            comment: comment.isEmpty ? null : comment,
          );
      if (!mounted) return;
      Navigator.of(context).pop(_stars);
      messenger.showSnackBar(SnackBar(content: Text(l10n.ratingSent)));
    } catch (e, stack) {
      reportProblem(e, stack);
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = l10n.errorCouldNotSave;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.ratePerson(widget.firstName),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(l10n.rateIntro, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 16),
            StarPicker(
              stars: _stars,
              onChanged: (s) => setState(() => _stars = s),
            ),
            Text(
              _stars == 0 ? ' ' : l10n.starsLabel(_stars),
              key: const Key('stars-chosen'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.secondary,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('rate-comment'),
              controller: _comment,
              maxLength: 300,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.rateComment,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('send-rating'),
              onPressed: _stars == 0 || _sending ? null : _send,
              child: Text(l10n.sendRating),
            ),
          ],
        ),
      ),
    );
  }
}
