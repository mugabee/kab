import 'package:material_ui/material_ui.dart';

import '../../l10n/kigali_time.dart';
import '../../l10n/language.dart';

List<String> _dayNames(BuildContext context) => [for (final n in context.l10n.weekdaysShort.split(',')) n.trim()];

/// "Tue 15/12/2026 · 07:00" in Kigali time.
String rideWhen(BuildContext context, DateTime at) =>
    '${_dayNames(context)[kigaliWeekday(at) - 1]} ${formatKigaliDate(at)} · ${formatKigaliTime(at)}';
