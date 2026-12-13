import 'json.dart';

/// Ticket lifecycle — schema TICKETS.status (RESERVED, CONFIRMED, USED, CANCELLED).
enum TicketStatus { reserved, confirmed, used, cancelled }

/// Booking lifecycle — schema BOOKINGS.status (PENDING, CONFIRMED, CANCELLED, COMPLETED).
enum BookingStatus { pending, confirmed, cancelled, completed }

T _enumByName<T extends Enum>(List<T> values, Object? raw, T fallback) {
  final name = '${raw ?? ''}'.toLowerCase();
  return values.firstWhere((v) => v.name == name, orElse: () => fallback);
}

/// One ticket (schema TICKETS + QR_TICKETS; web `DigitalTicket`).
class Ticket {
  const Ticket({
    required this.id,
    required this.code,
    required this.holderName,
    required this.ticketTypeName,
    required this.price,
    required this.cancellable,
    required this.status,
    required this.qrToken,
    this.seat,
    this.gate,
  });

  final String id;

  /// TICKETS.ticket_code, e.g. EVQ-2026-TCS-00742 (used for manual entry).
  final String code;
  final String holderName;
  final String ticketTypeName;
  final int price;

  /// TICKET_TYPES.cancellable of this ticket's type.
  final bool cancellable;
  final TicketStatus status;

  /// QR_TICKETS.token, signed by the server. This — not the code — goes in
  /// the QR, so a pass can be shown offline but cannot be forged.
  final String qrToken;
  final String? seat;
  final String? gate;

  Ticket copyWith({TicketStatus? status, String? holderName, String? qrToken}) => Ticket(
        id: id,
        code: code,
        holderName: holderName ?? this.holderName,
        ticketTypeName: ticketTypeName,
        price: price,
        cancellable: cancellable,
        status: status ?? this.status,
        qrToken: qrToken ?? this.qrToken,
        seat: seat,
        gate: gate,
      );

  factory Ticket.fromJson(Map<String, dynamic> j) {
    final type = obj(j, ['ticketType']);
    return Ticket(
      id: '${j['id']}',
      code: str(j, ['ticketCode', 'code', 'id']),
      holderName: str(j, ['holderName', 'attendeeName']),
      ticketTypeName: type.isNotEmpty ? '${type['name'] ?? ''}' : str(j, ['ticketTypeName', 'tierName']),
      price: type.isNotEmpty ? integer(type, ['price']) : integer(j, ['price', 'unitPrice']),
      cancellable: type.isNotEmpty ? flag(type, ['cancellable']) : flag(j, ['cancellable']),
      status: _enumByName(TicketStatus.values, j['status'], TicketStatus.reserved),
      qrToken: obj(j, ['qrTicket']).isNotEmpty ? '${obj(j, ['qrTicket'])['token'] ?? ''}' : str(j, ['qrToken', 'token']),
      seat: optStr(j, ['seat']),
      gate: optStr(j, ['gate']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'ticketCode': code,
        'holderName': holderName,
        'ticketTypeName': ticketTypeName,
        'price': price,
        'cancellable': cancellable,
        'status': status.name.toUpperCase(),
        'qrToken': qrToken,
        if (seat != null) 'seat': seat,
        if (gate != null) 'gate': gate,
      };
}

/// A booking with its tickets (schema BOOKINGS + BOOKING_ITEMS + TICKETS;
/// web `Booking`).
class Booking {
  const Booking({
    required this.id,
    required this.code,
    required this.eventId,
    required this.eventTitle,
    required this.eventStartsAt,
    required this.venue,
    required this.city,
    required this.status,
    required this.total,
    required this.tickets,
    this.expiresAt,
    this.createdAt,
  });

  final String id;
  final String code;
  final String eventId;
  final String eventTitle;
  final DateTime eventStartsAt;
  final String venue;
  final String city;
  final BookingStatus status;

  /// BOOKINGS.total_amount, computed by the server.
  final int total;
  final List<Ticket> tickets;

  /// When a pending booking's seat hold ends.
  final DateTime? expiresAt;
  final DateTime? createdAt;

  bool get isUpcoming => eventStartsAt.isAfter(DateTime.now().subtract(const Duration(days: 1)));

  int get activeTickets => tickets.where((t) => t.status == TicketStatus.confirmed).length;

  /// `POST /bookings/:id/cancel`: a confirmed booking whose remaining tickets
  /// are all of a cancellable type (the server decides; this hides the button).
  bool get canCancel {
    final open = tickets.where((t) => t.status == TicketStatus.confirmed).toList();
    return status == BookingStatus.confirmed && open.isNotEmpty && open.every((t) => t.cancellable);
  }

  Booking copyWith({BookingStatus? status, List<Ticket>? tickets}) => Booking(
        id: id,
        code: code,
        eventId: eventId,
        eventTitle: eventTitle,
        eventStartsAt: eventStartsAt,
        venue: venue,
        city: city,
        status: status ?? this.status,
        total: total,
        tickets: tickets ?? this.tickets,
        expiresAt: expiresAt,
        createdAt: createdAt,
      );

  factory Booking.fromJson(Map<String, dynamic> j) {
    final event = obj(j, ['event']);
    final venue = event['venue'];
    return Booking(
      id: '${j['id']}',
      code: str(j, ['code', 'bookingCode', 'id']),
      eventId: '${pick(j, ['eventId']) ?? event['id']}',
      eventTitle: event.isNotEmpty ? '${event['title'] ?? ''}' : str(j, ['eventTitle']),
      eventStartsAt: optDate(j, ['eventStartsAt', 'eventDate']) ?? optDate(event, ['startsAt', 'startAt']) ?? DateTime.now(),
      venue: venue is Map ? '${venue['name'] ?? ''}' : str(j, ['venue'], '${venue ?? ''}'),
      city: venue is Map ? '${venue['city'] ?? ''}' : str(j, ['city'], '${event['city'] ?? ''}'),
      status: _enumByName(BookingStatus.values, j['status'], BookingStatus.pending),
      total: integer(j, ['totalAmount', 'total']),
      tickets: objList(j, ['tickets']).map(Ticket.fromJson).toList(),
      expiresAt: optDate(j, ['expiresAt']),
      createdAt: optDate(j, ['createdAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'eventId': eventId,
        'eventTitle': eventTitle,
        'eventStartsAt': eventStartsAt.toIso8601String(),
        'venue': venue,
        'city': city,
        'status': status.name.toUpperCase(),
        'totalAmount': total,
        'tickets': tickets.map((t) => t.toJson()).toList(),
        'expiresAt': expiresAt?.toIso8601String(),
        'createdAt': createdAt?.toIso8601String(),
      };

  /// `GET /tickets/me` returns tickets (web `DigitalTicket`), each naming
  /// its booking; the wallet groups them back into bookings. A ticket may
  /// carry `bookingStatus` / `bookingTotal`; otherwise both are derived.
  static List<Booking> fromWallet(List<Map<String, dynamic>> items) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final t in items) {
      // A server that already sends bookings with their tickets.
      if (t['tickets'] is List) {
        groups['${t['id']}'] = [t];
        continue;
      }
      groups.putIfAbsent('${t['bookingId'] ?? t['id']}', () => []).add(t);
    }
    return [
      for (final entry in groups.entries)
        if (entry.value.length == 1 && entry.value.first['tickets'] is List)
          Booking.fromJson(entry.value.first)
        else
          _fromTickets(entry.key, entry.value),
    ];
  }

  static Booking _fromTickets(String bookingId, List<Map<String, dynamic>> raw) {
    final first = raw.first;
    final event = obj(first, ['event']);
    final tickets = raw.map(Ticket.fromJson).toList();
    final derived = tickets.any((t) => t.status == TicketStatus.reserved)
        ? BookingStatus.pending
        : tickets.every((t) => t.status == TicketStatus.cancelled)
            ? BookingStatus.cancelled
            : tickets.every((t) => t.status == TicketStatus.used || t.status == TicketStatus.cancelled)
                ? BookingStatus.completed
                : BookingStatus.confirmed;
    return Booking(
      id: bookingId,
      code: str(first, ['bookingCode'], bookingId),
      eventId: '${pick(first, ['eventId']) ?? event['id']}',
      eventTitle: event.isNotEmpty ? '${event['title'] ?? ''}' : str(first, ['eventTitle']),
      eventStartsAt: optDate(first, ['eventStartsAt', 'eventDate']) ?? optDate(event, ['startsAt', 'startAt']) ?? DateTime.now(),
      venue: str(first, ['venue']),
      city: str(first, ['city']),
      status: pick(first, ['bookingStatus']) == null
          ? derived
          : _enumByName(BookingStatus.values, first['bookingStatus'], derived),
      total: pick(first, ['bookingTotal']) == null ? tickets.fold(0, (s, t) => s + t.price) : integer(first, ['bookingTotal']),
      tickets: tickets,
    );
  }
}
