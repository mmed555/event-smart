import 'json.dart';
import 'review.dart';
import 'vendor.dart';

/// Lifecycle of a service order (schema SERVICE_ORDERS.status, one order per
/// CONTRACTS row, one contract per accepted quotation):
///
///   PENDING --vendor accepts--> ACCEPTED --vendor starts--> IN_PROGRESS --vendor completes--> COMPLETED
///   PENDING / ACCEPTED --organizer cancels--> CANCELLED
///
/// Every move is `PATCH /service-orders/:id/status`. The server enforces the
/// transitions; the app only shows the actions that the current status allows.
enum ServiceOrderStatus { pending, accepted, inProgress, completed, cancelled }

const _apiNames = {
  ServiceOrderStatus.pending: 'PENDING',
  ServiceOrderStatus.accepted: 'ACCEPTED',
  ServiceOrderStatus.inProgress: 'IN_PROGRESS',
  ServiceOrderStatus.completed: 'COMPLETED',
  ServiceOrderStatus.cancelled: 'CANCELLED',
};

String serviceOrderStatusToApi(ServiceOrderStatus s) => _apiNames[s]!;

/// The web organizer view calls a fresh order CONFIRMED (the contract is
/// signed, the vendor has not accepted yet): read as PENDING.
ServiceOrderStatus serviceOrderStatusFromApi(Object? v) {
  final name = apiState(v);
  if (name == 'CONFIRMED') return ServiceOrderStatus.pending;
  return _apiNames.entries
      .firstWhere((e) => e.value == name, orElse: () => const MapEntry(ServiceOrderStatus.pending, ''))
      .key;
}

extension ServiceOrderStatusX on ServiceOrderStatus {
  /// CANCELLED and COMPLETED are final.
  bool get isClosed => this == ServiceOrderStatus.completed || this == ServiceOrderStatus.cancelled;

  /// Still being worked on (shown as "active" in lists).
  bool get isActive => !isClosed;

  // What each side may do from this status (mirrors the server rules).
  bool get vendorCanAccept => this == ServiceOrderStatus.pending;
  bool get vendorCanStart => this == ServiceOrderStatus.accepted;
  bool get vendorCanComplete => this == ServiceOrderStatus.inProgress;
  bool get organizerCanCancel => this == ServiceOrderStatus.pending || this == ServiceOrderStatus.accepted;
}

/// One step of the work (web `OrderMilestone`).
class OrderMilestone {
  const OrderMilestone({required this.id, required this.title, required this.completed, this.titleAr, this.dueDate, this.completedAt});
  final String id;
  final String title;
  final String? titleAr;
  final bool completed;
  final DateTime? dueDate;
  final DateTime? completedAt;

  factory OrderMilestone.fromJson(Map<String, dynamic> j) => OrderMilestone(
        id: '${j['id']}',
        title: str(j, ['title']),
        titleAr: optStr(j, ['titleAr']),
        completed: flag(j, ['isCompleted', 'completed']),
        dueDate: optDate(j, ['dueDate']),
        completedAt: optDate(j, ['completedAt']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        if (titleAr != null) 'titleAr': titleAr,
        'isCompleted': completed,
        if (dueDate != null) 'dueDate': dueDate!.toIso8601String(),
        if (completedAt != null) 'completedAt': completedAt!.toIso8601String(),
      };
}

/// One entry of the order's timeline.
class ServiceOrderEvent {
  const ServiceOrderEvent({required this.status, required this.at, this.note});
  final ServiceOrderStatus status;
  final DateTime at;

  /// Cancel reason.
  final String? note;

  factory ServiceOrderEvent.fromJson(Map<String, dynamic> j) => ServiceOrderEvent(
        status: serviceOrderStatusFromApi(j['status']),
        at: date(j, ['at', 'timestamp']),
        note: optStr(j, ['note', 'reason']),
      );

  Map<String, dynamic> toJson() => {'status': serviceOrderStatusToApi(status), 'at': at.toIso8601String(), if (note != null) 'note': note};
}

class ServiceOrder {
  const ServiceOrder({
    required this.id,
    required this.code,
    required this.quotationId,
    required this.rfqId,
    required this.rfqCode,
    required this.eventId,
    required this.eventTitle,
    required this.eventDate,
    required this.service,
    required this.organizerName,
    required this.vendorId,
    required this.vendorName,
    required this.items,
    required this.total,
    required this.terms,
    required this.status,
    required this.createdAt,
    required this.history,
    this.review,
    this.milestones = const [],
    this.progressPercent = 0,
    this.paidAmount = 0,
  });

  final String id;

  /// SERVICE_ORDERS.order_number, e.g. SO-2026-089.
  final String code;

  /// The accepted quotation (schema: CONTRACTS.quotation_id, unique).
  final String quotationId;
  final String rfqId;
  final String rfqCode;
  final String eventId;
  final String eventTitle;
  final DateTime eventDate;
  final String service;
  final String organizerName;
  final String vendorId;
  final String vendorName;

  /// Copied from the accepted quote; the total is the server's.
  final List<QuoteItem> items;

  /// Contract value, EGP (web `contractValue` / `totalAmount`).
  final int total;

  /// CONTRACTS.terms_text.
  final String terms;

  /// Work plan, oldest first, and how far it is (web milestones).
  final List<OrderMilestone> milestones;
  final int progressPercent;

  /// Paid so far, EGP (web `paidAmount`).
  final int paidAmount;

  final ServiceOrderStatus status;
  final DateTime createdAt;

  /// Oldest first; the last entry is the current status.
  final List<ServiceOrderEvent> history;

  /// The organizer's review of the vendor for this order, once given.
  final Review? review;

  /// The organizer may rate the vendor once the order is COMPLETED (the
  /// server checks it again).
  bool get canReviewVendor => status == ServiceOrderStatus.completed && review == null;

  /// Reason given by the organizer for a cancellation.
  String? get closeReason => status == ServiceOrderStatus.cancelled
      ? history.lastWhere((h) => h.status == status, orElse: () => ServiceOrderEvent(status: status, at: createdAt)).note
      : null;

  DateTime? reachedAt(ServiceOrderStatus s) {
    for (final h in history.reversed) {
      if (h.status == s) return h.at;
    }
    return null;
  }

  ServiceOrder withStatus(ServiceOrderStatus next, {String? note, DateTime? at}) => ServiceOrder(
        id: id,
        code: code,
        quotationId: quotationId,
        rfqId: rfqId,
        rfqCode: rfqCode,
        eventId: eventId,
        eventTitle: eventTitle,
        eventDate: eventDate,
        service: service,
        organizerName: organizerName,
        vendorId: vendorId,
        vendorName: vendorName,
        items: items,
        total: total,
        terms: terms,
        status: next,
        createdAt: createdAt,
        history: [...history, ServiceOrderEvent(status: next, at: at ?? DateTime.now(), note: note)],
        review: review,
        milestones: milestones,
        progressPercent: next == ServiceOrderStatus.completed ? 100 : progressPercent,
        paidAmount: paidAmount,
      );

  ServiceOrder withReview(Review r) => ServiceOrder(
        id: id,
        code: code,
        quotationId: quotationId,
        rfqId: rfqId,
        rfqCode: rfqCode,
        eventId: eventId,
        eventTitle: eventTitle,
        eventDate: eventDate,
        service: service,
        organizerName: organizerName,
        vendorId: vendorId,
        vendorName: vendorName,
        items: items,
        total: total,
        terms: terms,
        status: status,
        createdAt: createdAt,
        history: history,
        review: r,
        milestones: milestones,
        progressPercent: progressPercent,
        paidAmount: paidAmount,
      );

  factory ServiceOrder.fromJson(Map<String, dynamic> j) {
    final status = serviceOrderStatusFromApi(j['status']);
    final created = date(j, ['createdAt', 'startDate']);
    final history = objList(j, ['history']).map(ServiceOrderEvent.fromJson).toList();
    final event = obj(j, ['event']);
    final vendor = obj(j, ['company', 'vendor']);
    final contract = obj(j, ['contract']);
    final quotation = obj(contract.isEmpty ? j : contract, ['quotation']);
    final items = objList(quotation.isEmpty ? j : quotation, ['items', 'deliverables', 'deliverablesJson']).map(QuoteItem.fromJson).toList();
    return ServiceOrder(
      id: '${j['id']}',
      code: str(j, ['orderNumber', 'orderCode', 'code', 'id']),
      quotationId: '${pick(j, ['quotationId']) ?? contract['quotationId'] ?? quotation['id'] ?? ''}',
      rfqId: '${pick(j, ['rfqId', 'requestId']) ?? quotation['requestId'] ?? ''}',
      rfqCode: str(j, ['rfqCode', 'rfqId']),
      eventId: '${pick(j, ['eventId']) ?? event['id'] ?? ''}',
      eventTitle: event.isNotEmpty ? '${event['title'] ?? ''}' : str(j, ['eventTitle']),
      eventDate: optDate(j, ['eventDate']) ?? optDate(event, ['startsAt', 'startAt']) ?? created,
      service: str(j, ['category', 'service']),
      organizerName: str(j, ['organizerName', 'organizer']),
      vendorId: '${pick(j, ['vendorId', 'companyId']) ?? vendor['id'] ?? ''}',
      vendorName: vendor.isNotEmpty ? '${vendor['companyName'] ?? vendor['name'] ?? ''}' : str(j, ['vendorName']),
      items: items,
      total: integer(j, ['totalAmount', 'contractValue', 'total'], integer(quotation, ['proposedPrice'])),
      terms: pick(j, ['terms', 'termsText']) != null ? str(j, ['terms', 'termsText']) : str(contract, ['termsText', 'terms']),
      status: status,
      createdAt: created,
      // A server that sends no history still gets a one-line timeline.
      history: history.isEmpty ? [ServiceOrderEvent(status: status, at: created)] : history,
      review: j['review'] is Map ? Review.fromJson(Map<String, dynamic>.from(j['review'] as Map)) : null,
      milestones: objList(j, ['milestones']).map(OrderMilestone.fromJson).toList(),
      progressPercent: integer(j, ['progressPercent'], status == ServiceOrderStatus.completed ? 100 : 0),
      paidAmount: integer(j, ['paidAmount']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'orderNumber': code,
        'quotationId': quotationId,
        'rfqId': rfqId,
        'rfqCode': rfqCode,
        'eventId': eventId,
        'eventTitle': eventTitle,
        'eventDate': eventDate.toIso8601String(),
        'category': service,
        'organizerName': organizerName,
        'vendorId': vendorId,
        'vendorName': vendorName,
        'items': items.map((i) => i.toJson()).toList(),
        'totalAmount': total,
        'terms': terms,
        'status': serviceOrderStatusToApi(status),
        'createdAt': createdAt.toIso8601String(),
        'history': history.map((h) => h.toJson()).toList(),
        if (review != null) 'review': review!.toJson(),
        'milestones': milestones.map((m) => m.toJson()).toList(),
        'progressPercent': progressPercent,
        'paidAmount': paidAmount,
      };
}
