import 'json.dart';

/// KYC of an execution company. Schema EXECUTION_COMPANIES.verification_status
/// (PENDING, VERIFIED, REJECTED, REVISION_REQUESTED) plus the web's
/// UNVERIFIED for a company that has not sent its documents yet.
/// Only VERIFIED vendors may submit quotations (enforced by the server).
enum KycStatus { unverified, pending, verified, rejected, revisionRequested }

KycStatus kycFromString(Object? v) => switch (apiState(v)) {
      'PENDING' => KycStatus.pending,
      'VERIFIED' => KycStatus.verified,
      'REJECTED' => KycStatus.rejected,
      'REVISION_REQUESTED' => KycStatus.revisionRequested,
      _ => KycStatus.unverified,
    };

String kycToApi(KycStatus s) => switch (s) {
      KycStatus.unverified => 'UNVERIFIED',
      KycStatus.pending => 'PENDING',
      KycStatus.verified => 'VERIFIED',
      KycStatus.rejected => 'REJECTED',
      KycStatus.revisionRequested => 'REVISION_REQUESTED',
    };

/// The two documents the Super Admin checks (schema: commercial_register_path,
/// tax_card_path; web `KYCDocument.type`).
enum KycDocType { commercialRegister, taxCard }

String kycDocToApi(KycDocType t) => t == KycDocType.commercialRegister ? 'commercial_register' : 'tax_card';
KycDocType kycDocFromApi(Object? v) =>
    '$v'.toLowerCase().replaceAll(RegExp('[^a-z]'), '') == 'taxcard' ? KycDocType.taxCard : KycDocType.commercialRegister;

class KycDocument {
  const KycDocument({
    required this.type,
    required this.fileName,
    required this.sizeBytes,
    required this.uploadedAt,
    this.url,
    this.docNumber,
    this.issueDate,
    this.expiryDate,
  });

  final KycDocType type;
  final String fileName;
  final int sizeBytes;
  final DateTime uploadedAt;

  /// Where the admin can open the file (server upload storage).
  final String? url;

  /// Register / tax card number (web `KYCDocument.docNumber`).
  final String? docNumber;

  /// Issue and expiry dates printed on the document (web `KYCDocument`).
  final DateTime? issueDate;
  final DateTime? expiryDate;

  bool get expired => expiryDate != null && expiryDate!.isBefore(DateTime.now());

  String get sizeLabel => sizeBytes >= 1024 * 1024
      ? '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
      : '${(sizeBytes / 1024).ceil()} KB';

  static int _parseSize(Object? v) {
    if (v is num) return v.toInt();
    final m = RegExp(r'([\d.]+)\s*(MB|KB)', caseSensitive: false).firstMatch('${v ?? ''}');
    if (m == null) return 0;
    final n = double.parse(m[1]!);
    return (m[2]!.toUpperCase() == 'MB' ? n * 1024 * 1024 : n * 1024).round();
  }

  factory KycDocument.fromJson(Map<String, dynamic> j) => KycDocument(
        type: kycDocFromApi(j['type']),
        fileName: str(j, ['fileName', 'title'], 'document'),
        sizeBytes: _parseSize(pick(j, ['sizeBytes', 'fileSize'])),
        uploadedAt: date(j, ['uploadedAt', 'issueDate']),
        url: optStr(j, ['url', 'fileUrl', 'path']),
        docNumber: optStr(j, ['docNumber']),
        issueDate: optDate(j, ['issueDate']),
        expiryDate: optDate(j, ['expiryDate']),
      );
}

class VendorKyc {
  const VendorKyc({required this.status, required this.documents, this.rejectionReason});

  final KycStatus status;
  final Map<KycDocType, KycDocument> documents;

  /// EXECUTION_COMPANIES.rejection_reason (also the revision notes).
  final String? rejectionReason;

  bool get hasAllDocuments => KycDocType.values.every(documents.containsKey);

  /// The vendor may (re)send documents.
  bool get editable => status == KycStatus.unverified || status == KycStatus.rejected || status == KycStatus.revisionRequested;

  /// Reads `{ status, documents: [...] }` and the web's
  /// `{ documents: { commercialRegister: {...}, taxCard: {...} } }`.
  factory VendorKyc.fromJson(Map<String, dynamic> j) {
    final docs = <KycDocType, KycDocument>{};
    final raw = j['documents'];
    if (raw is List) {
      for (final d in raw.whereType<Map>()) {
        final doc = KycDocument.fromJson(Map<String, dynamic>.from(d));
        docs[doc.type] = doc;
      }
    } else if (raw is Map) {
      for (final e in raw.entries) {
        if (e.value is! Map) continue;
        final type = kycDocFromApi(e.key);
        docs[type] = KycDocument.fromJson({...Map<String, dynamic>.from(e.value as Map), 'type': kycDocToApi(type)});
      }
    }
    return VendorKyc(
      status: kycFromString(pick(j, ['status', 'kycStatus', 'verificationStatus'])),
      documents: docs,
      rejectionReason: optStr(j, ['rejectionReason', 'revisionNotes']),
    );
  }
}

/// SERVICE_REQUESTS.status (OPEN, CLOSED, AWARDED, EXPIRED) plus the web's
/// QUOTED (has quotations) and CANCELLED.
enum RfqState { open, quoted, awarded, closed, expired, cancelled }

RfqState rfqStateFromApi(Object? v) => switch (apiState(v)) {
      'QUOTED' => RfqState.quoted,
      'AWARDED' || 'ACCEPTED' => RfqState.awarded,
      'CLOSED' || 'FULFILLED' => RfqState.closed,
      'EXPIRED' => RfqState.expired,
      'CANCELLED' => RfqState.cancelled,
      _ => RfqState.open,
    };

/// QUOTATIONS.status.
enum QuotationStatus { pending, accepted, rejected, expired }

QuotationStatus quotationStatusFromApi(Object? v) => switch (apiState(v)) {
      'ACCEPTED' => QuotationStatus.accepted,
      'REJECTED' => QuotationStatus.rejected,
      'EXPIRED' => QuotationStatus.expired,
      _ => QuotationStatus.pending,
    };

/// An RFQ from one vendor's point of view (web `VendorRFQStatus` + its own
/// quotation): new, quoted (waiting), accepted, lost (another vendor won or
/// the quote was rejected) or expired.
enum RfqStatus { newRequest, quoted, accepted, lost, expired }

/// One line of a quotation (web `VendorQuotationItem.items`: title, qty, unitPrice).
class QuoteItem {
  const QuoteItem({required this.name, required this.quantity, required this.unitPrice});
  final String name;
  final int quantity;

  /// EGP per unit.
  final int unitPrice;

  int get lineTotal => unitPrice * quantity;

  Map<String, dynamic> toJson() => {'title': name, 'qty': quantity, 'unitPrice': unitPrice};

  factory QuoteItem.fromJson(Map<String, dynamic> j) => QuoteItem(
        name: str(j, ['title', 'name']),
        quantity: integer(j, ['qty', 'quantity'], 1),
        unitPrice: integer(j, ['unitPrice', 'price']),
      );
}

/// A vendor's offer for an RFQ (schema QUOTATIONS; web
/// `VendorQuotationItem` and `OrganizerQuotationComparison`).
class Quotation {
  const Quotation({
    required this.id,
    required this.rfqId,
    required this.vendorId,
    required this.vendorName,
    required this.items,
    required this.total,
    required this.validUntil,
    required this.terms,
    required this.status,
    this.submittedAt,
    this.durationDays,
    this.scope = '',
    this.matchScore,
    this.vendorRating,
    this.vendorVerified = true,
    this.depositPercent,
    this.organizerNote,
  });

  final String id;
  final String rfqId;
  final String vendorId;
  final String vendorName;

  /// QUOTATIONS.deliverables_json.
  final List<QuoteItem> items;

  /// QUOTATIONS.proposed_price (the server's sum of the items).
  final int total;
  final DateTime validUntil;

  /// QUOTATIONS.terms (payment terms, cancellation fee, ...).
  final String terms;

  /// QUOTATIONS.scope_of_work.
  final String scope;

  /// QUOTATIONS.duration, in days.
  final int? durationDays;
  final QuotationStatus status;
  final DateTime? submittedAt;

  /// 0..1 from the vendor matching engine (AI-05), organizer side.
  final double? matchScore;
  final double? vendorRating;
  final bool vendorVerified;

  /// Advance payment asked, in percent (web `VendorQuotationItem.depositPercent`).
  final int? depositPercent;

  /// What the organizer wrote when awarding or declining (web `feedbackFromOrganizer`).
  final String? organizerNote;

  /// How the RFQ stands for the vendor who sent this quotation.
  RfqStatus get offerStatus => switch (status) {
        QuotationStatus.pending => RfqStatus.quoted,
        QuotationStatus.accepted => RfqStatus.accepted,
        QuotationStatus.rejected => RfqStatus.lost,
        QuotationStatus.expired => RfqStatus.expired,
      };

  Quotation withStatus(QuotationStatus next) => Quotation(
        id: id,
        rfqId: rfqId,
        vendorId: vendorId,
        vendorName: vendorName,
        items: items,
        total: total,
        validUntil: validUntil,
        terms: terms,
        scope: scope,
        durationDays: durationDays,
        status: next,
        submittedAt: submittedAt,
        matchScore: matchScore,
        vendorRating: vendorRating,
        vendorVerified: vendorVerified,
        depositPercent: depositPercent,
        organizerNote: organizerNote,
      );

  factory Quotation.fromJson(Map<String, dynamic> j) {
    final company = obj(j, ['company', 'vendor']);
    final items = objList(j, ['items', 'deliverables', 'deliverablesJson']).map(QuoteItem.fromJson).toList();
    return Quotation(
      id: '${j['id']}',
      rfqId: str(j, ['rfqId', 'requestId']),
      vendorId: '${pick(j, ['companyId', 'vendorId']) ?? company['id'] ?? company['userId'] ?? ''}',
      vendorName: company.isNotEmpty ? '${company['companyName'] ?? company['name'] ?? ''}' : str(j, ['vendorName', 'companyName']),
      items: items,
      total: pick(j, ['proposedPrice', 'total']) != null
          ? integer(j, ['proposedPrice', 'total'])
          : items.fold(0, (sum, i) => sum + i.lineTotal),
      validUntil: date(j, ['validUntil']),
      terms: str(j, ['terms', 'paymentTerms']),
      scope: str(j, ['scopeOfWork', 'scopeSummary']),
      durationDays: pick(j, ['duration', 'timelineDays', 'deliveryDays']) == null
          ? null
          : integer(j, ['duration', 'timelineDays', 'deliveryDays']),
      status: quotationStatusFromApi(j['status']),
      submittedAt: optDate(j, ['submittedAt', 'createdAt']),
      matchScore: score01(pick(j, ['aiMatchScore', 'matchScore'])),
      vendorRating: optDbl(j, ['vendorRating']),
      vendorVerified: flag(j, ['verifiedKyc', 'vendorVerified'], true),
      depositPercent: pick(j, ['depositPercent']) == null ? null : integer(j, ['depositPercent']),
      organizerNote: optStr(j, ['feedbackFromOrganizer', 'organizerNote']),
    );
  }
}

/// What the organizer asks for (web `OrganizerRFQPayload.items`).
class RfqItem {
  const RfqItem({required this.name, required this.quantity, this.unit = '', this.specs = ''});
  final String name;
  final int quantity;
  final String unit;
  final String specs;

  Map<String, dynamic> toJson() => {'name': name, 'qty': quantity, 'unit': unit, 'specs': specs};

  factory RfqItem.fromJson(Map<String, dynamic> j) =>
      RfqItem(name: str(j, ['name', 'title']), quantity: integer(j, ['qty', 'quantity'], 1), unit: str(j, ['unit']), specs: str(j, ['specs']));
}

/// A request for quotations (schema SERVICE_REQUESTS; web
/// `OrganizerRFQPayload` and `VendorRFQItem`). The organizer invites
/// vendors, compares their [quotations] and selects one.
class Rfq {
  const Rfq({
    required this.id,
    required this.code,
    required this.eventTitle,
    required this.organizerName,
    required this.eventDate,
    required this.service,
    required this.budget,
    required this.requirements,
    required this.state,
    this.eventId,
    this.deadline,
    this.items = const [],
    this.invitedVendorIds = const [],
    this.quotations = const [],
    this.quotationsCount = 0,
    this.quote,
    this.matchScore,
    this.matchReasons = const [],
    this.city,
    this.expectedAttendees,
    this.createdAt,
    this.organizerEmail,
    this.organizerPhone,
  });

  final String id;

  /// e.g. RFQ-2026-0042.
  final String code;
  final String? eventId;
  final String eventTitle;
  final String organizerName;

  /// SERVICE_REQUESTS.execution_date.
  final DateTime eventDate;

  /// The service category asked for.
  final String service;

  /// SERVICE_REQUESTS.estimated_budget, EGP.
  final int budget;

  /// SERVICE_REQUESTS.requirements_text.
  final String requirements;
  final RfqState state;

  /// Last day to quote.
  final DateTime? deadline;
  final List<RfqItem> items;
  final List<String> invitedVendorIds;

  /// Organizer side: the offers received (`GET /rfq/:id/quotations`).
  final List<Quotation> quotations;
  final int quotationsCount;

  /// Vendor side: this vendor's own quotation, when sent.
  final Quotation? quote;

  /// Vendor side: AI-05 match of this vendor for the request, 0..1.
  final double? matchScore;
  final List<String> matchReasons;
  final String? city;
  final int? expectedAttendees;
  final DateTime? createdAt;

  /// Vendor side: how to reach the organizer (web `organizerEmail` / `organizerPhone`).
  final String? organizerEmail;
  final String? organizerPhone;

  /// The vendor's view of the request.
  RfqStatus get status {
    if (quote != null) return quote!.offerStatus;
    return switch (state) {
      RfqState.open || RfqState.quoted => RfqStatus.newRequest,
      RfqState.awarded || RfqState.closed => RfqStatus.lost,
      RfqState.expired || RfqState.cancelled => RfqStatus.expired,
    };
  }

  /// The organizer may still pick a quotation.
  bool get canAward => state == RfqState.open || state == RfqState.quoted;

  Rfq copyWith({RfqState? state, Quotation? quote, List<Quotation>? quotations}) => Rfq(
        id: id,
        code: code,
        eventId: eventId,
        eventTitle: eventTitle,
        organizerName: organizerName,
        eventDate: eventDate,
        service: service,
        budget: budget,
        requirements: requirements,
        state: state ?? this.state,
        deadline: deadline,
        items: items,
        invitedVendorIds: invitedVendorIds,
        quotations: quotations ?? this.quotations,
        quotationsCount: quotations?.length ?? quotationsCount,
        quote: quote ?? this.quote,
        matchScore: matchScore,
        matchReasons: matchReasons,
        city: city,
        expectedAttendees: expectedAttendees,
        createdAt: createdAt,
        organizerEmail: organizerEmail,
        organizerPhone: organizerPhone,
      );

  factory Rfq.fromJson(Map<String, dynamic> j) {
    final event = obj(j, ['event']);
    final organizer = pick(j, ['organizer']);
    final quotations = objList(j, ['quotations']).map(Quotation.fromJson).toList();
    final mine = obj(j, ['myQuotation', 'quotation', 'quote']);
    final listed = strList(j, ['requirementsList']);
    return Rfq(
      id: '${j['id']}',
      code: str(j, ['rfqCode', 'code', 'id']),
      eventId: (pick(j, ['eventId']) ?? event['id'])?.toString(),
      eventTitle: event.isNotEmpty ? '${event['title'] ?? ''}' : str(j, ['eventTitle']),
      organizerName: organizer is Map
          ? '${organizer['organizationName'] ?? organizer['name'] ?? ''}'
          : str(j, ['organizerName', 'organizer']),
      eventDate: optDate(j, ['executionDate', 'eventDate']) ?? optDate(event, ['startsAt', 'startAt']) ?? DateTime.now(),
      service: str(j, ['category', 'serviceCategory', 'service']),
      budget: integer(j, ['estimatedBudget', 'budgetMax', 'estimatedBudgetMax', 'budget']),
      requirements: pick(j, ['requirementsText', 'scopeDescription', 'requirements']) != null
          ? str(j, ['requirementsText', 'scopeDescription', 'requirements'])
          : listed.join('\n'),
      state: rfqStateFromApi(j['status']),
      deadline: optDate(j, ['deadline']),
      items: objList(j, ['items']).map(RfqItem.fromJson).toList(),
      invitedVendorIds: strList(j, ['invitedVendorIds', 'invitedVendors']),
      quotations: quotations,
      quotationsCount: pick(j, ['quotationsReceivedCount', 'quotationsCount']) != null
          ? integer(j, ['quotationsReceivedCount', 'quotationsCount'])
          : quotations.length,
      quote: mine.isEmpty ? null : Quotation.fromJson(mine),
      matchScore: score01(pick(j, ['aiMatchScore', 'matchScore'])),
      matchReasons: strList(j, ['matchReasons']),
      city: optStr(j, ['eventCity', 'city']),
      expectedAttendees: pick(j, ['expectedAttendees']) == null ? null : integer(j, ['expectedAttendees']),
      createdAt: optDate(j, ['createdAt']),
      organizerEmail: organizer is Map ? optStr(Map<String, dynamic>.from(organizer), ['email']) : optStr(j, ['organizerEmail']),
      organizerPhone: organizer is Map ? optStr(Map<String, dynamic>.from(organizer), ['phone']) : optStr(j, ['organizerPhone']),
    );
  }
}

/// `GET /vendor/dashboard`: every number the website's vendor overview,
/// profile and quotations tabs show.
class VendorStats {
  const VendorStats({
    required this.newRfqs,
    required this.acceptedQuotes,
    required this.rating,
    this.activeOrders = 0,
    this.totalEarnings = 0,
    this.pendingQuotes = 0,
    this.totalQuotes = 0,
    this.pipelineValue = 0,
    this.winRatePercent = 0,
    this.deliveredProjects = 0,
    this.onTimeRate = 0,
    this.responseRate = 0,
    this.reviewsCount = 0,
  });
  final int newRfqs;
  final int acceptedQuotes;
  final double rating;
  final int activeOrders;

  /// EGP, "Total Pipeline" on the overview.
  final int totalEarnings;

  /// Quotations still under the organizer's review ("Active Quotes").
  final int pendingQuotes;
  final int totalQuotes;

  /// Sum of the quotations' proposed prices ("Pipeline Value").
  final int pipelineValue;
  final int winRatePercent;

  /// Completed service orders ("42 delivered projects").
  final int deliveredProjects;

  /// Percent of orders delivered on time ("99% On-time").
  final int onTimeRate;
  final int responseRate;
  final int reviewsCount;

  factory VendorStats.fromJson(Map<String, dynamic> j) => VendorStats(
        newRfqs: integer(j, ['newRfqs', 'incomingRfqs']),
        acceptedQuotes: integer(j, ['acceptedQuotes', 'acceptedQuotations']),
        rating: dbl(j, ['rating', 'averageRating']),
        activeOrders: integer(j, ['activeOrders', 'activeOrdersCount']),
        totalEarnings: integer(j, ['totalEarnings']),
        pendingQuotes: integer(j, ['pendingQuotes', 'activeQuotations', 'pendingQuotations']),
        totalQuotes: integer(j, ['totalQuotes', 'totalQuotations']),
        pipelineValue: integer(j, ['pipelineValue']),
        winRatePercent: integer(j, ['winRatePercent', 'winRate']),
        deliveredProjects: integer(j, ['deliveredProjects', 'completedOrdersCount', 'completedOrders']),
        onTimeRate: integer(j, ['onTimeRate', 'onTimeDeliveryRate']),
        responseRate: integer(j, ['responseRate', 'responseRatePercent']),
        reviewsCount: integer(j, ['reviewsCount', 'totalReviews']),
      );
}

/// How a service is priced (web `PricingModel`).
enum PricingModel { daily, fixed, perUnit, hourly, custom }

String pricingModelToApi(PricingModel m) => switch (m) {
      PricingModel.daily => 'daily',
      PricingModel.fixed => 'fixed',
      PricingModel.perUnit => 'per_unit',
      PricingModel.hourly => 'hourly',
      PricingModel.custom => 'custom',
    };

PricingModel pricingModelFromApi(Object? v) => switch ('$v'.toLowerCase().replaceAll('-', '_')) {
      'fixed' => PricingModel.fixed,
      'per_unit' || 'perunit' => PricingModel.perUnit,
      'hourly' => PricingModel.hourly,
      'custom' => PricingModel.custom,
      _ => PricingModel.daily,
    };

/// The curated gallery of the website's service form (`PRESET_SERVICE_IMAGES`).
class ServiceImagePreset {
  const ServiceImagePreset(this.id, this.titleEn, this.titleAr, this.url);
  final String id;
  final String titleEn;
  final String titleAr;
  final String url;
}

const serviceImagePresets = [
  ServiceImagePreset('sound_line_array', 'Concert Line-Array Audio Rig', 'منظومة صوتية احترافية للمسارح (Line Array)',
      'https://images.unsplash.com/photo-1598488035139-bdbb2231ce04?w=600&auto=format&fit=crop&q=80'),
  ServiceImagePreset('stage_lighting', 'Intelligent Beam & Wash Lighting', 'إضاءة مسرحية ذكية ومتحركة (Beam & Wash)',
      'https://images.unsplash.com/photo-1508700115892-45ecd05ae2ad?w=600&auto=format&fit=crop&q=80'),
  ServiceImagePreset('led_screens', 'UHD 4K LED Screen Wall (P2.6)', 'شاشات عرض LED داخلية فائقة الدقة (P2.6 UHD)',
      'https://images.unsplash.com/photo-1492684223066-81342ee5ff30?w=600&auto=format&fit=crop&q=80'),
  ServiceImagePreset('stage_construction', 'Aluminum Modular Stage & Truss Structure', 'بناء وتجهيز مسارح وهياكل ترَس ألومنيوم',
      'https://images.unsplash.com/photo-1464366400600-7168b8af9bc3?w=600&auto=format&fit=crop&q=80'),
  ServiceImagePreset('live_production', 'Multi-Camera Live Video Broadcast', 'بث مباشر وتصوير تلفزيوني متعدد الكاميرات',
      'https://images.unsplash.com/photo-1516450360452-9312f5e86fc7?w=600&auto=format&fit=crop&q=80'),
  ServiceImagePreset('sound_dj', 'DJ Console & Modern Audio Equipment', 'وحدة دي جي وهندسة صوت احتفالية',
      'https://images.unsplash.com/photo-1470225620780-dba8ba36b745?w=800&auto=format&fit=crop&q=80'),
  ServiceImagePreset('event_security', 'Crowd Control Barriers & Security Gates', 'بوابات وحواجز أمنية وتنظيم الحشود',
      'https://images.unsplash.com/photo-1511578314322-379afb476865?w=600&auto=format&fit=crop&q=80'),
  ServiceImagePreset('hospitality', 'VIP Hospitality & Banquet Catering', 'بوفيه وضيافة كبار الزوار والفنادق',
      'https://images.unsplash.com/photo-1555244162-803834f70033?w=600&auto=format&fit=crop&q=80'),
];

/// One line of a vendor's catalog (schema COMPANY_SERVICES; web
/// `VendorServiceItem`). `fromPrice` is the "from" price organizers see.
class VendorService {
  const VendorService({
    required this.id,
    required this.name,
    required this.fromPrice,
    required this.active,
    this.category = '',
    this.description = '',
    this.maxPrice,
    this.unitLabel,
    this.features = const [],
    this.turnaroundDays,
    this.nameAr = '',
    this.pricingModel = PricingModel.daily,
    this.imageUrl = '',
  });
  final String id;
  final String name;

  /// The Arabic title (web `titleAr`); empty means the English one.
  final String nameAr;
  final String category;
  final String description;

  /// COMPANY_SERVICES.pricing_reference (web `basePrice`).
  final int fromPrice;
  final int? maxPrice;

  /// How the price is read: per day, per event, per m² / unit, per hour, or
  /// on request.
  final PricingModel pricingModel;

  /// Free text of the old form ("per day"); the unit shown on the card comes
  /// from [pricingModel].
  final String? unitLabel;

  /// Photo of the service (a link).
  final String imageUrl;

  /// COMPANY_SERVICES.is_available. Hidden services stay in the catalog but
  /// are not offered to organizers.
  final bool active;

  /// Bullet points under the description (web `features`).
  final List<String> features;

  /// Days needed to set up (web `turnaroundDays`).
  final int? turnaroundDays;

  String title(bool arabic) => arabic && nameAr.isNotEmpty ? nameAr : name;

  VendorService copyWith({
    int? fromPrice,
    bool? active,
    String? name,
    String? nameAr,
    String? category,
    String? description,
    int? maxPrice,
    bool clearMaxPrice = false,
    PricingModel? pricingModel,
    int? turnaroundDays,
    List<String>? features,
    String? imageUrl,
  }) =>
      VendorService(
        id: id,
        name: name ?? this.name,
        nameAr: nameAr ?? this.nameAr,
        category: category ?? this.category,
        description: description ?? this.description,
        fromPrice: fromPrice ?? this.fromPrice,
        maxPrice: clearMaxPrice ? null : maxPrice ?? this.maxPrice,
        unitLabel: unitLabel,
        pricingModel: pricingModel ?? this.pricingModel,
        active: active ?? this.active,
        features: features ?? this.features,
        turnaroundDays: turnaroundDays ?? this.turnaroundDays,
        imageUrl: imageUrl ?? this.imageUrl,
      );

  factory VendorService.fromJson(Map<String, dynamic> j) {
    final service = obj(j, ['service']);
    return VendorService(
      id: '${j['id']}',
      name: service.isNotEmpty ? '${service['name'] ?? ''}' : str(j, ['title', 'name']),
      category: str(j, ['category', 'categoryName']),
      description: str(j, ['description']),
      fromPrice: integer(j, ['pricingReference', 'basePrice', 'fromPrice']),
      maxPrice: pick(j, ['maxPrice']) == null ? null : integer(j, ['maxPrice']),
      unitLabel: optStr(j, ['unitLabel']),
      active: flag(j, ['isAvailable', 'isActive', 'active'], true),
      features: strList(j, ['features']),
      turnaroundDays: pick(j, ['turnaroundDays']) == null ? null : integer(j, ['turnaroundDays']),
      nameAr: str(j, ['titleAr', 'nameAr']),
      pricingModel: pricingModelFromApi(pick(j, ['pricingModel'])),
      imageUrl: str(j, ['imageUrl', 'image']),
    );
  }
}

/// A vendor as the organizer sees it in the marketplace.
class VendorListing {
  const VendorListing({
    required this.id,
    required this.companyName,
    required this.category,
    required this.verified,
    required this.rating,
    required this.services,
    this.matchScore,
    this.city,
    this.reviewsCount = 0,
  });

  final String id;
  final String companyName;
  final String category;
  final bool verified;
  final double rating;
  final int reviewsCount;
  final String? city;

  /// Active services only.
  final List<VendorService> services;

  /// 0..1 from the AI vendor-matching service, for the selected event.
  final double? matchScore;

  int get fromPrice => services.isEmpty ? 0 : services.map((s) => s.fromPrice).reduce((a, b) => a < b ? a : b);

  String get initials {
    final parts = companyName.split(' ').where((p) => p.isNotEmpty).toList();
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  factory VendorListing.fromJson(Map<String, dynamic> j) => VendorListing(
        id: '${j['id'] ?? j['userId']}',
        companyName: str(j, ['companyName', 'name']),
        category: pick(j, ['category']) != null ? str(j, ['category']) : (strList(j, ['categories']).firstOrNull ?? ''),
        verified: flag(j, ['verified']) || apiState(pick(j, ['verificationStatus', 'kycStatus'])) == 'VERIFIED',
        rating: dbl(j, ['averageRating', 'rating']),
        reviewsCount: integer(j, ['totalReviews', 'reviewsCount']),
        city: optStr(j, ['location', 'city']),
        services: objList(j, ['services', 'companyServices']).map(VendorService.fromJson).where((s) => s.active).toList(),
        matchScore: score01(pick(j, ['matchScore', 'aiMatchScore'])),
      );
}

/// One photo of the portfolio (web `VendorCompanyProfile.gallery`).
class GalleryItem {
  const GalleryItem({required this.id, required this.title, required this.titleAr, required this.imageUrl, required this.category});
  final String id;
  final String title;
  final String titleAr;
  final String imageUrl;
  final String category;

  factory GalleryItem.fromJson(Map<String, dynamic> j) => GalleryItem(
        id: '${j['id'] ?? ''}',
        title: str(j, ['title']),
        titleAr: str(j, ['titleAr', 'title']),
        imageUrl: str(j, ['imageUrl', 'url']),
        category: str(j, ['category']),
      );
}

/// The company's public profile (web `VendorCompanyProfile`, schema
/// EXECUTION_COMPANIES). The website keeps English and Arabic text side by
/// side; [localized] picks one.
class VendorProfile {
  const VendorProfile({
    required this.name,
    this.nameAr = '',
    this.tagline = '',
    this.taglineAr = '',
    this.bio = '',
    this.bioAr = '',
    this.logoUrl = '',
    this.coverUrl = '',
    this.categories = const [],
    this.categoriesAr = const [],
    this.cities = const [],
    this.address = '',
    this.addressAr = '',
    this.phone = '',
    this.email = '',
    this.website = '',
    this.establishedYear,
    this.crNumber = '',
    this.taxNumber = '',
    this.kycSubmittedAt,
    this.kycReviewedAt,
    this.averageRating = 0,
    this.totalReviews = 0,
    this.completedOrders = 0,
    this.activeOrders = 0,
    this.totalEarnings = 0,
    this.responseRate = 0,
    this.onTimeRate = 0,
    this.isAvailable = true,
    this.gallery = const [],
  });

  final String name;
  final String nameAr;
  final String tagline;
  final String taglineAr;
  final String bio;
  final String bioAr;
  final String logoUrl;
  final String coverUrl;
  final List<String> categories;
  final List<String> categoriesAr;
  final List<String> cities;
  final String address;
  final String addressAr;
  final String phone;
  final String email;
  final String website;
  final int? establishedYear;
  final String crNumber;
  final String taxNumber;
  final DateTime? kycSubmittedAt;
  final DateTime? kycReviewedAt;
  final double averageRating;
  final int totalReviews;
  final int completedOrders;
  final int activeOrders;
  final int totalEarnings;
  final int responseRate;
  final int onTimeRate;

  /// "Available for bids": when off the company is left out of AI matching.
  final bool isAvailable;
  final List<GalleryItem> gallery;

  /// [en] in English, otherwise [ar] (falling back to the English text).
  static String localized(String lang, String en, String ar) => lang == 'ar' && ar.isNotEmpty ? ar : en;

  VendorProfile copyWith({
    String? name,
    String? nameAr,
    String? tagline,
    String? taglineAr,
    String? bio,
    String? bioAr,
    String? logoUrl,
    String? coverUrl,
    String? address,
    String? addressAr,
    String? phone,
    String? email,
    String? website,
    bool? isAvailable,
  }) =>
      VendorProfile(
        name: name ?? this.name,
        nameAr: nameAr ?? this.nameAr,
        tagline: tagline ?? this.tagline,
        taglineAr: taglineAr ?? this.taglineAr,
        bio: bio ?? this.bio,
        bioAr: bioAr ?? this.bioAr,
        logoUrl: logoUrl ?? this.logoUrl,
        coverUrl: coverUrl ?? this.coverUrl,
        categories: categories,
        categoriesAr: categoriesAr,
        cities: cities,
        address: address ?? this.address,
        addressAr: addressAr ?? this.addressAr,
        phone: phone ?? this.phone,
        email: email ?? this.email,
        website: website ?? this.website,
        establishedYear: establishedYear,
        crNumber: crNumber,
        taxNumber: taxNumber,
        kycSubmittedAt: kycSubmittedAt,
        kycReviewedAt: kycReviewedAt,
        averageRating: averageRating,
        totalReviews: totalReviews,
        completedOrders: completedOrders,
        activeOrders: activeOrders,
        totalEarnings: totalEarnings,
        responseRate: responseRate,
        onTimeRate: onTimeRate,
        isAvailable: isAvailable ?? this.isAvailable,
        gallery: gallery,
      );

  factory VendorProfile.fromJson(Map<String, dynamic> j) => VendorProfile(
        name: str(j, ['name', 'companyName']),
        nameAr: str(j, ['nameAr', 'companyNameAr']),
        tagline: str(j, ['tagline']),
        taglineAr: str(j, ['taglineAr']),
        bio: str(j, ['bio', 'description']),
        bioAr: str(j, ['bioAr']),
        logoUrl: str(j, ['logo', 'logoUrl']),
        coverUrl: str(j, ['coverImage', 'coverUrl']),
        categories: strList(j, ['categories']),
        categoriesAr: strList(j, ['categoriesAr']),
        cities: strList(j, ['cities', 'serviceAreas', 'serviceAreasJson']),
        address: str(j, ['address', 'location']),
        addressAr: str(j, ['addressAr']),
        phone: str(j, ['phone']),
        email: str(j, ['email']),
        website: str(j, ['website']),
        establishedYear: pick(j, ['establishedYear']) == null ? null : integer(j, ['establishedYear']),
        crNumber: str(j, ['crNumber', 'commercialRegisterNumber']),
        taxNumber: str(j, ['taxNumber', 'taxCardNumber']),
        kycSubmittedAt: optDate(j, ['kycSubmittedAt']),
        kycReviewedAt: optDate(j, ['kycReviewedAt']),
        averageRating: dbl(j, ['averageRating', 'rating']),
        totalReviews: integer(j, ['totalReviews', 'reviewsCount']),
        completedOrders: integer(j, ['completedOrdersCount', 'completedOrders']),
        activeOrders: integer(j, ['activeOrdersCount', 'activeOrders']),
        totalEarnings: integer(j, ['totalEarnings']),
        responseRate: integer(j, ['responseRatePercent', 'responseRate']),
        onTimeRate: integer(j, ['onTimeDeliveryRate', 'onTimeRate']),
        isAvailable: flag(j, ['isAvailable'], true),
        gallery: objList(j, ['gallery', 'portfolio']).map(GalleryItem.fromJson).toList(),
      );
}

enum PayoutSchedule { weekly, biweekly, monthly }

PayoutSchedule payoutScheduleFromApi(Object? v) => switch (apiState(v)) {
      'BIWEEKLY' || 'BI_WEEKLY' => PayoutSchedule.biweekly,
      'MONTHLY' => PayoutSchedule.monthly,
      _ => PayoutSchedule.weekly,
    };

/// Where the company is paid (web `VendorPayoutSettings`). The IBAN is
/// sensitive: the server should return it masked except to its owner.
class VendorPayoutSettings {
  const VendorPayoutSettings({
    this.bankName = '',
    this.accountHolderName = '',
    this.iban = '',
    this.swiftCode = '',
    this.instapayHandle = '',
    this.walletNumber = '',
    this.schedule = PayoutSchedule.weekly,
    this.notifyRfqs = true,
    this.notifyQuotes = true,
    this.notifyReviews = true,
  });

  final String bankName;
  final String accountHolderName;
  final String iban;
  final String swiftCode;
  final String instapayHandle;

  /// Mobile wallet (Vodafone Cash, ...), web `vodafoneCash`.
  final String walletNumber;
  final PayoutSchedule schedule;

  /// The three alert switches of the settings tab.
  final bool notifyRfqs;
  final bool notifyQuotes;
  final bool notifyReviews;

  Map<String, dynamic> toJson() => {
        'bankName': bankName,
        'accountHolderName': accountHolderName,
        'iban': iban,
        'swiftCode': swiftCode,
        'instapayHandle': instapayHandle.isEmpty ? null : instapayHandle,
        'vodafoneCash': walletNumber.isEmpty ? null : walletNumber,
        'payoutSchedule': schedule.name,
        'notifyRfqs': notifyRfqs,
        'notifyQuotes': notifyQuotes,
        'notifyReviews': notifyReviews,
      };

  factory VendorPayoutSettings.fromJson(Map<String, dynamic> j) => VendorPayoutSettings(
        bankName: str(j, ['bankName']),
        accountHolderName: str(j, ['accountHolderName']),
        iban: str(j, ['iban']),
        swiftCode: str(j, ['swiftCode']),
        instapayHandle: str(j, ['instapayHandle']),
        walletNumber: str(j, ['vodafoneCash', 'walletNumber']),
        schedule: payoutScheduleFromApi(j['payoutSchedule']),
        notifyRfqs: flag(j, ['notifyRfqs'], true),
        notifyQuotes: flag(j, ['notifyQuotes'], true),
        notifyReviews: flag(j, ['notifyReviews'], true),
      );
}
