import 'json.dart';

enum CheckInOutcome { success, duplicate, invalid }

/// The answer of `POST /checkins/verify` (phase1.md §4.4):
///
///   200 `{ valid: true, ticket: {...}, attendeeName }`
///   400 `{ valid: false, reason: ALREADY_USED | EXPIRED | FORGED }`
///
/// The web prototype answers `{ valid, code: ADMIT | DUPLICATE | INVALID | REVOKED, message, ticket }`;
/// both are read.
class CheckInResult {
  const CheckInResult({
    required this.outcome,
    this.holderName,
    this.ticketTypeName,
    this.ticketCode,
    this.reason,
  });

  final CheckInOutcome outcome;
  final String? holderName;
  final String? ticketTypeName;
  final String? ticketCode;

  /// ALREADY_USED, EXPIRED, FORGED, ... when refused.
  final String? reason;

  static CheckInOutcome outcomeFor({required bool valid, String? reason}) {
    if (valid) return CheckInOutcome.success;
    final r = (reason ?? '').toUpperCase();
    return r.contains('ALREADY_USED') || r.contains('DUPLICATE') ? CheckInOutcome.duplicate : CheckInOutcome.invalid;
  }

  factory CheckInResult.fromJson(Map<String, dynamic> j) {
    final ticket = obj(j, ['ticket']);
    final code = optStr(j, ['code', 'result']);
    final reason = optStr(j, ['reason']) ?? (code != null && code.toUpperCase() != 'ADMIT' ? code : null);
    final valid = pick(j, ['valid']) != null
        ? flag(j, ['valid'])
        : (code ?? '').toUpperCase() == 'ADMIT' || (code ?? '').toUpperCase() == 'SUCCESS';
    return CheckInResult(
      outcome: outcomeFor(valid: valid, reason: reason),
      holderName: optStr(j, ['attendeeName']) ?? optStr(ticket, ['attendeeName', 'holderName']),
      ticketTypeName: optStr(ticket, ['tierName', 'ticketTypeName', 'ticketType']),
      ticketCode: optStr(ticket, ['ticketCode', 'code', 'id']),
      reason: reason?.toUpperCase(),
    );
  }

  /// A refused scan arrives as an error envelope (`error.code`, e.g.
  /// `TICKET_ALREADY_USED`) with `{ valid: false, reason }` as its data.
  factory CheckInResult.refused({String? code, Object? data}) {
    final body = data is Map ? Map<String, dynamic>.from(data) : const <String, dynamic>{};
    final reason = optStr(body, ['reason']) ?? code;
    final parsed = body.isEmpty ? null : CheckInResult.fromJson({...body, 'valid': false, if (reason != null) 'reason': reason});
    return CheckInResult(
      outcome: outcomeFor(valid: false, reason: reason),
      holderName: parsed?.holderName,
      ticketTypeName: parsed?.ticketTypeName,
      ticketCode: parsed?.ticketCode,
      reason: reason?.toUpperCase(),
    );
  }
}

/// Socket.IO `attendance_update` → `{ eventId, checkedInCount, totalCapacity }`.
class AttendanceSnapshot {
  const AttendanceSnapshot({required this.eventId, required this.checkedIn, required this.capacity});

  final String eventId;
  final int checkedIn;
  final int capacity;

  double get ratio => capacity == 0 ? 0 : checkedIn / capacity;

  factory AttendanceSnapshot.fromJson(Map<String, dynamic> j) => AttendanceSnapshot(
        eventId: '${j['eventId'] ?? j['id']}',
        checkedIn: integer(j, ['checkedInCount', 'admittedCount', 'checkedIn']),
        capacity: integer(j, ['totalCapacity', 'capacity']),
      );
}

/// An event as the organizer sees it on the dashboard.
class OrganizerEvent {
  const OrganizerEvent({
    required this.id,
    required this.title,
    required this.city,
    required this.startsAt,
    required this.status,
    required this.sold,
    required this.capacity,
    this.statusReason,
    this.revenue,
    this.category,
  });

  final String id;
  final String title;
  final String city;
  final DateTime startsAt;

  /// Confirmed ticket sales, EGP (schema `event_analytics.revenue`); null
  /// when the server does not send it. Always the server's figure.
  final int? revenue;

  /// The event's category name (web `cat`); null when the server does not send it.
  final String? category;

  /// Why the Super Admin rejected or cancelled it.
  final String? statusReason;

  /// DRAFT, PENDING_APPROVAL, APPROVED, REJECTED, PUBLISHED, ACTIVE, COMPLETED, CANCELLED
  final String status;
  final int sold;
  final int capacity;

  bool get canScan => status == 'PUBLISHED' || status == 'ACTIVE';

  OrganizerEvent copyWith({String? status, String? title, String? city, DateTime? startsAt, int? capacity, String? statusReason}) =>
      OrganizerEvent(
        id: id,
        title: title ?? this.title,
        city: city ?? this.city,
        startsAt: startsAt ?? this.startsAt,
        status: status ?? this.status,
        sold: sold,
        capacity: capacity ?? this.capacity,
        statusReason: statusReason ?? this.statusReason,
        revenue: revenue,
        category: category,
      );

  factory OrganizerEvent.fromJson(Map<String, dynamic> j) {
    final venue = j['venue'];
    final capacity = integer(j, ['capacity']);
    return OrganizerEvent(
      id: '${j['id']}',
      title: str(j, ['title']),
      city: venue is Map ? '${venue['city'] ?? ''}' : str(j, ['city']),
      startsAt: date(j, ['startsAt', 'startAt', 'startDate']),
      status: apiState(j['status'], 'DRAFT'),
      sold: pick(j, ['sold', 'bookingsCount', 'ticketsSold']) != null
          ? integer(j, ['sold', 'bookingsCount', 'ticketsSold'])
          : (pick(j, ['left']) != null ? capacity - integer(j, ['left']) : 0),
      capacity: capacity,
      statusReason: optStr(j, ['statusReason', 'rejectionReason', 'rejectionNotes', 'cancelReason']),
      revenue: pick(j, ['revenue', 'grossSales']) == null ? null : integer(j, ['revenue', 'grossSales']),
      category: optStr(j, ['category', 'categoryName', 'cat']),
    );
  }
}
