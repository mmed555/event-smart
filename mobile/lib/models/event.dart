import 'json.dart';

/// Schema: TICKET_TYPES (`available_quantity`); web: `TicketTier` (`remaining`, `perks`).
class TicketType {
  const TicketType({
    required this.id,
    required this.name,
    required this.price,
    required this.remaining,
    this.capacity = 0,
    this.cancellable = false,
    this.perks = const [],
  });

  final String id;
  final String name;

  /// Price in EGP (whole pounds). The server always recalculates totals.
  final int price;
  final int capacity;
  final int remaining;
  final bool cancellable;
  final List<String> perks;

  bool get soldOut => remaining <= 0;

  TicketType copyWith({int? remaining}) => TicketType(
        id: id,
        name: name,
        price: price,
        capacity: capacity,
        remaining: remaining ?? this.remaining,
        cancellable: cancellable,
        perks: perks,
      );

  factory TicketType.fromJson(Map<String, dynamic> j) => TicketType(
        id: '${j['id']}',
        name: str(j, ['name']),
        price: integer(j, ['price']),
        capacity: integer(j, ['capacity']),
        remaining: integer(j, ['availableQuantity', 'remaining', 'available']),
        cancellable: flag(j, ['cancellable']),
        perks: strList(j, ['perks']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'price': price,
        'capacity': capacity,
        'availableQuantity': remaining,
        'cancellable': cancellable,
        if (perks.isNotEmpty) 'perks': perks,
      };
}

/// One appearance of a speaker at an event (web `SpeakerEventRef`).
class SpeakerAppearance {
  const SpeakerAppearance({required this.id, required this.title, required this.role, this.titleAr, this.roleAr, this.venue, this.date, this.dateLabel});

  /// The event's id when it is on the platform.
  final String id;
  final String title;
  final String? titleAr;

  /// What the speaker did there, e.g. "Keynote Speaker".
  final String role;
  final String? roleAr;
  final String? venue;
  final DateTime? date;

  /// The website's display text (`Nov 18, 2025`) when there is no date.
  final String? dateLabel;

  factory SpeakerAppearance.fromJson(Map<String, dynamic> j) => SpeakerAppearance(
        id: '${j['id'] ?? ''}',
        title: str(j, ['title']),
        titleAr: optStr(j, ['titleAr']),
        role: str(j, ['role']),
        roleAr: optStr(j, ['roleAr']),
        venue: optStr(j, ['venue']),
        date: optDate(j, ['date', 'startAt']),
        dateLabel: pick(j, ['date']) is String && optDate(j, ['date']) == null ? j['date'] as String : null,
      );
}

/// Schema: SPEAKERS (`name`, `bio`, `photo_path`, `linkedin_url`); web: `Speaker`.
/// The rest of the website's profile (Arabic texts, links, expertise and
/// other appearances) is listed in docs/TEAM_CONTRACT_GAPS.md.
class Speaker {
  const Speaker({
    required this.id,
    required this.name,
    this.nameAr,
    this.role,
    this.roleAr,
    this.company,
    this.companyAr,
    this.photoUrl,
    this.bio,
    this.bioAr,
    this.linkedinUrl,
    this.twitterUrl,
    this.website,
    this.email,
    this.expertise = const [],
    this.pastEvents = const [],
    this.upcomingEvents = const [],
  });

  final String id;
  final String name;
  final String? nameAr;
  final String? role;
  final String? roleAr;
  final String? company;
  final String? companyAr;
  final String? photoUrl;
  final String? bio;
  final String? bioAr;
  final String? linkedinUrl;
  final String? twitterUrl;
  final String? website;
  final String? email;
  final List<String> expertise;
  final List<SpeakerAppearance> pastEvents;
  final List<SpeakerAppearance> upcomingEvents;

  String localName(String lang) => lang == 'ar' && nameAr != null ? nameAr! : name;
  String? localRole(String lang) => lang == 'ar' && roleAr != null ? roleAr : role;
  String? localCompany(String lang) => lang == 'ar' && companyAr != null ? companyAr : company;
  String? localBio(String lang) => lang == 'ar' && bioAr != null ? bioAr : bio;

  factory Speaker.fromJson(Map<String, dynamic> j) => Speaker(
        id: '${j['id'] ?? j['name']}',
        name: str(j, ['name']),
        nameAr: optStr(j, ['nameAr']),
        role: optStr(j, ['role', 'title']),
        roleAr: optStr(j, ['roleAr']),
        company: optStr(j, ['company']),
        companyAr: optStr(j, ['companyAr']),
        photoUrl: optStr(j, ['photoPath', 'avatar', 'photoUrl']),
        bio: optStr(j, ['bio']),
        bioAr: optStr(j, ['bioAr']),
        linkedinUrl: optStr(j, ['linkedinUrl', 'linkedin']),
        twitterUrl: optStr(j, ['twitterUrl', 'twitter']),
        website: optStr(j, ['website']),
        email: optStr(j, ['email']),
        expertise: strList(j, ['expertise']),
        pastEvents: objList(j, ['pastEvents']).map(SpeakerAppearance.fromJson).toList(),
        upcomingEvents: objList(j, ['upcomingEvents']).map(SpeakerAppearance.fromJson).toList(),
      );
}

/// Schema: EVENT_SCHEDULES (`start_at`, `end_at`, `location_room`); web: `AgendaItem`
/// (`time` as text, `stage`).
class AgendaItem {
  const AgendaItem({required this.id, required this.title, this.startsAt, this.endsAt, this.time, this.speaker, this.room});

  final String id;
  final String title;
  final DateTime? startsAt;
  final DateTime? endsAt;

  /// The web's display text, e.g. `09:00 - 10:00`, when there are no times.
  final String? time;
  final String? speaker;
  final String? room;

  factory AgendaItem.fromJson(Map<String, dynamic> j) => AgendaItem(
        id: '${j['id'] ?? j['title']}',
        title: str(j, ['title']),
        startsAt: optDate(j, ['startAt', 'startsAt']),
        endsAt: optDate(j, ['endAt', 'endsAt']),
        time: optStr(j, ['time']),
        speaker: optStr(j, ['speaker']),
        room: optStr(j, ['locationRoom', 'stage']),
      );
}

/// Schema: SPONSORS; web: `Sponsor`.
class Sponsor {
  const Sponsor({required this.id, required this.name, this.tier, this.logoUrl});
  final String id;
  final String name;

  /// Platinum, Gold or Silver.
  final String? tier;
  final String? logoUrl;

  factory Sponsor.fromJson(Map<String, dynamic> j) => Sponsor(
        id: '${j['id'] ?? j['name']}',
        name: str(j, ['name']),
        tier: optStr(j, ['tier']),
        logoUrl: optStr(j, ['logoPath', 'logo']),
      );
}

/// An event as attendees see it (`GET /events`, `GET /events/:id`).
/// Schema: EVENTS with its category, venue, schedules, ticket types,
/// speakers and sponsors; web: `EventItem`.
class EventItem {
  const EventItem({
    required this.id,
    required this.title,
    required this.organizerName,
    required this.category,
    required this.city,
    required this.venue,
    required this.startsAt,
    required this.endsAt,
    required this.format,
    required this.description,
    required this.ticketTypes,
    this.titleAr,
    this.descriptionAr,
    this.address,
    this.matchScore,
    this.imageUrl,
    this.organizerId,
    this.capacity = 0,
    this.status = 'PUBLISHED',
    this.rating,
    this.reviewsCount = 0,
    this.featured = false,
    this.speakers = const [],
    this.agenda = const [],
    this.sponsors = const [],
  });

  final String id;
  final String title;
  final String? titleAr;
  final String organizerName;
  final String? organizerId;
  final String category;
  final String city;

  /// VENUES.name.
  final String venue;
  final String? address;
  final DateTime startsAt;
  final DateTime endsAt;

  /// IN_PERSON, ONLINE or HYBRID.
  final String format;
  final String description;
  final String? descriptionAr;
  final List<TicketType> ticketTypes;

  /// 0..1 score from the AI recommendation service, when available.
  final double? matchScore;

  /// EVENTS.cover_image_path (web: `img`).
  final String? imageUrl;
  final int capacity;

  /// DRAFT, PENDING_APPROVAL, APPROVED, REJECTED, PUBLISHED, ACTIVE, COMPLETED, CANCELLED.
  final String status;
  final double? rating;
  final int reviewsCount;
  final bool featured;
  final List<Speaker> speakers;
  final List<AgendaItem> agenda;
  final List<Sponsor> sponsors;

  String localTitle(String lang) => lang == 'ar' && titleAr != null ? titleAr! : title;
  String localDescription(String lang) => lang == 'ar' && descriptionAr != null ? descriptionAr! : description;

  bool get isMultiDay =>
      DateTime(endsAt.year, endsAt.month, endsAt.day)
          .isAfter(DateTime(startsAt.year, startsAt.month, startsAt.day));

  int get minPrice => ticketTypes.isEmpty
      ? 0
      : ticketTypes.map((t) => t.price).reduce((a, b) => a < b ? a : b);

  int get remaining => ticketTypes.fold(0, (sum, t) => sum + t.remaining);

  EventItem copyWith({
    List<TicketType>? ticketTypes,
    double? matchScore,
    String? description,
    String? status,
    String? imageUrl,
    int? capacity,
    List<AgendaItem>? agenda,
  }) =>
      EventItem(
        id: id,
        title: title,
        titleAr: titleAr,
        organizerName: organizerName,
        organizerId: organizerId,
        category: category,
        city: city,
        venue: venue,
        address: address,
        startsAt: startsAt,
        endsAt: endsAt,
        format: format,
        description: description ?? this.description,
        descriptionAr: descriptionAr,
        ticketTypes: ticketTypes ?? this.ticketTypes,
        matchScore: matchScore ?? this.matchScore,
        imageUrl: imageUrl ?? this.imageUrl,
        capacity: capacity ?? this.capacity,
        status: status ?? this.status,
        rating: rating,
        reviewsCount: reviewsCount,
        featured: featured,
        speakers: speakers,
        agenda: agenda ?? this.agenda,
        sponsors: sponsors,
      );

  factory EventItem.fromJson(Map<String, dynamic> j) {
    final venue = pick(j, ['venue']);
    final venueMap = venue is Map ? Map<String, dynamic>.from(venue) : const <String, dynamic>{};
    final organizer = pick(j, ['organizer']);
    final agenda = objList(j, ['schedules', 'eventSchedules', 'agenda']).map(AgendaItem.fromJson).toList();
    final firstSlot = agenda.where((a) => a.startsAt != null).map((a) => a.startsAt!).fold<DateTime?>(
        null, (min, d) => min == null || d.isBefore(min) ? d : min);
    final lastSlot = agenda.where((a) => a.endsAt != null).map((a) => a.endsAt!).fold<DateTime?>(
        null, (max, d) => max == null || d.isAfter(max) ? d : max);
    final dateStr = optStr(j, ['date']);
    final timeStr = optStr(j, ['time']) ?? '09:00';
    final parsedDateTime = dateStr != null ? DateTime.tryParse('${dateStr}T$timeStr:00') : null;
    final starts = optDate(j, ['startsAt', 'startAt', 'startDate']) ?? parsedDateTime ?? firstSlot ?? DateTime.now();
    return EventItem(
      id: '${j['id']}',
      title: str(j, ['title']),
      titleAr: optStr(j, ['titleAr']),
      organizerName: organizer is Map
          ? '${organizer['organizationName'] ?? organizer['name'] ?? ''}'
          : str(j, ['organizerName', 'organizer']),
      organizerId: (pick(j, ['organizerId']) ?? (organizer is Map ? organizer['id'] ?? organizer['userId'] : null))?.toString(),
      category: str(j, ['category', 'categoryName', 'cat']),
      city: venueMap.isNotEmpty ? '${venueMap['city'] ?? ''}' : str(j, ['city']),
      venue: venueMap.isNotEmpty ? '${venueMap['name'] ?? ''}' : str(j, ['venue', 'venueName']),
      address: venueMap.isNotEmpty ? venueMap['address'] as String? : optStr(j, ['address']),
      startsAt: starts,
      endsAt: optDate(j, ['endsAt', 'endAt', 'endDate']) ?? lastSlot ?? starts.add(const Duration(hours: 3)),
      format: apiState(pick(j, ['format']), 'IN_PERSON'),
      description: str(j, ['description']),
      descriptionAr: optStr(j, ['descriptionAr']),
      ticketTypes: objList(j, ['ticketTypes', 'tiers']).map(TicketType.fromJson).toList(),
      matchScore: score01(pick(j, ['matchScore', 'match', 'score'])),
      imageUrl: optStr(j, ['coverImagePath', 'imageUrl', 'img']),
      capacity: integer(j, ['capacity']),
      status: apiState(pick(j, ['status']), 'PUBLISHED'),
      rating: optDbl(j, ['rating', 'averageRating']),
      reviewsCount: integer(j, ['reviewsCount']),
      featured: flag(j, ['featured']),
      speakers: objList(j, ['speakers']).map(Speaker.fromJson).toList(),
      agenda: agenda,
      sponsors: objList(j, ['sponsors']).map(Sponsor.fromJson).toList(),
    );
  }
}
