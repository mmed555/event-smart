import 'json.dart';
import 'vendor.dart';

/// One month of the "Platform Marketplace Growth" chart (bars as % of the peak).
class GrowthPoint {
  const GrowthPoint(this.month, this.users, this.bookings);
  final String month;
  final int users;
  final int bookings;

  factory GrowthPoint.fromJson(Map<String, dynamic> j) =>
      GrowthPoint(str(j, ['month', 'm']), integer(j, ['users', 'u']), integer(j, ['bookings', 'b']));
}

/// One bar of "Active Events by Category".
class CategoryShare {
  const CategoryShare(this.name, this.nameAr, this.count, this.percent);
  final String name;
  final String nameAr;
  final int count;
  final int percent;

  String label(bool arabic) => arabic && nameAr.isNotEmpty ? nameAr : name;

  factory CategoryShare.fromJson(Map<String, dynamic> j) =>
      CategoryShare(str(j, ['name']), str(j, ['nameAr']), integer(j, ['count']), integer(j, ['percent']));
}

/// `GET /admin/analytics`: every figure of the website's Platform Overview
/// (the cards, the "Cross-System Operational Telemetry" sectors, the growth
/// chart and the category bars), plus the two review queues.
class AdminOverview {
  const AdminOverview({
    required this.pendingEvents,
    required this.pendingKyc,
    required this.totalUsers,
    required this.totalEvents,
    required this.totalBookings,
    required this.verifiedVendors,
    this.openDisputes = 0,
    this.revenue = 0,
    this.latestPendingEvent,
    this.latestPendingKyc,
    this.latestOpenDispute,
    this.usersGrowth = 0,
    this.eventsGrowth = 0,
    this.bookingsGrowth = 0,
    this.kycCoverage = 0,
    this.gateVerifySeconds = 0,
    this.audienceUsers = 0,
    this.issuedTickets = 0,
    this.attendanceRate = 0,
    this.avgTicketPrice = 0,
    this.refundedTickets = 0,
    this.refundedPercent = 0,
    this.verifiedOrganizers = 0,
    this.publishedEvents = 0,
    this.completedEvents = 0,
    this.activeRfqs = 0,
    this.quotesSubmitted = 0,
    this.contractsAwarded = 0,
    this.avgResponseHours = 0,
    this.aiSuggestions = 0,
    this.slotExtractionRate = 0,
    this.scansToday = 0,
    this.replaysBlocked = 0,
    this.growth = const [],
    this.categories = const [],
  });

  final int pendingEvents;
  final int pendingKyc;
  final int totalUsers;
  final int totalEvents;
  final int totalBookings;
  final int verifiedVendors;
  final int openDisputes;

  /// EGP.
  final int revenue;

  /// The newest item of each queue ("Latest: ...").
  final String? latestPendingEvent;
  final String? latestPendingKyc;
  final String? latestOpenDispute;

  /// Percent change shown under the cards (+9.1%, +12.0%, +15.3%).
  final double usersGrowth;
  final double eventsGrowth;
  final double bookingsGrowth;

  /// Share of vendors with a verified KYC (100% KYC).
  final int kycCoverage;

  /// Average QR verification, in seconds (the SLA is < 1 s).
  final double gateVerifySeconds;

  // Ticketing & audience.
  final int audienceUsers;
  final int issuedTickets;
  final double attendanceRate;
  final int avgTicketPrice;
  final int refundedTickets;
  final double refundedPercent;

  // Organizers & events.
  final int verifiedOrganizers;
  final int publishedEvents;
  final int completedEvents;

  // B2B vendors & RFQ.
  final int activeRfqs;
  final int quotesSubmitted;
  final int contractsAwarded;
  final double avgResponseHours;

  // AI & gate ingress.
  final int aiSuggestions;
  final double slotExtractionRate;
  final int scansToday;
  final int replaysBlocked;

  final List<GrowthPoint> growth;
  final List<CategoryShare> categories;

  /// Items that wait for a decision (the red banner).
  int get actionNeeded => pendingEvents + pendingKyc + openDisputes;

  factory AdminOverview.fromJson(Map<String, dynamic> j) => AdminOverview(
        pendingEvents: integer(j, ['pendingEvents']),
        pendingKyc: integer(j, ['pendingKyc']),
        totalUsers: integer(j, ['totalUsers']),
        totalEvents: integer(j, ['totalEvents']),
        totalBookings: integer(j, ['totalBookings']),
        verifiedVendors: integer(j, ['verifiedVendors']),
        openDisputes: integer(j, ['openDisputes']),
        revenue: integer(j, ['revenue', 'totalRevenue']),
        latestPendingEvent: optStr(j, ['latestPendingEvent']),
        latestPendingKyc: optStr(j, ['latestPendingKyc']),
        latestOpenDispute: optStr(j, ['latestOpenDispute']),
        usersGrowth: dbl(j, ['usersGrowth']),
        eventsGrowth: dbl(j, ['eventsGrowth']),
        bookingsGrowth: dbl(j, ['bookingsGrowth']),
        kycCoverage: integer(j, ['kycCoverage']),
        gateVerifySeconds: dbl(j, ['gateVerifySeconds']),
        audienceUsers: integer(j, ['audienceUsers']),
        issuedTickets: integer(j, ['issuedTickets']),
        attendanceRate: dbl(j, ['attendanceRate']),
        avgTicketPrice: integer(j, ['avgTicketPrice']),
        refundedTickets: integer(j, ['refundedTickets']),
        refundedPercent: dbl(j, ['refundedPercent']),
        verifiedOrganizers: integer(j, ['verifiedOrganizers']),
        publishedEvents: integer(j, ['publishedEvents']),
        completedEvents: integer(j, ['completedEvents']),
        activeRfqs: integer(j, ['activeRfqs']),
        quotesSubmitted: integer(j, ['quotesSubmitted']),
        contractsAwarded: integer(j, ['contractsAwarded']),
        avgResponseHours: dbl(j, ['avgResponseHours']),
        aiSuggestions: integer(j, ['aiSuggestions']),
        slotExtractionRate: dbl(j, ['slotExtractionRate']),
        scansToday: integer(j, ['scansToday']),
        replaysBlocked: integer(j, ['replaysBlocked']),
        growth: objList(j, ['growth']).map(GrowthPoint.fromJson).toList(),
        categories: objList(j, ['categories']).map(CategoryShare.fromJson).toList(),
      );
}

/// Accepts either a list (count its items) or a number.
int _count(Object? v) => v is List ? v.length : (v is num ? v.toInt() : 0);

/// A ticket tier line of the review's "Ticket Tiers & Capacity Audit".
class TierAudit {
  const TierAudit(this.name, this.price, this.capacity);
  final String name;
  final int price;
  final int capacity;

  factory TierAudit.fromJson(Map<String, dynamic> j) => TierAudit(str(j, ['name']), integer(j, ['price']), integer(j, ['capacity']));
}

/// A line of the review's "Agenda & Session Schedule".
class AgendaAudit {
  const AgendaAudit(this.time, this.title);
  final String time;
  final String title;

  factory AgendaAudit.fromJson(Map<String, dynamic> j) => AgendaAudit(str(j, ['time', 'startAt']), str(j, ['title']));
}

/// An event waiting for (or already given) a Super Admin decision
/// (web `AdminModerationEvent`).
class EventReview {
  const EventReview({
    required this.id,
    required this.title,
    required this.organizerName,
    required this.city,
    required this.startsAt,
    required this.endsAt,
    required this.description,
    required this.ticketTypes,
    required this.capacity,
    required this.speakers,
    required this.organizerVerified,
    required this.status,
    this.category = '',
    this.venue = '',
    this.organizerEmail,
    this.rejectionReason,
    this.submittedAt,
    this.tiers = const [],
    this.agenda = const [],
    this.venueConfirmed = true,
    this.pricingValid = true,
    this.contentClean = true,
  });

  final String id;
  final String title;
  final String organizerName;
  final String? organizerEmail;
  final String category;
  final String venue;
  final String city;
  final DateTime startsAt;
  final DateTime endsAt;
  final String description;
  final int ticketTypes;
  final int capacity;
  final int speakers;
  final bool organizerVerified;
  final DateTime? submittedAt;

  /// PENDING_APPROVAL, APPROVED, REJECTED or CANCELLED.
  final String status;

  /// The Super Admin's notes (web `rejectionNotes`).
  final String? rejectionReason;

  final List<TierAudit> tiers;
  final List<AgendaAudit> agenda;

  /// The website's "AI Safety & Policy Scan": venue and permits, pricing
  /// matrix and content safety (`complianceCheck`).
  final bool venueConfirmed;
  final bool pricingValid;
  final bool contentClean;

  bool get isPending => status == 'PENDING_APPROVAL';

  /// Approved and live: the Super Admin may still suspend it in an emergency.
  bool get isLive => status == 'APPROVED' || status == 'PUBLISHED';

  EventReview decided(String next, {String? reason}) => EventReview(
        id: id,
        title: title,
        organizerName: organizerName,
        organizerEmail: organizerEmail,
        category: category,
        venue: venue,
        city: city,
        startsAt: startsAt,
        endsAt: endsAt,
        description: description,
        ticketTypes: ticketTypes,
        capacity: capacity,
        speakers: speakers,
        organizerVerified: organizerVerified,
        submittedAt: submittedAt,
        status: next,
        rejectionReason: next == 'APPROVED' ? null : reason,
        tiers: tiers,
        agenda: agenda,
        venueConfirmed: venueConfirmed,
        pricingValid: pricingValid,
        contentClean: contentClean,
      );

  factory EventReview.fromJson(Map<String, dynamic> j) {
    final organizer = pick(j, ['organizer']);
    final venue = pick(j, ['venue']);
    final starts = date(j, ['startsAt', 'startAt', 'date']);
    return EventReview(
      id: '${j['id']}',
      title: str(j, ['title']),
      organizerName: organizer is Map ? '${organizer['organizationName'] ?? organizer['name'] ?? ''}' : str(j, ['organizerName']),
      organizerEmail: optStr(j, ['organizerEmail']),
      category: str(j, ['category', 'categoryName']),
      venue: venue is Map ? '${venue['name'] ?? ''}' : '${venue ?? ''}',
      city: venue is Map ? '${venue['city'] ?? ''}' : str(j, ['city']),
      startsAt: starts,
      endsAt: optDate(j, ['endsAt', 'endAt']) ?? starts,
      description: str(j, ['description']),
      ticketTypes: _count(pick(j, ['ticketTypes', 'tiers'])),
      capacity: integer(j, ['capacity']),
      speakers: _count(pick(j, ['speakers'])),
      organizerVerified: flag(j, ['organizerVerified'], true),
      submittedAt: optDate(j, ['submittedAt']),
      status: apiState(j['status'], 'PENDING_APPROVAL'),
      rejectionReason: optStr(j, ['rejectionReason', 'rejectionNotes', 'reason']),
      tiers: objList(j, ['ticketTypes', 'tiers']).map(TierAudit.fromJson).toList(),
      agenda: objList(j, ['agenda', 'schedules']).map(AgendaAudit.fromJson).toList(),
      venueConfirmed: flag(obj(j, ['complianceCheck']), ['venueConfirmed'], true),
      pricingValid: flag(obj(j, ['complianceCheck']), ['pricingValid'], true),
      contentClean: flag(obj(j, ['complianceCheck']), ['aiContentClean'], true),
    );
  }
}

/// A vendor in the KYC review queue (web `VendorKYCItem`).
class KycReview {
  const KycReview({
    required this.vendorId,
    required this.companyName,
    required this.category,
    required this.city,
    required this.kyc,
    this.contactPerson,
    this.email,
    this.phone,
    this.submittedAt,
    this.commercialRegistrationNumber,
    this.taxRegistrationNumber,
    this.establishedYear,
    this.reviewedAt,
  });

  final String vendorId;
  final String companyName;
  final String category;
  final String city;
  final VendorKyc kyc;
  final String? contactPerson;
  final String? email;
  final String? phone;
  final DateTime? submittedAt;
  final String? commercialRegistrationNumber;
  final String? taxRegistrationNumber;
  final int? establishedYear;
  final DateTime? reviewedAt;

  String get initials {
    final parts = companyName.split(' ').where((p) => p.isNotEmpty).toList();
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  factory KycReview.fromJson(Map<String, dynamic> j) {
    final kyc = obj(j, ['kyc']);
    return KycReview(
      vendorId: '${pick(j, ['companyId', 'vendorId', 'userId', 'id'])}',
      companyName: str(j, ['companyName', 'name']),
      category: str(j, ['category']),
      city: str(j, ['city', 'location']),
      kyc: VendorKyc.fromJson(kyc.isEmpty ? j : kyc),
      contactPerson: optStr(j, ['contactPerson']),
      email: optStr(j, ['email']),
      phone: optStr(j, ['phone']),
      submittedAt: optDate(j, ['submittedAt']),
      commercialRegistrationNumber: optStr(j, ['commercialRegistrationNumber']),
      taxRegistrationNumber: optStr(j, ['taxRegistrationNumber']),
      establishedYear: pick(j, ['establishedYear']) == null ? null : integer(j, ['establishedYear']),
      reviewedAt: optDate(j, ['reviewedAt']),
    );
  }
}
