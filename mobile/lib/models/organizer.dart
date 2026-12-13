import 'booking.dart';
import 'json.dart';
import 'vendor.dart';

/// One row of the organizer's "Attendees & Bookings" list (web
/// `BookingsListView`: a ticket with its holder, event, tier, QR token,
/// seat and gate status). Check-in itself is decided by the server.
class AttendeeRecord {
  const AttendeeRecord({
    required this.id,
    required this.code,
    required this.holderName,
    required this.eventId,
    required this.eventTitle,
    required this.tierName,
    required this.status,
    this.seat,
  });

  final String id;

  /// TICKETS.ticket_code (QR_TICKETS.token on the website).
  final String code;
  final String holderName;
  final String eventId;
  final String eventTitle;
  final String tierName;
  final String? seat;
  final TicketStatus status;

  /// USED = admitted at the gate.
  bool get checkedIn => status == TicketStatus.used;

  factory AttendeeRecord.fromJson(Map<String, dynamic> j) {
    final event = obj(j, ['event']);
    final type = obj(j, ['ticketType']);
    return AttendeeRecord(
      id: '${j['id']}',
      code: str(j, ['ticketCode', 'code', 'qrToken', 'id']),
      holderName: str(j, ['holderName', 'attendeeName']),
      eventId: (pick(j, ['eventId']) ?? event['id'] ?? '').toString(),
      eventTitle: event.isNotEmpty ? '${event['title'] ?? ''}' : str(j, ['eventTitle']),
      tierName: type.isNotEmpty ? '${type['name'] ?? ''}' : str(j, ['ticketTypeName', 'tierName']),
      seat: optStr(j, ['seat']),
      status: switch (apiState(j['status'])) {
        'USED' => TicketStatus.used,
        'CONFIRMED' => TicketStatus.confirmed,
        'CANCELLED' => TicketStatus.cancelled,
        _ => TicketStatus.reserved,
      },
    );
  }

  /// One CSV line per attendee, for "Export CSV".
  static String toCsv(List<AttendeeRecord> rows) {
    String q(String v) => '"${v.replaceAll('"', '""')}"';
    final b = StringBuffer('Attendee,Event,Tier,Ticket code,Seat,Status\n');
    for (final r in rows) {
      b.writeln([q(r.holderName), q(r.eventTitle), q(r.tierName), q(r.code), q(r.seat ?? ''), r.checkedIn ? 'USED' : 'CONFIRMED'].join(','));
    }
    return b.toString();
  }
}

/// What the AI planner asks for (web `AiPlannerView`, FR O13).
class LogisticsRequest {
  const LogisticsRequest({required this.eventType, required this.attendees, required this.budget, required this.city, this.language = 'en'});
  final String eventType;

  /// The language the item names and specs come back in.
  final String language;
  final int attendees;
  final int budget;
  final String city;

  Map<String, dynamic> toJson() => {'eventType': eventType, 'expectedAttendees': attendees, 'budget': budget, 'city': city, 'language': language};
}

/// One suggested item of the AI logistics package (web `AILogisticsItem`;
/// `POST /logistics/suggest`, FR O14).
class LogisticsItem {
  const LogisticsItem({
    required this.id,
    required this.category,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.costMin,
    required this.costMax,
    this.specs = '',
    this.selected = true,
  });

  final String id;

  /// A service category name ([serviceCategories]).
  final String category;
  final String name;
  final int quantity;
  final String unit;
  final String specs;

  /// Estimated cost range, EGP.
  final int costMin;
  final int costMax;
  final bool selected;

  LogisticsItem copyWith({bool? selected}) => LogisticsItem(
        id: id,
        category: category,
        name: name,
        quantity: quantity,
        unit: unit,
        costMin: costMin,
        costMax: costMax,
        specs: specs,
        selected: selected ?? this.selected,
      );

  RfqItem toRfqItem() => RfqItem(name: name, quantity: quantity, unit: unit, specs: specs);

  factory LogisticsItem.fromJson(Map<String, dynamic> j) => LogisticsItem(
        id: '${j['id'] ?? j['name']}',
        category: str(j, ['category']),
        name: str(j, ['name']),
        quantity: integer(j, ['suggestedQty', 'quantity', 'qty'], 1),
        unit: str(j, ['unit']),
        specs: str(j, ['specs']),
        costMin: integer(j, ['estimatedCostMin', 'costMin']),
        costMax: integer(j, ['estimatedCostMax', 'costMax']),
        selected: flag(j, ['selected'], true),
      );
}
