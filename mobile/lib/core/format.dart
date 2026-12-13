import 'package:intl/intl.dart';

String money(int egp, {String freeLabel = 'Free'}) =>
    egp == 0 ? freeLabel : '${NumberFormat.decimalPattern('en').format(egp)} EGP';

String eventDate(DateTime start, DateTime end, String locale) {
  final day = DateFormat('MMM d', locale);
  final sameDay = start.year == end.year && start.month == end.month && start.day == end.day;
  if (sameDay) return '${day.format(start)}, ${start.year}';
  final endFormat = start.month == end.month ? DateFormat('d', locale) : day;
  return '${day.format(start)}–${endFormat.format(end)}, ${start.year}';
}

String clock(Duration d) {
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// "Nov 20, 14:05" — for timelines.
String stamp(DateTime t, String locale) => DateFormat('MMM d, HH:mm', locale).format(t);
