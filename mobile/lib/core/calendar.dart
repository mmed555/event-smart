import 'package:intl/intl.dart';

/// A Google Calendar "add event" link (the website's "Add to Calendar").
/// Times are sent in UTC, as the link requires.
Uri calendarLink({required String title, required DateTime start, DateTime? end, String? location, String? details}) {
  final fmt = DateFormat("yyyyMMdd'T'HHmmss'Z'");
  final to = end != null && end.isAfter(start) ? end : start.add(const Duration(hours: 2));
  return Uri.https('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': title,
    'dates': '${fmt.format(start.toUtc())}/${fmt.format(to.toUtc())}',
    if (location != null) 'location': location,
    if (details != null) 'details': details,
  });
}
