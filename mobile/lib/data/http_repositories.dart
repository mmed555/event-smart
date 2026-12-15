import 'dart:async';

import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../core/api_client.dart';
import '../core/config.dart';
import '../core/token_storage.dart';
import '../models/admin.dart';
import '../models/ai.dart';
import '../models/booking.dart';
import '../models/checkin.dart';
import '../models/event.dart';
import '../models/event_draft.dart';
import '../models/governance.dart';
import '../models/notification.dart';
import '../models/organizer.dart';
import '../models/platform.dart';
import '../models/review.dart';
import '../models/service_order.dart';
import '../models/user.dart';
import '../models/vendor.dart';
import 'backend.dart';
import 'repositories.dart';

/// Real implementations against the team backend
/// (profKarim22/event-smart-backend). `docs/openapi.json` there is the
/// contract: paths, methods and request bodies here follow it field by field
/// (most bodies are `.strict()` on the server, so an extra field is a 400).
/// Paths are relative to `/api/v1`.
///
/// What the backend does not have is listed in docs/TEAM_CONTRACT_GAPS.md
/// under "Missing in backend". In this file such a call either stays on the
/// mock implementation (app-side data with no server entity behind it:
/// marked `MOCK`) or throws [NotInBackend] (an action on server data that no
/// endpoint performs: marked `MISSING`).

String _role(UserRole role) => roleToString(role).toUpperCase();

class HttpAuthRepository implements AuthRepository {
  HttpAuthRepository(this._api);
  final ApiClient _api;

  /// `{ accessToken, refreshToken, user: { id, email, name, role } }`.
  @override
  Future<AuthSession> signIn(String email, String password) async {
    final body = asMap(await _api.post('/auth/login', {'email': email, 'password': password}));
    return AuthSession.fromJson({...body, 'user': userJson(asMap(body['user']))});
  }

  @override
  Future<void> requestPasswordReset(String email) => _api.post('/auth/forgot-password', {'email': email});

  /// MISSING: the backend has no "resend verification" endpoint.
  @override
  Future<void> resendVerification(String email) => Future.error(const NotInBackend('POST /auth/resend-verification'));

  /// `{ token }`: the token from the email (the backend does not use the address).
  @override
  Future<void> verifyEmail({required String email, required String code}) => _api.post('/auth/verify-email', {'token': code.trim()});

  @override
  Future<void> resetPassword({required String email, required String code, required String newPassword}) =>
      _api.post('/auth/reset-password', {'token': code.trim(), 'newPassword': newPassword});

  /// `{ email, password, name, role }`. The backend answers with a message
  /// only: the account must verify its email before signing in, so there is
  /// no session (null). The organization name is not part of the body.
  @override
  Future<AuthSession?> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? organizationName,
  }) async {
    await _api.post('/auth/register', {'email': email, 'password': password, 'name': name, 'role': _role(role)});
    return null;
  }
}

class HttpAccountRepository implements AccountRepository {
  HttpAccountRepository(this._api, this._tokens);
  final ApiClient _api;
  final TokenStorage _tokens;

  @override
  Future<AppUser> me() async => AppUser.fromJson(userJson(asMap(await _api.get('/users/me'))));

  /// `PATCH /users/me` takes the role's own fields only: `organizationName`
  /// and `bio` (organizer), `companyName` (vendor), `city` and
  /// `preferencesJson` (attendee), and `phone` for everyone. Job title,
  /// company and country have no column (Missing in backend).
  @override
  Future<AppUser> updateProfile({required String name, String? organizationName, AttendeePreferences? preferences, ProfileDetails? details}) async {
    final current = userJson(asMap(await _api.get('/users/me')));
    final role = roleFromString('${current['role']}');
    final d = details?.cleaned();
    await _api.patch('/users/me', {
      'name': name,
      if (d != null) 'phone': d.phone,
      if (role == UserRole.attendee && preferences != null) 'preferencesJson': preferences.toJson(),
      if (role == UserRole.attendee && d != null) 'city': d.city,
      if (role == UserRole.organizer && organizationName != null && organizationName.trim().length >= 2) 'organizationName': organizationName.trim(),
      if (role == UserRole.organizer && d != null) 'bio': d.bio,
      if (role == UserRole.vendor && organizationName != null && organizationName.trim().length >= 2) 'companyName': organizationName.trim(),
    });
    return me();
  }

  /// MISSING: no photo column or upload endpoint.
  @override
  Future<AppUser> uploadAvatar({required String filePath, required String fileName}) => Future.error(const NotInBackend('POST /users/me/avatar'));

  @override
  Future<AppUser> removeAvatar() => Future.error(const NotInBackend('DELETE /users/me/avatar'));

  @override
  Future<NotificationPreferences> notificationPreferences() async => NotificationPreferences.fromJson(asMap(await _api.get('/users/me/notification-preferences')));

  @override
  Future<NotificationPreferences> updateNotificationPreferences(NotificationPreferences next) async =>
      NotificationPreferences.fromJson(asMap(await _api.patch('/users/me/notification-preferences', next.toJson())));

  /// `POST /users/me/password`: the old refresh tokens are revoked and a new
  /// pair comes back.
  @override
  Future<void> changePassword({required String current, required String next}) async {
    final body = asMap(await _api.post('/users/me/password', {'currentPassword': current, 'newPassword': next}));
    final token = body['accessToken'];
    if (token != null) await _tokens.saveTokens('$token', body['refreshToken']?.toString());
  }
}

class HttpEventRepository implements EventRepository {
  HttpEventRepository(this._api, this._catalog);
  final ApiClient _api;
  final BackendCatalog _catalog;

  /// `GET /events?q&category(slug)&city&dateFrom&dateTo`. `date` is the web's
  /// `weekend` / `month`, turned into a date range.
  @override
  Future<List<EventItem>> listEvents({String? query, String? category, String? city, String? date}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final (DateTime? from, DateTime? to) = switch (date) {
      'weekend' => () {
          // Friday and Saturday, the Egyptian weekend.
          final friday = today.add(Duration(days: (DateTime.friday - today.weekday) % 7));
          return (friday, friday.add(const Duration(days: 2)));
        }(),
      'month' => (today, DateTime(now.year, now.month + 1, 1)),
      _ => (null, null),
    };
    final slug = category == null ? null : await _catalog.categorySlug(category);
    if (category != null && slug == null) return const [];
    final items = await BackendCatalog.all(_api, '/events', query: {
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      if (slug != null) 'category': slug,
      if (city != null) 'city': city,
      if (from != null) 'dateFrom': utc(from),
      if (to != null) 'dateTo': utc(to),
    });
    return items.map((e) => EventItem.fromJson(eventJson(e))).toList();
  }

  /// `GET /favorites`: the saved events.
  @override
  Future<Set<String>> favorites() async =>
      {for (final e in await BackendCatalog.all(_api, '/favorites')) '${e['eventId'] ?? (e['event'] is Map ? (e['event'] as Map)['id'] : null) ?? e['id']}'};

  @override
  Future<void> setFavorite(String eventId, bool saved) => saved ? _api.post('/events/$eventId/favorite') : _api.delete('/events/$eventId/favorite');

  /// `GET /ai/recommendations`: `{ events: [... score, reasons] }`.
  @override
  Future<List<EventItem>> recommended() async {
    final body = await _api.get('/ai/recommendations', query: {'limit': 10});
    final list = body is Map && body['events'] is List ? asList(body['events']) : asList(body);
    return list.map((e) => EventItem.fromJson({...eventJson(e), 'matchScore': e['score']})).toList();
  }

  @override
  Future<EventItem> getEvent(String id) async => EventItem.fromJson(eventJson(asMap(await _api.get('/events/$id'))));

  /// `POST /events/:id/waiting-list` takes no body (one list per event) and
  /// answers `{ joined, entry }` without a position.
  @override
  Future<int> joinWaitingList(String eventId, String ticketTypeId) async {
    final body = asMap(await _api.post('/events/$eventId/waiting-list'));
    return ((body['position'] ?? (body['entry'] is Map ? (body['entry'] as Map)['position'] : null) ?? 0) as num).toInt();
  }
}

class HttpBookingRepository implements BookingRepository {
  HttpBookingRepository(this._api);
  final ApiClient _api;

  /// `{ eventId, items: [{ ticketTypeId, quantity }] }` (integers).
  @override
  Future<Booking> createBooking(String eventId, Map<String, int> quantities) async {
    final body = await _api.post('/bookings', {
      'eventId': idOf(eventId),
      'items': [
        for (final e in quantities.entries)
          if (e.value > 0) {'ticketTypeId': idOf(e.key), 'quantity': e.value},
      ],
    });
    return Booking.fromJson(bookingJson(asMap(body)));
  }

  /// `POST /bookings/:id/pay` with `{ method: MOCK }`; holder names are not
  /// part of the backend (Missing in backend). The QR tokens come from
  /// `GET /tickets/:id/qr`.
  @override
  Future<Booking> pay(String bookingId, List<String> holderNames) async {
    await _api.post('/bookings/$bookingId/pay', {'method': 'MOCK'});
    return _full(bookingId);
  }

  Future<Map<String, String>> _qr(Iterable<Map> tickets) async {
    final out = <String, String>{};
    await Future.wait([
      for (final t in tickets)
        if ('${t['status']}'.toUpperCase() == 'CONFIRMED')
          _api.get('/tickets/${t['id']}/qr').then((b) => out['${t['id']}'] = '${asMap(b)['token'] ?? ''}').catchError((_) => ''),
    ]);
    return out;
  }

  Future<Map<String, dynamic>> _event(Object? id) async {
    try {
      return asMap(await _api.get('/events/$id'));
    } catch (_) {
      return const {};
    }
  }

  Future<String> _myName() async {
    try {
      return '${asMap(await _api.get('/users/me'))['name'] ?? ''}';
    } catch (_) {
      return '';
    }
  }

  Future<Booking> _full(String bookingId) async {
    final b = asMap(await _api.get('/bookings/$bookingId'));
    final tickets = (b['tickets'] as List? ?? const []).whereType<Map>();
    final results = await Future.wait([_event(b['eventId']), _qr(tickets), _myName()]);
    return Booking.fromJson(bookingJson(b,
        event: results[0] as Map<String, dynamic>, qrTokens: results[1] as Map<String, String>, holderName: results[2] as String));
  }

  /// The wallet: `GET /bookings` (status, total, event) and `GET /tickets/me`
  /// (one row per ticket with its type and price), joined by booking; each
  /// confirmed ticket's QR token from `GET /tickets/:id/qr`.
  @override
  Future<List<Booking>> myBookings() async {
    final results = await Future.wait([
      BackendCatalog.all(_api, '/bookings'),
      BackendCatalog.all(_api, '/tickets/me'),
      _myName(),
    ]);
    final bookings = results[0] as List<Map<String, dynamic>>;
    final wallet = results[1] as List<Map<String, dynamic>>;
    final name = results[2] as String;
    final ticketsByBooking = <String, List<Map<String, dynamic>>>{};
    for (final t in wallet) {
      ticketsByBooking.putIfAbsent('${t['bookingId']}', () => []).add(t);
    }
    final eventIds = {for (final b in bookings) '${b['eventId']}'};
    final events = <String, Map<String, dynamic>>{};
    await Future.wait([for (final id in eventIds) _event(id).then((e) => events[id] = e)]);
    final qr = await _qr(wallet);
    return [
      for (final b in bookings)
        Booking.fromJson(bookingJson(
          {...b, 'tickets': ticketsByBooking['${b['id']}'] ?? const []},
          event: events['${b['eventId']}'] ?? const {},
          walletTickets: {for (final t in ticketsByBooking['${b['id']}'] ?? const <Map<String, dynamic>>[]) '${t['id']}': t},
          qrTokens: qr,
          holderName: name,
        )),
    ];
  }

  @override
  Future<void> cancelBooking(String bookingId) => _api.post('/bookings/$bookingId/cancel');
}

/// The server puts each signed-in socket in the user's own room
/// (`user:<id>`); an organizer joins an event's room with `join_event`.
io.Socket _socket(String? token) => io.io(
      AppConfig.socketUrl,
      io.OptionBuilder().setTransports(['websocket', 'polling']).setAuth({'token': token}).disableAutoConnect().build(),
    );

class HttpOrganizerRepository implements OrganizerRepository {
  HttpOrganizerRepository(this._api, this._tokens, this._catalog, this._mock);
  final ApiClient _api;
  final TokenStorage _tokens;
  final BackendCatalog _catalog;
  final OrganizerRepository _mock;

  /// `GET /organizer/events`: the organizer's events in every status.
  @override
  Future<List<OrganizerEvent>> myEvents() async =>
      (await BackendCatalog.all(_api, '/organizer/events')).map((e) => OrganizerEvent.fromJson(eventJson(e))).toList();

  @override
  Future<void> submitForApproval(String eventId) => _api.post('/events/$eventId/submit');

  @override
  Future<void> publish(String eventId) => _api.post('/events/$eventId/publish');

  /// `POST /events/:id/cancel` with `{ reason }` (DRAFT to ACTIVE): tickets
  /// are refunded, holders and hired vendors notified by the server.
  @override
  Future<void> cancelEvent(String eventId, {required String reason}) => _api.post('/events/$eventId/cancel', {'reason': reason.trim()});

  @override
  Future<EventDraft> eventDraft(String eventId) async => EventDraft.fromJson(eventDraftJson(asMap(await _api.get('/events/$eventId'))));

  /// The event's own fields (`POST /events`, `PATCH /events/:id`). Category
  /// and venue go by id, found by the names the wizard shows.
  Future<Map<String, dynamic>> _eventBody(EventDraft d) async => {
        'title': d.title.trim(),
        'description': d.description.trim(),
        'categoryId': await _catalog.categoryId(d.category),
        'venueId': d.format == 'ONLINE' ? null : await _catalog.venueId(d.venue, d.city),
        'format': d.format,
        'coverImagePath': d.coverImage.trim().isEmpty ? null : d.coverImage.trim(),
        'capacity': d.capacity,
        'startAt': utc(d.startsAt),
        'endAt': utc(d.endsAt),
      };

  /// The backend's `schedules` for the wizard's days and agenda: a day
  /// without sessions is one schedule; a day with sessions gives one
  /// schedule per session, each ending when the next one starts.
  static List<Map<String, dynamic>> schedulesFor(EventDraft d) {
    DateTime at(ScheduleSlot s, int m) => DateTime(s.date.year, s.date.month, s.date.day, m ~/ 60, m % 60);
    String titled(String t, String fallback) => t.trim().length >= 3 ? t.trim() : fallback;
    final out = <Map<String, dynamic>>[];
    for (var i = 0; i < d.schedule.length; i++) {
      final day = d.schedule[i];
      final dayTitle = titled(day.title, titled(d.title, 'Day ${i + 1}'));
      final sessions = d.agenda.where((a) => a.day.clamp(0, d.schedule.length - 1) == i).toList()..sort((a, b) => a.minutes.compareTo(b.minutes));
      if (sessions.isEmpty) {
        out.add({'title': dayTitle, 'startAt': utc(at(day, day.startMinutes)), 'endAt': utc(at(day, day.endMinutes))});
        continue;
      }
      for (var k = 0; k < sessions.length; k++) {
        final start = at(day, sessions[k].minutes);
        var end = k + 1 < sessions.length ? at(day, sessions[k + 1].minutes) : at(day, day.endMinutes);
        if (!end.isAfter(start)) end = start.add(const Duration(hours: 1));
        out.add({'title': titled(sessions[k].title, dayTitle), 'startAt': utc(start), 'endAt': utc(end)});
      }
    }
    return out;
  }

  /// Brings the event's schedules, ticket types, speakers and sponsors on the
  /// server in line with [d], through their own endpoints. [current] is the
  /// event as the server has it (`GET /events/:id`).
  Future<void> _syncContent(String id, EventDraft d, Map<String, dynamic> current) async {
    List<Map<String, dynamic>> list(String key) => asList(current[key]);

    // Schedules: matched by position.
    final wanted = schedulesFor(d);
    final have = list('schedules');
    for (var i = 0; i < wanted.length; i++) {
      if (i < have.length) {
        await _api.patch('/events/$id/schedules/${have[i]['id']}', wanted[i]);
      } else {
        await _api.post('/events/$id/schedules', wanted[i]);
      }
    }
    for (final extra in have.skip(wanted.length)) {
      await _api.delete('/events/$id/schedules/${extra['id']}');
    }

    // Ticket types: matched by id.
    final types = list('ticketTypes');
    final keep = {for (final t in d.tickets) if (t.id != null) t.id};
    for (final old in types.where((t) => !keep.contains('${t['id']}'))) {
      await _api.delete('/events/$id/ticket-types/${old['id']}');
    }
    for (final t in d.tickets) {
      final body = {'name': t.name.trim(), 'price': t.price, 'capacity': t.capacity, 'cancellable': t.cancellable};
      if (t.id != null && types.any((x) => '${x['id']}' == t.id)) {
        await _api.patch('/events/$id/ticket-types/${t.id}', body);
      } else {
        await _api.post('/events/$id/ticket-types', body);
      }
    }

    // Speakers: the organizer's speaker profiles, linked by id; matched by name.
    String key(Object? n) => '${n ?? ''}'.trim().toLowerCase();
    final linked = list('speakers');
    final wantedSpeakers = {for (final s in d.speakers) if (s.name.trim().isNotEmpty) key(s.name): s};
    for (final s in linked.where((s) => !wantedSpeakers.containsKey(key(s['name'])))) {
      await _api.delete('/events/$id/speakers/${s['id']}');
    }
    List<Map<String, dynamic>>? mine;
    for (final s in wantedSpeakers.values) {
      final bio = s.bio.trim().isEmpty ? null : s.bio.trim();
      final already = linked.where((x) => key(x['name']) == key(s.name)).firstOrNull;
      if (already != null) {
        if ('${already['bio'] ?? ''}'.trim() != (bio ?? '')) await _api.patch('/speakers/${already['id']}', {'bio': bio});
        continue;
      }
      mine ??= asList(await _api.get('/organizer/speakers'));
      final profile = mine.where((x) => key(x['name']) == key(s.name)).firstOrNull ??
          asMap(await _api.post('/speakers', {'name': s.name.trim(), if (bio != null) 'bio': bio}));
      await _api.post('/events/$id/speakers', {'speakerId': profile['id']});
    }

    // Sponsors: matched by name.
    final sponsors = list('sponsors');
    final wantedSponsors = {for (final n in d.sponsors) if (n.trim().isNotEmpty) key(n): n.trim()};
    for (final s in sponsors.where((s) => !wantedSponsors.containsKey(key(s['name'])))) {
      await _api.delete('/events/$id/sponsors/${s['id']}');
    }
    for (final entry in wantedSponsors.entries) {
      if (sponsors.any((s) => key(s['name']) == entry.key)) continue;
      await _api.post('/events/$id/sponsors', {'name': entry.value});
    }
  }

  /// `PATCH /events/:id` (DRAFT and REJECTED only on this backend), then the
  /// sub-resources, then `POST /events/:id/submit` when [submit].
  @override
  Future<OrganizerEvent> updateEvent(String eventId, EventDraft draft, {bool submit = false}) async {
    final current = asMap(await _api.get('/events/$eventId'));
    final saved = asMap(await _api.patch('/events/$eventId', await _eventBody(draft)));
    await _syncContent(eventId, draft, current);
    final event = OrganizerEvent.fromJson(eventJson(saved));
    if (!submit) return event;
    await submitForApproval(eventId);
    return event.copyWith(status: 'PENDING_APPROVAL');
  }

  /// `POST /events` (DRAFT), then `POST /events/:id/schedules`,
  /// `/ticket-types`, `/speakers` and `/sponsors`, then `/submit`.
  @override
  Future<OrganizerEvent> createEvent(EventDraft draft, {required bool submit}) async {
    final created = asMap(await _api.post('/events', await _eventBody(draft)));
    final id = '${created['id']}';
    await _syncContent(id, draft, created);
    final event = OrganizerEvent.fromJson(eventJson(created));
    if (!submit) return event;
    await submitForApproval(id);
    return event.copyWith(status: 'PENDING_APPROVAL');
  }

  /// `GET /companies?search&categoryId` (verified companies). The backend
  /// has no AI ranking on this list (`GET /rfq/:id/vendor-matches` ranks
  /// for an RFQ).
  @override
  Future<List<VendorListing>> marketplace({String? query, String? category, String? eventId}) async {
    int? serviceCategoryId;
    if (category != null && category.isNotEmpty) {
      final services = await _catalog.services();
      final hit = services.where((s) => '${(s['category'] as Map?)?['name'] ?? ''}'.toLowerCase() == category.toLowerCase()).firstOrNull;
      serviceCategoryId = (hit?['categoryId'] ?? (hit?['category'] as Map?)?['id']) as int?;
    }
    final items = await BackendCatalog.all(_api, '/companies', query: {
      if (query != null && query.trim().isNotEmpty) 'search': query.trim(),
      if (serviceCategoryId != null) 'categoryId': serviceCategoryId,
    });
    return items.map((c) => VendorListing.fromJson(companyJson(c))).toList();
  }

  /// `POST /rfq`: `{ eventId, serviceId, title, requirementsText,
  /// estimatedBudget, executionDate, quotationDeadline }`. The backend sends
  /// it to every verified vendor offering the service; invited vendors and
  /// line items are not part of it (Missing in backend).
  @override
  Future<Rfq> sendRfq({
    required List<String> vendorIds,
    required String eventId,
    required String service,
    required int budget,
    required String requirements,
    DateTime? deadline,
    List<RfqItem> items = const [],
  }) async {
    final event = asMap(await _api.get('/events/$eventId'));
    final execution = DateTime.tryParse('${event['startAt']}') ?? DateTime.now().add(const Duration(days: 14));
    final text = [
      requirements.trim(),
      for (final i in items) '- ${i.name} x${i.quantity} ${i.unit}${i.specs.isEmpty ? '' : ' (${i.specs})'}',
    ].where((l) => l.isNotEmpty).join('\n');
    final body = asMap(await _api.post('/rfq', {
      'eventId': idOf(eventId),
      'serviceId': await _catalog.serviceId(service),
      'title': '$service — ${event['title'] ?? ''}'.trim(),
      'requirementsText': text,
      'estimatedBudget': budget,
      'executionDate': utc(execution),
      'quotationDeadline': utc(deadline ?? execution.subtract(const Duration(days: 3))),
    }));
    return Rfq.fromJson(rfqJson(body));
  }

  /// Built from `GET /organizer/events/:id/bookings` (one row per booking,
  /// with the count per ticket type). The backend has no per-ticket list for
  /// the organizer, so codes and gate state are not shown.
  @override
  Future<List<AttendeeRecord>> attendees({String? eventId}) async {
    final events = eventId != null
        ? [await _api.get('/events/$eventId').then(asMap)]
        : (await BackendCatalog.all(_api, '/organizer/events'))
            .where((e) => const ['PUBLISHED', 'ACTIVE', 'COMPLETED'].contains('${e['status']}'))
            .toList();
    final out = <AttendeeRecord>[];
    for (final e in events) {
      for (final b in await BackendCatalog.all(_api, '/organizer/events/${e['id']}/bookings')) {
        final counts = b['ticketCountByType'] is Map ? Map<String, dynamic>.from(b['ticketCountByType'] as Map) : const <String, dynamic>{};
        for (final c in counts.entries) {
          for (var i = 0; i < ((c.value as num?)?.toInt() ?? 0); i++) {
            out.add(AttendeeRecord.fromJson({
              'id': '${b['bookingId']}-${c.key}-$i',
              'code': 'BK-${b['bookingId']}',
              'holderName': b['customerName'],
              'eventId': e['id'],
              'eventTitle': e['title'],
              'tierName': c.key,
              'status': b['bookingStatus'] == 'CONFIRMED' ? 'CONFIRMED' : (b['bookingStatus'] == 'CANCELLED' ? 'CANCELLED' : 'RESERVED'),
            }));
          }
        }
      }
    }
    return out;
  }

  /// MOCK: the AI planner works from a free description (type, size, budget,
  /// city). The backend's `POST /ai/logistics/suggest` needs an existing
  /// event (`{ eventId, estimatedBudget }`) and answers per catalog service.
  @override
  Future<List<LogisticsItem>> logisticsPlan(LogisticsRequest request) => _mock.logisticsPlan(request);

  /// `GET /rfq` (the organizer's own), each with `GET /rfq/:id/quotations`.
  @override
  Future<List<Rfq>> rfqs() async {
    final list = await BackendCatalog.all(_api, '/rfq');
    return Future.wait([
      for (final r in list)
        _api.get('/rfq/${r['id']}/quotations').then((b) {
          final m = asMap(b);
          final quotes = asList(m['quotations'] ?? b);
          return Rfq.fromJson(rfqJson(r)).copyWith(quotations: [for (final q in quotes) Quotation.fromJson(quotationJson(q, rfqId: '${r['id']}'))]);
        }),
    ]);
  }

  /// `PATCH /rfq/:id/select-vendor` with `{ quotationId }`.
  @override
  Future<ServiceOrder> selectQuotation(String rfqId, String quotationId) async {
    final body = asMap(await _api.patch('/rfq/$rfqId/select-vendor', {'quotationId': idOf(quotationId)}));
    final order = body['serviceOrder'] is Map ? Map<String, dynamic>.from(body['serviceOrder'] as Map) : body;
    if (order['id'] != null) return serviceOrder('${order['id']}');
    return ServiceOrder.fromJson(serviceOrderJson(order));
  }

  @override
  Future<List<ServiceOrder>> serviceOrders() async =>
      (await BackendCatalog.all(_api, '/service-orders')).map((o) => ServiceOrder.fromJson(serviceOrderJson(o))).toList();

  @override
  Future<ServiceOrder> serviceOrder(String id) async => ServiceOrder.fromJson(serviceOrderJson(asMap(await _api.get('/service-orders/$id'))));

  /// `PATCH /service-orders/:id/status` with `{ status: CANCELLED }`; the
  /// backend keeps no reason (Missing in backend).
  @override
  Future<ServiceOrder> cancelServiceOrder(String id, {required String reason}) async {
    await _api.patch('/service-orders/$id/status', {'status': serviceOrderStatusToApi(ServiceOrderStatus.cancelled)});
    return serviceOrder(id);
  }

  /// `POST /checkins/verify` with `{ token }`. A typed code is sent as the
  /// token too: the backend checks signed QR tokens only. A refusal is a 400
  /// with `error.code` (`ALREADY_USED`, `EXPIRED`, `FORGED`, `CANCELLED`)
  /// and `{ valid: false, reason }` as data.
  @override
  Future<CheckInResult> checkIn(String eventId, {String? qrToken, String? ticketCode}) async {
    try {
      final body = await _api.post('/checkins/verify', {'token': (qrToken ?? ticketCode ?? '').trim()});
      return CheckInResult.fromJson(asMap(body));
    } on ApiException catch (e) {
      final status = e.statusCode ?? 0;
      if (e.isNetwork || status == 401 || status == 403 || status >= 500) rethrow;
      return CheckInResult.refused(code: e.code, data: e.data);
    }
  }

  /// `GET /organizer/events/:id/attendance` first, then `attendance_update`
  /// from the event's room (`join_event`).
  @override
  Stream<AttendanceSnapshot> watchAttendance(String eventId) {
    io.Socket? socket;
    late final StreamController<AttendanceSnapshot> controller;
    controller = StreamController<AttendanceSnapshot>(
      onListen: () async {
        try {
          final body = asMap(await _api.get('/organizer/events/$eventId/attendance'));
          controller.add(AttendanceSnapshot.fromJson({'eventId': eventId, ...body}));
        } catch (e) {
          controller.addError(e);
        }
        socket = _socket(await _tokens.readToken());
        socket!
          ..onConnect((_) => socket!.emit('join_event', {'eventId': idOf(eventId)}))
          ..on('attendance_update', (data) {
            if (data is Map && '${data['eventId']}' == eventId && !controller.isClosed) {
              controller.add(AttendanceSnapshot.fromJson(Map<String, dynamic>.from(data)));
            }
          })
          ..connect();
      },
      onCancel: () {
        socket?.dispose();
        socket = null;
      },
    );
    return controller.stream;
  }
}

class HttpAiRepository implements AiRepository {
  HttpAiRepository(this._api);
  final ApiClient _api;

  /// The conversation the server keeps (`sessionId`).
  String? _sessionId;

  /// `POST /ai/chat` with `{ message, sessionId }`. The server keeps the
  /// slots itself; it answers `{ sessionId, reply, slots, events }` with the
  /// slots `category`, `city`, `dateFrom`, `dateTo`, `maxBudget`, `format`.
  @override
  Future<AiReply> chat(String message, {List<ChatMessage> history = const [], Map<String, String> slots = const {}, String? language}) async {
    if (history.isEmpty) _sessionId = null;
    final payload = <String, dynamic>{
      'message': message,
      if (_sessionId != null) 'sessionId': _sessionId,
      if (language != null && language.isNotEmpty) 'language': language,
      if (slots.isNotEmpty) 'currentSlots': slots,
    };
    final body = asMap(await _api.post('/ai/chat', payload));
    _sessionId = body['sessionId']?.toString() ?? _sessionId;
    final s = body['slots'] is Map ? Map<String, dynamic>.from(body['slots'] as Map) : const <String, dynamic>{};
    return AiReply.fromJson({
      ...body,
      'slots': {
        if (s['category'] != null) 'category': s['category'],
        if (s['city'] != null) 'city': s['city'],
        if (s['maxBudget'] != null) 'budgetMax': s['maxBudget'],
        if (s['dateFrom'] != null) 'dateRange': [s['dateFrom'], s['dateTo']].whereType<Object>().join(' – '),
        if (s['format'] != null) 'format': s['format'],
      },
      'events': [for (final e in asList(body['events'])) eventJson(e)],
    });
  }
}

class HttpVendorRepository implements VendorRepository {
  HttpVendorRepository(this._api, this._catalog, this._mock);
  final ApiClient _api;
  final BackendCatalog _catalog;
  final VendorRepository _mock;

  /// Documents picked on the KYC screen; `POST /companies/kyc` sends both.
  final Map<KycDocType, ({String path, KycDocument doc})> _picked = {};

  @override
  Future<VendorStats> stats() async => VendorStats.fromJson(vendorStatsJson(asMap(await _api.get('/vendor/dashboard'))));

  /// `GET /companies/:id` with the vendor's own id (it is the company's id).
  @override
  Future<VendorProfile> profile() async {
    final me = asMap(await _api.get('/users/me'));
    final company = companyJson(asMap(await _api.get('/companies/${me['id']}')));
    return VendorProfile.fromJson({...company, 'phone': me['phone'], 'email': me['email']});
  }

  /// `PATCH /users/me` with the company's fields the backend has:
  /// `companyName`, `location`, `phone`. Tagline, bio, logo, cover, website
  /// and the availability switch have no column (Missing in backend).
  @override
  Future<VendorProfile> updateProfile(VendorProfile p) async {
    await _api.patch('/users/me', {
      if (p.name.trim().length >= 2) 'companyName': p.name.trim(),
      if (p.address.trim().isNotEmpty) 'location': p.address.trim(),
      'phone': p.phone.trim().isEmpty ? null : p.phone.trim(),
    });
    return profile();
  }

  /// MOCK: payout settings have no table or endpoint on the backend.
  @override
  Future<VendorPayoutSettings> payoutSettings() => _mock.payoutSettings();

  @override
  Future<VendorPayoutSettings> savePayoutSettings(VendorPayoutSettings next) => _mock.savePayoutSettings(next);

  /// The company's KYC from `GET /users/me` (`executionCompany`).
  @override
  Future<VendorKyc> myKyc() async {
    final me = asMap(await _api.get('/users/me'));
    final company = me['executionCompany'] is Map ? Map<String, dynamic>.from(me['executionCompany'] as Map) : <String, dynamic>{};
    final server = VendorKyc.fromJson({
      ...company,
      'documents': {
        if (company['commercialRegisterPath'] != null) 'commercialRegister': {'fileName': 'commercial-register', 'uploadedAt': company['kycSubmittedAt']},
        if (company['taxCardPath'] != null) 'taxCard': {'fileName': 'tax-card', 'uploadedAt': company['kycSubmittedAt']},
      },
    });
    if (!server.editable) {
      _picked.clear();
      return server;
    }
    return VendorKyc(
      status: server.status,
      rejectionReason: server.rejectionReason,
      documents: {...server.documents, for (final e in _picked.entries) e.key: e.value.doc},
    );
  }

  @override
  Future<VendorKyc> uploadKycDocument(KycDocType type, {required String filePath, required String fileName, required int sizeBytes}) async {
    _picked[type] = (path: filePath, doc: KycDocument(type: type, fileName: fileName, sizeBytes: sizeBytes, uploadedAt: DateTime.now()));
    return myKyc();
  }

  /// Multipart `commercialRegister` and `taxCard` (PDF, PNG or JPEG). The
  /// register and tax numbers have no field on the backend.
  @override
  Future<VendorKyc> submitKyc({String? crNumber, String? taxNumber}) async {
    final form = FormData.fromMap({
      for (final e in _picked.entries)
        e.key == KycDocType.commercialRegister ? 'commercialRegister' : 'taxCard': await MultipartFile.fromFile(e.value.path, filename: e.value.doc.fileName),
    });
    await _api.post('/companies/kyc', form);
    _picked.clear();
    return myKyc();
  }

  /// `GET /rfq`: the open RFQs for the services in this vendor's catalog,
  /// each with this vendor's quotation from `GET /quotations/mine`.
  @override
  Future<List<Rfq>> rfqs() async {
    final results = await Future.wait([BackendCatalog.all(_api, '/rfq'), BackendCatalog.all(_api, '/quotations/mine')]);
    final mine = {for (final q in results[1]) '${q['requestId']}': q};
    return [
      for (final r in results[0])
        Rfq.fromJson(rfqJson({...r, if (mine['${r['id']}'] != null) 'myQuotation': mine['${r['id']}']})),
    ];
  }

  @override
  Future<Rfq> rfq(String id) async => Rfq.fromJson(rfqJson(asMap(await _api.get('/rfq/$id'))));

  /// `POST /quotations`: `{ requestId, proposedPrice, scopeOfWork,
  /// deliveryDays, terms, deliverables }`. The validity date and the deposit
  /// have no field (Missing in backend); the line items go as `deliverables`.
  @override
  Future<Rfq> submitQuote(
    String rfqId, {
    required List<QuoteItem> items,
    required DateTime validUntil,
    required String terms,
    String scope = '',
    int? durationDays,
    int? depositPercent,
  }) async {
    final scopeText = scope.trim().isNotEmpty ? scope.trim() : items.map((i) => '${i.name} x${i.quantity}').join(', ');
    await _api.post('/quotations', {
      'requestId': idOf(rfqId),
      'proposedPrice': items.fold<int>(0, (sum, i) => sum + i.lineTotal),
      'scopeOfWork': scopeText,
      'deliveryDays': durationDays ?? 1,
      if (terms.trim().isNotEmpty) 'terms': terms.trim(),
      'deliverables': items.map((i) => i.toJson()).toList(),
    });
    return rfq(rfqId);
  }

  /// `POST /quotations/:id/withdraw` (PENDING only).
  @override
  Future<void> withdrawQuote(String rfqId) async {
    final quote = (await rfq(rfqId)).quote;
    if (quote == null) return;
    await _api.post('/quotations/${quote.id}/withdraw');
  }

  @override
  Future<List<ServiceOrder>> serviceOrders() async =>
      (await BackendCatalog.all(_api, '/service-orders')).map((o) => ServiceOrder.fromJson(serviceOrderJson(o))).toList();

  @override
  Future<ServiceOrder> serviceOrder(String id) async => ServiceOrder.fromJson(serviceOrderJson(asMap(await _api.get('/service-orders/$id'))));

  Future<ServiceOrder> _move(String id, ServiceOrderStatus next) async {
    await _api.patch('/service-orders/$id/status', {'status': serviceOrderStatusToApi(next)});
    return serviceOrder(id);
  }

  @override
  Future<ServiceOrder> acceptServiceOrder(String id) => _move(id, ServiceOrderStatus.accepted);

  @override
  Future<ServiceOrder> startServiceOrder(String id) => _move(id, ServiceOrderStatus.inProgress);

  @override
  Future<ServiceOrder> completeServiceOrder(String id) => _move(id, ServiceOrderStatus.completed);

  @override
  Future<List<VendorService>> services() async =>
      asList(await _api.get('/companies/services')).map((s) => VendorService.fromJson(companyServiceJson(s))).toList();

  /// `POST /companies/services`: `{ serviceId, pricingReference (text),
  /// description, isAvailable }`. The service is one of the platform's
  /// (`GET /services`), found by name or category; the Arabic title,
  /// pricing model, price ceiling, setup days, features and image have no
  /// field (Missing in backend).
  @override
  Future<VendorService> addService(
    String name,
    int fromPrice, {
    String category = '',
    String description = '',
    int? maxPrice,
    String? unitLabel,
    String nameAr = '',
    PricingModel pricingModel = PricingModel.daily,
    int? turnaroundDays,
    List<String> features = const [],
    String imageUrl = '',
  }) async {
    int serviceId;
    try {
      serviceId = await _catalog.serviceId(name);
    } on UnknownOnServer {
      if (category.isEmpty) rethrow;
      serviceId = await _catalog.serviceId(category);
    }
    final body = asMap(await _api.post('/companies/services', {
      'serviceId': serviceId,
      'pricingReference': '$fromPrice',
      if (description.trim().isNotEmpty) 'description': description.trim(),
      'isAvailable': true,
    }));
    return VendorService.fromJson(companyServiceJson(body));
  }

  /// `PATCH /companies/services/:id`: `pricingReference`, `description`,
  /// `isAvailable` only; the service itself cannot change.
  @override
  Future<VendorService> updateService(
    String id, {
    bool? active,
    int? fromPrice,
    String? name,
    String? nameAr,
    String? category,
    String? description,
    int? maxPrice,
    PricingModel? pricingModel,
    int? turnaroundDays,
    List<String>? features,
    String? imageUrl,
  }) async {
    final body = {
      if (active != null) 'isAvailable': active,
      if (fromPrice != null) 'pricingReference': '$fromPrice',
      if (description != null) 'description': description,
    };
    if (body.isEmpty) return (await services()).firstWhere((s) => s.id == id);
    return VendorService.fromJson(companyServiceJson(asMap(await _api.patch('/companies/services/$id', body))));
  }

  @override
  Future<void> deleteService(String id) => _api.delete('/companies/services/$id');
}

class HttpAdminRepository implements AdminRepository {
  HttpAdminRepository(this._api, this._mock);
  final ApiClient _api;
  final AdminRepository _mock;

  @override
  Future<AdminOverview> overview() async => AdminOverview.fromJson(adminOverviewJson(asMap(await _api.get('/admin/analytics'))));

  /// `GET /admin/events?status=` for each status the queue shows.
  @override
  Future<List<EventReview>> eventReviews() async {
    final lists = await Future.wait([
      for (final status in const ['PENDING_APPROVAL', 'APPROVED', 'REJECTED', 'PUBLISHED'])
        BackendCatalog.all(_api, '/admin/events', query: {'status': status}),
    ]);
    return [for (final l in lists) ...l.map((e) => EventReview.fromJson(eventJson(e)))];
  }

  /// The admin reads any event with `GET /events/:id`.
  @override
  Future<EventReview> eventReview(String id) async => EventReview.fromJson(eventJson(asMap(await _api.get('/events/$id'))));

  /// `{ decision: APPROVE | REJECT, reason }`.
  @override
  Future<EventReview> decideEvent(String id, {required bool approve, String? reason}) async {
    await _api.post('/admin/events/$id/review', {
      'decision': approve ? 'APPROVE' : 'REJECT',
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    });
    return eventReview(id);
  }

  /// MISSING: `POST /events/:id/cancel` is for the event's organizer only;
  /// the admin's emergency suspension has no endpoint.
  @override
  Future<void> cancelEvent(String eventId, {required String reason}) => Future.error(const NotInBackend('admin event suspension'));

  /// `GET /admin/companies?status=` for each status the queue shows.
  @override
  Future<List<KycReview>> kycQueue() async {
    final lists = await Future.wait([
      for (final status in const ['PENDING', 'REVISION_REQUESTED', 'VERIFIED', 'REJECTED'])
        BackendCatalog.all(_api, '/admin/companies', query: {'status': status}),
    ]);
    return [for (final l in lists) ...l.map((c) => KycReview.fromJson(_kycJson(c)))];
  }

  static Map<String, dynamic> _kycJson(Map<String, dynamic> c) {
    final user = c['user'] is Map ? Map<String, dynamic>.from(c['user'] as Map) : const <String, dynamic>{};
    return {
      ...c,
      'email': user['email'],
      'phone': user['phone'],
      'submittedAt': c['kycSubmittedAt'],
      'status': c['verificationStatus'],
      'documents': {
        if (c['hasCommercialRegister'] == true)
          'commercialRegister': {'fileName': 'commercial-register', 'url': '/admin/companies/${c['id']}/documents/commercialRegister', 'uploadedAt': c['kycSubmittedAt']},
        if (c['hasTaxCard'] == true)
          'taxCard': {'fileName': 'tax-card', 'url': '/admin/companies/${c['id']}/documents/taxCard', 'uploadedAt': c['kycSubmittedAt']},
      },
    };
  }

  /// No `GET /admin/companies/:id`: the company is found in the queue.
  @override
  Future<KycReview> kycReview(String vendorId) async =>
      (await kycQueue()).firstWhere((k) => k.vendorId == vendorId, orElse: () => throw const ApiException('Company not found', code: 'COMPANY_NOT_FOUND', statusCode: 404));

  /// `{ decision: VERIFIED | REJECTED | REVISION_REQUESTED, reason }`.
  @override
  Future<KycReview> decideKyc(String vendorId, {required KycStatus status, String? reason}) async {
    await _api.patch('/admin/companies/$vendorId/kyc', {
      'decision': kycToApi(status),
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    });
    return kycReview(vendorId);
  }

  /// `GET /admin/users` nests the role and the role's row like `/users/me`.
  static Map<String, dynamic> _userJson(Map<String, dynamic> u) => userJson(u);

  @override
  Future<List<AdminUser>> users({String? query, UserRole? role, AccountStatus? status}) async =>
      (await BackendCatalog.all(_api, '/admin/users', query: {
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        if (role != null) 'role': _role(role),
        if (status != null) 'status': accountStatusToApi(status),
      }))
          .map((u) => AdminUser.fromJson(_userJson(u)))
          .toList();

  /// MISSING: the backend has no `POST /admin/users`.
  @override
  Future<AdminUser> createUser(NewUser user) => Future.error(const NotInBackend('POST /admin/users'));

  @override
  Future<AdminUser> suspendUser(String userId, {required String reason}) => _setStatus(userId, AccountStatus.suspended, reason);

  @override
  Future<AdminUser> reactivateUser(String userId) => _setStatus(userId, AccountStatus.active, null);

  Future<AdminUser> _setStatus(String userId, AccountStatus status, String? reason) async {
    final body = asMap(await _api.patch('/admin/users/$userId/status', {
      'status': accountStatusToApi(status),
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    }));
    if (body['email'] != null) return AdminUser.fromJson(_userJson(body));
    return (await users()).firstWhere((u) => u.id == userId);
  }

  @override
  Future<List<Dispute>> disputes() async =>
      (await BackendCatalog.all(_api, '/admin/disputes')).map((d) => Dispute.fromJson(disputeJson(d))).toList();

  /// `GET /disputes/:id` (parties or admin).
  @override
  Future<Dispute> dispute(String id) async => Dispute.fromJson(disputeJson(asMap(await _api.get('/disputes/$id'))));

  /// `{ status: UNDER_REVIEW | RESOLVED | DISMISSED, resolutionNotes }`.
  @override
  Future<Dispute> updateDispute(String id, {required DisputeStatus status, String? note}) async {
    await _api.patch('/admin/disputes/$id', {
      'status': switch (status) {
        DisputeStatus.resolved => 'RESOLVED',
        _ => 'UNDER_REVIEW',
      },
      if (note != null && note.trim().isNotEmpty) 'resolutionNotes': note.trim(),
    });
    return dispute(id);
  }

  /// Event categories (`GET /admin/categories`) and service categories
  /// (`GET /service-categories`), with their counts.
  @override
  Future<List<PlatformCategory>> categories() async {
    final results = await Future.wait([_api.get('/admin/categories'), _api.get('/service-categories')]);
    int count(Map<String, dynamic> c) {
      final n = c['_count'];
      return n is Map ? ((n['events'] ?? n['services'] ?? 0) as num).toInt() : 0;
    }

    return [
      for (final c in asList(results[0])) PlatformCategory.fromJson({...c, 'type': 'event', 'count': count(c)}),
      for (final c in asList(results[1])) PlatformCategory.fromJson({...c, 'type': 'service', 'slug': c['slug'] ?? '', 'count': count(c)}),
    ];
  }

  /// `POST /admin/categories` `{ name, slug, icon }` or
  /// `POST /admin/service-categories` `{ name, icon }`. The Arabic name and
  /// color have no column.
  @override
  Future<PlatformCategory> addCategory(PlatformCategory category) async {
    final service = category.kind == CategoryKind.service;
    final body = asMap(await _api.post(
      service ? '/admin/service-categories' : '/admin/categories',
      {'name': category.name, if (!service) 'slug': category.slug, 'icon': category.icon},
    ));
    return PlatformCategory.fromJson({...body, 'type': service ? 'service' : 'event'});
  }

  /// MISSING: categories have no active flag on the backend.
  @override
  Future<PlatformCategory> setCategoryActive(String id, bool active) => Future.error(const NotInBackend('category active flag'));

  /// MOCK: the backend's `GET /admin/analytics` carries a small `health`
  /// block, not the service telemetry this screen shows.
  @override
  Future<SystemHealth> systemHealth() => _mock.systemHealth();

  /// MOCK: the backend keeps no broadcast history (only the notifications
  /// it creates).
  @override
  Future<List<Broadcast>> broadcasts() => _mock.broadcasts();

  /// `POST /admin/notifications/broadcast` `{ title, message, audience }`.
  /// Priority, channels and the Arabic texts have no field.
  @override
  Future<Broadcast> sendBroadcast(BroadcastDraft draft) async {
    final body = asMap(await _api.post('/admin/notifications/broadcast', {
      'title': draft.title,
      'message': draft.body,
      'audience': switch (draft.audience) {
        BroadcastAudience.all => 'ALL',
        BroadcastAudience.attendee => 'ATTENDEES',
        BroadcastAudience.organizer => 'ORGANIZERS',
        BroadcastAudience.vendor => 'VENDORS',
      },
    }));
    return Broadcast.fromJson({
      ...draft.toJson(),
      'id': body['id'] ?? DateTime.now().millisecondsSinceEpoch,
      'sentAt': DateTime.now().toIso8601String(),
      'recipientsCount': body['recipientsCount'] ?? body['count'] ?? body['sent'] ?? 0,
    });
  }

  /// MOCK: platform settings have no table or endpoint on the backend.
  @override
  Future<PlatformSettings> settings() => _mock.settings();

  @override
  Future<PlatformSettings> saveSettings(PlatformSettings settings) => _mock.saveSettings(settings);
}

class HttpReviewRepository implements ReviewRepository {
  HttpReviewRepository(this._api);
  final ApiClient _api;

  /// MISSING: the backend has a `reviews.reply` permission but no endpoint.
  @override
  Future<Review> replyToReview(String reviewId, String text) => Future.error(const NotInBackend('review reply'));

  /// `GET /events/:id` (rating) and `GET /events/:id/reviews`. Whether the
  /// signed-in attendee may review is decided when they post (403 / 409).
  @override
  Future<ReviewSummary> eventReviews(String eventId) async {
    final results = await Future.wait([_api.get('/events/$eventId'), BackendCatalog.all(_api, '/events/$eventId/reviews')]);
    final event = asMap(results[0]);
    final status = '${event['status']}';
    return ReviewSummary.fromJson({
      'average': event['ratingAverage'] ?? 0,
      'count': event['reviewsCount'] ?? 0,
      'items': [for (final r in results[1] as List<Map<String, dynamic>>) reviewJson(r)],
      'canReview': status == 'COMPLETED' || status == 'ACTIVE',
    });
  }

  @override
  Future<Review> reviewEvent(String eventId, {required int rating, String comment = ''}) async => Review.fromJson(reviewJson(asMap(await _api.post(
      '/events/$eventId/reviews', {'ratingOverall': rating, if (comment.trim().isNotEmpty) 'comment': comment.trim()}))));

  /// `POST /companies/:id/reviews` needs the three detailed scores; the app
  /// asks one rating, used for all. Service orders carry no company id, so a
  /// vendor id that is not a number is looked up by the company's name.
  @override
  Future<Review> reviewServiceOrder(String orderId, {required String vendorId, required int rating, String comment = ''}) async {
    var companyId = int.tryParse(vendorId);
    if (companyId == null) {
      final order = serviceOrderJson(asMap(await _api.get('/service-orders/$orderId')));
      final name = '${order['vendorName'] ?? ''}';
      final hit = (await BackendCatalog.all(_api, '/companies', query: {if (name.length > 1) 'search': name}))
          .where((c) => '${c['companyName']}' == name)
          .firstOrNull;
      if (hit == null) throw const NotInBackend('company id on service orders');
      companyId = (hit['id'] as num).toInt();
    }
    return Review.fromJson(reviewJson(asMap(await _api.post('/companies/$companyId/reviews', {
      'serviceOrderId': idOf(orderId),
      'ratingOverall': rating,
      'qualityScore': rating,
      'communicationScore': rating,
      'valueScore': rating,
      if (comment.trim().isNotEmpty) 'comment': comment.trim(),
    }))));
  }

  /// `GET /companies/:id` (rating) and `GET /companies/:id/reviews`.
  @override
  Future<ReviewSummary> vendorReviews(String vendorId) async {
    final results = await Future.wait([_api.get('/companies/$vendorId'), BackendCatalog.all(_api, '/companies/$vendorId/reviews')]);
    final company = asMap(results[0]);
    return ReviewSummary.fromJson({
      'average': company['ratingAverage'] ?? 0,
      'count': company['reviewsCount'] ?? 0,
      'items': [for (final r in results[1] as List<Map<String, dynamic>>) reviewJson(r)],
    });
  }
}

class HttpNotificationRepository implements NotificationRepository {
  HttpNotificationRepository(this._api, this._tokens);
  final ApiClient _api;
  final TokenStorage _tokens;

  /// `GET /notifications` and `GET /notifications/unread-count`.
  @override
  Future<NotificationFeed> feed() async {
    final results = await Future.wait([_api.getPage('/notifications', query: {'limit': 50}), _api.get('/notifications/unread-count')]);
    final page = results[0] as ApiPage;
    return NotificationFeed.fromJson({'items': page.items, 'unread': asMap(results[1])['unreadCount']});
  }

  @override
  Future<void> markRead(String id) => _api.patch('/notifications/$id/read');

  @override
  Future<void> markAllRead() => _api.post('/notifications/read-all');

  /// Socket.IO `notification` in the user's own room.
  @override
  Stream<AppNotification> watch() {
    io.Socket? socket;
    late final StreamController<AppNotification> controller;
    controller = StreamController<AppNotification>(
      onListen: () async {
        socket = _socket(await _tokens.readToken());
        socket!
          ..on('notification', (data) {
            if (data is Map && !controller.isClosed) {
              controller.add(AppNotification.fromJson(Map<String, dynamic>.from(data)));
            }
          })
          ..connect();
      },
      onCancel: () {
        socket?.dispose();
        socket = null;
      },
    );
    return controller.stream;
  }
}
