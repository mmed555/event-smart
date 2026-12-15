import '../core/api_client.dart';
import '../core/l10n.dart';

/// Helpers for the team backend (profKarim22/event-smart-backend,
/// `docs/openapi.json`): id lookups by name, paging, and adapters that turn
/// the server's JSON into the shapes the app's models read.
///
/// The models in `lib/models/` read the web prototype's names too; the
/// adapters here only fill what the backend names differently or leaves out.

/// A feature the app has and the team backend does not (yet). Listed in
/// docs/TEAM_CONTRACT_GAPS.md under "Missing in backend".
class NotInBackend extends ApiException {
  const NotInBackend(String what) : super('Not available on the server yet: $what', code: 'NOT_IN_BACKEND', statusCode: 501);

  @override
  String toString() => S.current?.t('notInBackend') ?? message;
}

/// A name the app shows that the server does not know (a category, a venue,
/// a service). [options] are the server's names, shown to the user.
class UnknownOnServer extends ApiException {
  UnknownOnServer(this.kind, this.value, this.options)
      : super('$kind "$value" is not on the server. Choose one of: ${options.join(', ')}', code: 'UNKNOWN_ON_SERVER', statusCode: 422);
  final String kind;
  final String value;
  final List<String> options;

  @override
  String toString() =>
      S.current?.t('unknownOnServer', {'kind': S.current!.t(kind), 'value': value, 'options': options.join('، ')}) ?? message;
}

/// An id as the backend wants it (integers); the app keeps ids as strings.
Object idOf(String id) => int.tryParse(id) ?? id;

String _norm(String s) => s.trim().toLowerCase();

/// UTC ISO-8601 for request bodies: the server parses with `new Date()`.
String utc(DateTime d) => d.toUtc().toIso8601String();

/// Lists, categories, venues and services of the backend, cached for the
/// session (they change rarely).
class BackendCatalog {
  BackendCatalog(this._api);
  final ApiClient _api;

  List<Map<String, dynamic>>? _categories;
  final Map<String, List<Map<String, dynamic>>> _venues = {};
  List<Map<String, dynamic>>? _services;

  /// Every page of a paged list (`limit` at most 50 on this backend).
  static Future<List<Map<String, dynamic>>> all(ApiClient api, String path, {Map<String, dynamic>? query, int limit = 50}) async {
    final out = <Map<String, dynamic>>[];
    for (var page = 1; page <= 20; page++) {
      final res = await api.getPage(path, query: {...?query, 'page': page, 'limit': limit});
      out.addAll(res.items);
      final total = res.total;
      if (res.items.length < limit || (total != null && out.length >= total)) break;
    }
    return out;
  }

  /// `GET /categories`: `{ id, name, slug, icon }`.
  Future<List<Map<String, dynamic>>> categories() async => _categories ??= asList(await _api.get('/categories'));

  Future<Map<String, dynamic>?> _category(String name) async {
    final n = _norm(name);
    final all = await categories();
    return all.where((c) => _norm('${c['name']}') == n || _norm('${c['slug']}') == n).firstOrNull ??
        all.where((c) => n.isNotEmpty && (_norm('${c['name']}').contains(n) || n.contains(_norm('${c['name']}')))).firstOrNull;
  }

  /// The event category's id for a name the app shows (or its slug).
  Future<int> categoryId(String name) async {
    final c = await _category(name);
    if (c == null) throw UnknownOnServer('srvKindCategory', name, [for (final c in await categories()) '${c['name']}']);
    return (c['id'] as num).toInt();
  }

  /// `GET /events?category=` filters by slug.
  Future<String?> categorySlug(String name) async => (await _category(name))?['slug']?.toString();

  /// `GET /venues?city=`.
  Future<List<Map<String, dynamic>>> venues([String? city]) async =>
      _venues[city ?? ''] ??= asList(await _api.get('/venues', query: {if (city != null && city.isNotEmpty) 'city': city}));

  /// The venue's id by name (in [city] first, then anywhere). The backend has
  /// no endpoint to add a venue.
  Future<int> venueId(String name, String city) async {
    final n = _norm(name);
    final local = await venues(city);
    final everywhere = local.isEmpty ? await venues() : local;
    final hit = local.where((v) => _norm('${v['name']}') == n).firstOrNull ??
        (await venues()).where((v) => _norm('${v['name']}') == n).firstOrNull ??
        local.where((v) => n.isNotEmpty && _norm('${v['name']}').contains(n)).firstOrNull;
    if (hit == null) throw UnknownOnServer('srvKindVenue', name, [for (final v in everywhere) '${v['name']} (${v['city']})']);
    return (hit['id'] as num).toInt();
  }

  /// `GET /services`: the marketplace taxonomy `{ id, name, category: { name } }`.
  Future<List<Map<String, dynamic>>> services() async => _services ??= asList(await _api.get('/services'));

  /// The service id for a service or category name the app shows
  /// ("Catering", "Sound & Audio", ...). Matches the service name, then its
  /// category, then a word they share.
  Future<int> serviceId(String name) async {
    final n = _norm(name);
    final all = await services();
    String cat(Map<String, dynamic> s) => _norm('${(s['category'] as Map?)?['name'] ?? ''}');
    final words = n.split(RegExp(r'[^a-z؀-ۿ]+')).where((w) => w.length > 2).toList();
    final hit = all.where((s) => _norm('${s['name']}') == n).firstOrNull ??
        all.where((s) => cat(s) == n).firstOrNull ??
        all.where((s) => words.any((w) => _norm('${s['name']}').contains(w) || cat(s).contains(w))).firstOrNull;
    if (hit == null) throw UnknownOnServer('srvKindService', name, [for (final s in all) '${s['name']}']);
    return (hit['id'] as num).toInt();
  }
}

// ───────────────────────── Adapters ─────────────────────────

/// `GET /users/me`: the user with its role's row (`customer`, `organizer`
/// or `executionCompany`) flattened the way [AppUser.fromJson] reads it.
Map<String, dynamic> userJson(Map<String, dynamic> me) {
  Map<String, dynamic> m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : const {};
  final customer = m(me['customer']);
  final organizer = m(me['organizer']);
  final company = m(me['executionCompany']);
  final role = me['role'] is Map ? (me['role'] as Map)['name'] : me['role'];
  final prefs = customer['preferencesJson'];
  return {
    ...me,
    'role': role,
    if (organizer['organizationName'] != null) 'organizationName': organizer['organizationName'],
    if (company['companyName'] != null) 'companyName': company['companyName'],
    if (company['verificationStatus'] != null) 'verificationStatus': company['verificationStatus'],
    if (customer['city'] != null) 'city': customer['city'],
    if (organizer['bio'] != null) 'bio': organizer['bio'],
    if (prefs is Map) 'preferences': prefs,
  };
}

/// An event of `GET /events` / `GET /events/:id` (`ratingAverage`,
/// `minTicketPrice`, `cancellationReason`).
Map<String, dynamic> eventJson(Map<String, dynamic> e) {
  final hasTypes = e['ticketTypes'] is List || e['tiers'] is List;
  final min = e['minTicketPrice'] ?? e['price'];
  final avail = e['left'] ?? e['remaining'] ?? e['capacity'] ?? 1;
  return {
    ...e,
    if (e['ratingAverage'] != null) 'rating': e['ratingAverage'],
    if (e['rejectionReason'] != null || e['cancellationReason'] != null)
      'statusReason': e['cancellationReason'] ?? e['rejectionReason'],
    // A list item carries only the lowest price; the card shows "from".
    if (!hasTypes && min != null)
      'ticketTypes': [
        {'id': 'from', 'name': '', 'price': min, 'capacity': e['capacity'], 'availableQuantity': avail},
      ],
  };
}

/// The wizard's view of `GET /events/:id`. The backend keeps one list of
/// `schedules` (sessions); the app keeps days and an agenda. A day with one
/// schedule is a day; a day with several is a day whose sessions are the
/// agenda.
Map<String, dynamic> eventDraftJson(Map<String, dynamic> e) {
  final sessions = [
    for (final s in (e['schedules'] as List? ?? const []).whereType<Map>())
      (
        start: DateTime.tryParse('${s['startAt']}')?.toLocal(),
        end: DateTime.tryParse('${s['endAt']}')?.toLocal(),
        title: '${s['title'] ?? ''}',
      ),
  ].where((s) => s.start != null && s.end != null).toList()
    ..sort((a, b) => a.start!.compareTo(b.start!));
  final byDay = <DateTime, List<({DateTime? start, DateTime? end, String title})>>{};
  for (final s in sessions) {
    byDay.putIfAbsent(DateTime(s.start!.year, s.start!.month, s.start!.day), () => []).add(s);
  }
  final days = <Map<String, dynamic>>[];
  final agenda = <Map<String, dynamic>>[];
  for (final list in byDay.values) {
    final first = list.first;
    final last = list.reduce((a, b) => a.end!.isAfter(b.end!) ? a : b);
    days.add({'title': list.length == 1 ? first.title : '', 'startAt': first.start!.toIso8601String(), 'endAt': last.end!.toIso8601String()});
    if (list.length > 1) {
      for (final s in list) {
        agenda.add({'startAt': s.start!.toIso8601String(), 'title': s.title, 'speaker': ''});
      }
    }
  }
  return {
    ...eventJson(e),
    'schedules': days,
    'agenda': agenda,
  };
}

/// A booking of `GET /bookings/:id` with its tickets completed from
/// `GET /tickets/me`, the event's details and each ticket's QR token.
Map<String, dynamic> bookingJson(
  Map<String, dynamic> b, {
  Map<String, dynamic> event = const {},
  Map<String, Map<String, dynamic>> walletTickets = const {},
  Map<String, String> qrTokens = const {},
  String holderName = '',
}) {
  final items = (b['items'] as List? ?? const []).whereType<Map>().toList();
  final types = {for (final t in (event['ticketTypes'] as List? ?? const []).whereType<Map>()) '${t['id']}': t};
  Map? itemOf(Object? typeId) => items.where((i) => '${i['ticketTypeId']}' == '$typeId').firstOrNull;
  final status = '${b['status'] ?? ''}'.toUpperCase();
  final venue = event['venue'];
  return {
    ...b,
    'code': 'BK-${b['id']}',
    'status': status == 'EXPIRED' ? 'CANCELLED' : status,
    'event': {
      ...?(b['event'] as Map?)?.cast<String, dynamic>(),
      if (venue is Map) 'venue': venue,
    },
    'tickets': [
      for (final t in (b['tickets'] as List? ?? const []).whereType<Map>())
        {
          ...t.cast<String, dynamic>(),
          ...?walletTickets['${t['id']}'],
          'holderName': holderName,
          'ticketTypeName': walletTickets['${t['id']}']?['ticketTypeName'] ?? itemOf(t['ticketTypeId'])?['ticketTypeName'] ?? '',
          'price': walletTickets['${t['id']}']?['price'] ?? itemOf(t['ticketTypeId'])?['unitPrice'] ?? 0,
          'cancellable': types['${t['ticketTypeId']}']?['cancellable'] ?? false,
          'qrToken': qrTokens['${t['id']}'] ?? '',
        },
    ],
  };
}

/// A service order of `GET /service-orders(/:id)`.
Map<String, dynamic> serviceOrderJson(Map<String, dynamic> o) {
  final quotation = o['quotation'] is Map ? Map<String, dynamic>.from(o['quotation'] as Map) : const <String, dynamic>{};
  final rfq = o['rfq'] is Map ? Map<String, dynamic>.from(o['rfq'] as Map) : const <String, dynamic>{};
  final party = o['party'] is Map ? Map<String, dynamic>.from(o['party'] as Map) : const <String, dynamic>{};
  final contract = o['contract'] is Map ? Map<String, dynamic>.from(o['contract'] as Map) : const <String, dynamic>{};
  final partyIsVendor = '${party['role']}'.toUpperCase() == 'VENDOR';
  return {
    ...o,
    if (rfq.isNotEmpty) 'rfqId': rfq['id'],
    'service': o['rfqTitle'] ?? rfq['title'] ?? '',
    if (o['vendorName'] == null && partyIsVendor) 'vendorName': party['name'],
    if (o['organizerName'] == null && party.isNotEmpty && !partyIsVendor) 'organizerName': party['name'],
    'totalAmount': o['proposedPrice'] ?? quotation['proposedPrice'] ?? 0,
    if (quotation.isNotEmpty) 'quotationId': quotation['id'],
    if (contract['termsText'] != null || quotation['terms'] != null) 'terms': contract['termsText'] ?? quotation['terms'],
    // The order carries no company: the vendor is found by name when reviewed.
    'contract': const <String, dynamic>{},
  };
}

/// A quotation of `GET /rfq/:id/quotations` (`company: { name, verified }`,
/// `deliverables`).
Map<String, dynamic> quotationJson(Map<String, dynamic> q, {String? rfqId}) {
  final company = q['company'] is Map ? Map<String, dynamic>.from(q['company'] as Map) : const <String, dynamic>{};
  return {
    ...q,
    if (rfqId != null) 'rfqId': rfqId,
    'vendorName': company['name'] ?? company['companyName'] ?? '',
    'company': const <String, dynamic>{},
    'items': q['deliverables'] ?? q['deliverablesJson'] ?? const [],
    'vendorRating': q['ratingAverage'],
    'verifiedKyc': company['verified'] ?? true,
    'validUntil': q['validUntil'] ?? q['createdAt'],
  };
}

/// An RFQ of `GET /rfq` / `GET /rfq/:id` (`service: { name }`,
/// `quotationDeadline`, `myQuotation` for a vendor).
Map<String, dynamic> rfqJson(Map<String, dynamic> r) {
  final service = r['service'] is Map ? Map<String, dynamic>.from(r['service'] as Map) : const <String, dynamic>{};
  final mine = r['myQuotation'] is Map ? Map<String, dynamic>.from(r['myQuotation'] as Map) : null;
  return {
    ...r,
    'service': service['name'] ?? r['title'] ?? '',
    'deadline': r['quotationDeadline'],
    if (mine != null) 'myQuotation': {...mine, 'rfqId': r['id'], 'items': mine['deliverablesJson'] ?? const []},
  };
}

/// A company of `GET /companies` / `GET /companies/:id`.
Map<String, dynamic> companyJson(Map<String, dynamic> c) {
  final services = (c['services'] ?? c['catalog']) as List? ?? const [];
  return {
    ...c,
    'averageRating': c['ratingAverage'],
    'category': services.whereType<Map>().map((s) => s['categoryName']).firstOrNull ?? '',
    'services': [
      for (final s in services.whereType<Map>())
        {...s.cast<String, dynamic>(), 'title': s['serviceName'], 'category': s['categoryName'], 'isAvailable': s['isAvailable'] ?? true},
    ],
  };
}

/// A catalog item of `/companies/services` (`service: { name, category }`,
/// `pricingReference` as text).
Map<String, dynamic> companyServiceJson(Map<String, dynamic> s) {
  final service = s['service'] is Map ? Map<String, dynamic>.from(s['service'] as Map) : const <String, dynamic>{};
  final category = service['category'] is Map ? (service['category'] as Map)['name'] : null;
  return {
    ...s,
    if (category != null) 'category': category,
  };
}

/// A review of the backend (`author: { displayName }`).
Map<String, dynamic> reviewJson(Map<String, dynamic> r) {
  final author = r['author'] is Map ? Map<String, dynamic>.from(r['author'] as Map) : const <String, dynamic>{};
  return {...r, 'author': {'name': author['displayName'] ?? author['name'] ?? ''}};
}

/// A dispute of `GET /admin/disputes` (`reason`, `reporter`, `resolver`,
/// the booking or service order it is about).
Map<String, dynamic> disputeJson(Map<String, dynamic> d) {
  final reporter = d['reporter'] is Map ? Map<String, dynamic>.from(d['reporter'] as Map) : const <String, dynamic>{};
  final type = d['serviceOrderId'] != null || d['contractId'] != null ? 'RFQ' : (d['bookingId'] != null ? 'REFUND' : 'EVENT');
  return {
    ...d,
    'title': d['title'] ?? d['reason'] ?? '',
    'type': type,
    'complainant': {'name': reporter['name'] ?? '', 'email': reporter['email'] ?? '', 'role': reporter['role'] ?? ''},
    'respondent': d['respondent'] ?? const {'name': '', 'email': '', 'role': ''},
  };
}

/// `GET /admin/analytics`: grouped counts into the overview's totals.
Map<String, dynamic> adminOverviewJson(Map<String, dynamic> a) {
  int sum(Object? groups) {
    if (groups is Map) return groups.values.fold<int>(0, (s, v) => s + (v is num ? v.toInt() : 0));
    if (groups is List) return groups.whereType<Map>().fold<int>(0, (s, g) => s + ((g['count'] ?? g['_count'] ?? 0) as num).toInt());
    return 0;
  }

  int at(Object? groups, String key) {
    if (groups is Map) return ((groups[key] ?? 0) as num).toInt();
    if (groups is List) {
      final g = groups.whereType<Map>().where((g) => '${g['status'] ?? g['role'] ?? g['name']}' == key).firstOrNull;
      return ((g?['count'] ?? 0) as num).toInt();
    }
    return 0;
  }

  return {
    ...a,
    'totalUsers': sum(a['usersByRole']),
    'totalEvents': sum(a['eventsByStatus']),
    'totalBookings': sum(a['bookingsByStatus']),
    'verifiedVendors': a['verifiedCompanies'] ?? 0,
    'pendingEvents': at(a['eventsByStatus'], 'PENDING_APPROVAL'),
    'pendingKyc': a['pendingKyc'] ?? 0,
    'revenue': a['grossRevenue'] ?? 0,
    'issuedTickets': a['ticketsSold'] ?? 0,
    'publishedEvents': at(a['eventsByStatus'], 'PUBLISHED'),
    'completedEvents': at(a['eventsByStatus'], 'COMPLETED'),
    'activeRfqs': at(a['rfqsByStatus'], 'OPEN'),
  };
}

/// `GET /vendor/dashboard`.
Map<String, dynamic> vendorStatsJson(Map<String, dynamic> d) {
  final quotes = d['quotationsByStatus'] is Map ? Map<String, dynamic>.from(d['quotationsByStatus'] as Map) : const <String, dynamic>{};
  final orders = d['serviceOrdersByStatus'] is Map ? Map<String, dynamic>.from(d['serviceOrdersByStatus'] as Map) : const <String, dynamic>{};
  int n(Object? v) => v is num ? v.toInt() : 0;
  final winRate = d['winRate'];
  return {
    ...d,
    'newRfqs': d['matchingOpenRfqs'] ?? 0,
    'acceptedQuotes': n(quotes['ACCEPTED']),
    'pendingQuotes': n(quotes['PENDING']),
    'totalQuotes': quotes.values.fold<int>(0, (s, v) => s + n(v)),
    'rating': d['ratingAverage'] ?? 0,
    'totalEarnings': d['completedRevenue'] ?? 0,
    'deliveredProjects': n(orders['COMPLETED']),
    // `winRate` is 0..1 or a percent.
    'winRatePercent': winRate is num ? (winRate <= 1 ? (winRate * 100).round() : winRate.round()) : 0,
  };
}
