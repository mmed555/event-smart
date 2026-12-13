import 'json.dart';

/// Everything the organizer fills in the 4-step "Create event" wizard.
/// `POST /events` creates it as DRAFT; `POST /events/:id/submit` sends it
/// for approval (PENDING_APPROVAL). Edits go to `PATCH /events/:id`.
///
/// The body nests the schedules, ticket types, speakers and sponsors, as
/// the website's wizard does (`submitEventForApproval`); the contract lists
/// them as sub-resources too. See docs/TEAM_CONTRACT_GAPS.md.
class ScheduleSlot {
  ScheduleSlot({required this.date, this.startMinutes = 9 * 60, this.endMinutes = 17 * 60, this.title = ''});
  DateTime date;
  int startMinutes;
  int endMinutes;
  String title;

  Map<String, dynamic> toJson() {
    DateTime at(int m) => DateTime(date.year, date.month, date.day, m ~/ 60, m % 60);
    return {'title': title, 'startAt': at(startMinutes).toIso8601String(), 'endAt': at(endMinutes).toIso8601String()};
  }

  factory ScheduleSlot.fromJson(Map<String, dynamic> j) {
    final start = optDate(j, ['startAt', 'startsAt']) ?? DateTime.now();
    final end = optDate(j, ['endAt', 'endsAt']) ?? start.add(const Duration(hours: 8));
    return ScheduleSlot(
      date: DateTime(start.year, start.month, start.day),
      startMinutes: start.hour * 60 + start.minute,
      endMinutes: end.hour * 60 + end.minute,
      title: str(j, ['title']),
    );
  }
}

/// One session of the program (web `AgendaItem`: time, title, speaker),
/// on one of the event's days ([day] indexes [EventDraft.schedule]).
class AgendaDraft {
  AgendaDraft({this.day = 0, this.minutes = 9 * 60, this.title = '', this.speaker = ''});
  int day;
  int minutes;
  String title;
  String speaker;
}

class TicketTierDraft {
  TicketTierDraft({this.name = '', this.price = 0, this.capacity = 0, this.cancellable = false, this.id, List<String>? perks}) : perks = perks ?? [];

  /// Server id of an existing ticket type; null for a tier added in the wizard.
  final String? id;
  String name;
  int price;
  int capacity;
  bool cancellable;

  /// What the ticket includes (web `perks`).
  final List<String> perks;

  Map<String, dynamic> toJson() =>
      {if (id != null) 'id': id, 'name': name, 'price': price, 'capacity': capacity, 'cancellable': cancellable, 'perks': perks};

  factory TicketTierDraft.fromJson(Map<String, dynamic> j) => TicketTierDraft(
        id: j['id']?.toString(),
        name: str(j, ['name']),
        price: integer(j, ['price']),
        capacity: integer(j, ['capacity']),
        cancellable: flag(j, ['cancellable']),
        perks: strList(j, ['perks', 'features']),
      );

  TicketTierDraft copy() => TicketTierDraft(id: id, name: name, price: price, capacity: capacity, cancellable: cancellable, perks: [...perks]);
}

class SpeakerDraft {
  SpeakerDraft({this.name = '', this.bio = ''});
  String name;
  String bio;

  Map<String, dynamic> toJson() => {'name': name, 'bio': bio};

  factory SpeakerDraft.fromJson(Map<String, dynamic> j) => SpeakerDraft(name: str(j, ['name']), bio: str(j, ['bio']));
}

class EventDraft {
  EventDraft();

  String title = '';
  String category = 'Technology';
  String description = '';
  String format = 'IN_PERSON';
  String venue = '';
  String city = 'Cairo';
  String address = '';
  final List<ScheduleSlot> schedule = [];
  final List<TicketTierDraft> tickets = [];
  final List<SpeakerDraft> speakers = [];
  final List<String> sponsors = [];
  final List<AgendaDraft> agenda = [];

  /// The cover photo (a link; web `coverImage`).
  String coverImage = '';

  /// The most people the event can hold (web "Total Event Capacity"). 0 means
  /// "the sum of the ticket types".
  int totalCapacity = 0;

  /// The daily window new days start with (web "Daily Time Window"). Each
  /// day keeps its own times in [schedule]; this is only the default.
  int dailyStart = 9 * 60;
  int dailyEnd = 17 * 60;

  int get ticketCapacity => tickets.fold(0, (sum, t) => sum + t.capacity);
  int get capacity => totalCapacity > 0 ? totalCapacity : ticketCapacity;

  DateTime _at(ScheduleSlot s, int minutes) => DateTime(s.date.year, s.date.month, s.date.day, minutes ~/ 60, minutes % 60);

  DateTime get startsAt => schedule.isEmpty
      ? DateTime.now()
      : schedule.map((s) => _at(s, s.startMinutes)).reduce((a, b) => a.isBefore(b) ? a : b);
  DateTime get endsAt =>
      schedule.isEmpty ? startsAt : schedule.map((s) => _at(s, s.endMinutes)).reduce((a, b) => a.isAfter(b) ? a : b);

  /// The body of `POST /events` and `PATCH /events/:id`.
  Map<String, dynamic> toJson() => {
        'title': title,
        'category': category,
        'description': description,
        'format': format,
        'venue': {'name': venue, 'city': city, 'address': address},
        'capacity': capacity,
        'schedules': schedule.map((s) => s.toJson()).toList(),
        'ticketTypes': tickets.map((t) => t.toJson()).toList(),
        'speakers': speakers.map((s) => s.toJson()).toList(),
        'sponsors': [for (final name in sponsors) {'name': name}],
        'coverImage': coverImage,
        'agenda': [
          for (final a in agenda)
            if (schedule.isNotEmpty)
              {'startAt': _at(schedule[a.day.clamp(0, schedule.length - 1)], a.minutes).toIso8601String(), 'title': a.title, 'speaker': a.speaker},
        ],
      };

  /// Reads `GET /events/:id` (venue as an object or as flat fields).
  factory EventDraft.fromJson(Map<String, dynamic> j) {
    final venue = j['venue'];
    final v = venue is Map ? Map<String, dynamic>.from(venue) : <String, dynamic>{'name': venue, 'city': j['city'], 'address': j['address']};
    return EventDraft()
      ..title = str(j, ['title'])
      ..category = str(j, ['category', 'categoryName', 'cat'], 'Technology')
      ..description = str(j, ['description'])
      ..format = apiState(j['format'], 'IN_PERSON')
      ..venue = str(v, ['name'])
      ..city = str(v, ['city'], 'Cairo')
      ..address = str(v, ['address'])
      ..schedule.addAll(objList(j, ['schedules', 'schedule']).where((s) => pick(s, ['startAt', 'startsAt']) != null).map(ScheduleSlot.fromJson))
      ..tickets.addAll(objList(j, ['ticketTypes', 'tiers']).map(TicketTierDraft.fromJson))
      ..speakers.addAll(objList(j, ['speakers']).map(SpeakerDraft.fromJson))
      ..sponsors.addAll(strList(j, ['sponsors']))
      ..coverImage = str(j, ['coverImage', 'coverImagePath', 'imageUrl', 'img'])
      .._readAgenda(objList(j, ['agenda', 'sessions']))
      .._readCapacity(integer(j, ['capacity']));
  }

  /// A capacity above the ticket types' sum is a venue limit of its own.
  EventDraft _readCapacity(int total) {
    totalCapacity = total > ticketCapacity ? total : 0;
    return this;
  }

  EventDraft _readAgenda(List<Map<String, dynamic>> items) {
    if (schedule.isNotEmpty) {
      dailyStart = schedule.first.startMinutes;
      dailyEnd = schedule.first.endMinutes;
    }
    for (final a in items) {
      final at = optDate(a, ['startAt', 'startsAt']);
      if (at == null) continue;
      final day = schedule.indexWhere((d) => d.date.year == at.year && d.date.month == at.month && d.date.day == at.day);
      agenda.add(AgendaDraft(day: day < 0 ? 0 : day, minutes: at.hour * 60 + at.minute, title: str(a, ['title']), speaker: str(a, ['speaker'])));
    }
    return this;
  }

  /// A deep copy, so the edit screen can compare against what was loaded.
  EventDraft copy() => EventDraft.fromJson(toJson());
}

/// What the organizer may change, by event status (book: Event Lifecycle
/// State Diagram). The server enforces the same rules.
enum EventEditLevel {
  /// DRAFT, REJECTED: everything.
  full,

  /// APPROVED, PUBLISHED: description, speakers, sponsors, new ticket types,
  /// more seats. Title, category, format, venue, schedule and the existing
  /// ticket types' name, price and cancellation rule are locked — tickets may
  /// already be sold.
  limited,

  /// PENDING_APPROVAL (under review), ACTIVE, COMPLETED, CANCELLED.
  none,
}

/// The organizer may cancel an event until it is over (team backend:
/// DRAFT, PENDING_APPROVAL, REJECTED, APPROVED, PUBLISHED, ACTIVE).
bool canCancelEvent(String status) => status != 'COMPLETED' && status != 'CANCELLED';

EventEditLevel editLevelFor(String status) => switch (status) {
      'DRAFT' || 'REJECTED' => EventEditLevel.full,
      'APPROVED' || 'PUBLISHED' => EventEditLevel.limited,
      _ => EventEditLevel.none,
    };

/// Why [edited] breaks the [EventEditLevel.limited] rules compared with
/// [original], as an l10n key; null when the change is allowed.
String? limitedEditProblem(EventDraft original, EventDraft edited) {
  if (edited.title != original.title ||
      edited.category != original.category ||
      edited.format != original.format ||
      edited.venue != original.venue ||
      edited.city != original.city ||
      edited.address != original.address) {
    return 'lockedBasics';
  }
  String slots(EventDraft d) => d.schedule.map((s) => s.toJson().toString()).join('|');
  if (slots(edited) != slots(original)) return 'lockedSchedule';
  for (final old in original.tickets) {
    final now = edited.tickets.where((t) => t.id != null && t.id == old.id).firstOrNull;
    if (now == null) return 'lockedTierRemoved';
    if (now.name != old.name || now.price != old.price || now.cancellable != old.cancellable) return 'lockedTier';
    if (now.capacity < old.capacity) return 'lockedCapacity';
  }
  // Seats can be added after approval, never taken away.
  if (edited.capacity < original.capacity) return 'lockedCapacity';
  return null;
}
