/// Times are stored in UTC and shown in Kigali time (UTC+2 all year:
/// Rwanda has no summer time).
library;

String _two(int n) => n.toString().padLeft(2, '0');

/// "12/12/2026 18:43" in Kigali time, whatever the phone's own time zone is.
String formatKigali(DateTime time) {
  final t = time.toUtc().add(const Duration(hours: 2));
  return '${_two(t.day)}/${_two(t.month)}/${t.year} ${_two(t.hour)}:${_two(t.minute)}';
}

const _kigaliOffset = Duration(hours: 2);

/// The current date and time in Kigali, as a plain (UTC-flagged) DateTime whose
/// fields read as Kigali wall-clock time. Use for pickers and display only.
DateTime nowInKigali() => DateTime.now().toUtc().add(_kigaliOffset);

/// A date and time picked as Kigali wall-clock time, converted to the real moment (UTC).
DateTime kigaliToUtc(DateTime date, int hour, int minute) =>
    DateTime.utc(date.year, date.month, date.day, hour, minute).subtract(_kigaliOffset);

/// "18:43" in Kigali time.
String formatKigaliTime(DateTime time) {
  final t = time.toUtc().add(_kigaliOffset);
  return '${_two(t.hour)}:${_two(t.minute)}';
}

/// "12/12/2026" in Kigali time.
String formatKigaliDate(DateTime time) {
  final t = time.toUtc().add(_kigaliOffset);
  return '${_two(t.day)}/${_two(t.month)}/${t.year}';
}

/// The day of the week in Kigali: 1 = Monday ... 7 = Sunday.
int kigaliWeekday(DateTime time) => time.toUtc().add(_kigaliOffset).weekday;

/// Month (1–12) and year of [time] in Kigali.
(int, int) kigaliMonthYear(DateTime time) {
  final k = time.toUtc().add(_kigaliOffset);
  return (k.month, k.year);
}
