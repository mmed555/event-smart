import 'dart:async';
import 'dart:math';

import '../core/api_client.dart';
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
import 'repositories.dart';

part 'mock_seed.dart';
part 'mock_speakers.dart';

/// In-memory backend used when no API_BASE_URL is given. It follows the same
/// rules the real server must follow (seat holds, server-side totals, one
/// check-in per ticket, KYC before quoting), so the demo flow "book -> scan
/// at the gate" works end to end on one phone. The demo accounts and content
/// mirror the team website (see mock_seed.dart).
class MockStore {
  MockStore._() {
    seedAll();
  }
  static final MockStore instance = MockStore._();

  // Demo account ids, as on the website (DEFAULT_ATTENDEE_USER,
  // DEFAULT_ORGANIZER_PROFILE, INITIAL_VENDOR_PROFILE / MarketplaceView).
  static const attendeeId = 'usr_attendee_001';
  static const organizerId = 'org-101';
  static const vendorId = 'ven-1';
  static const adminId = 'usr_admin_001';
  static const pastEventId = 'ai-forum-2025';

  /// The team backend's demo password (event-smart-backend
  /// docs/demo-accounts.md), so the same accounts sign in on Mock and Live.
  static const demoPassword = 'Demo12345!';

  /// The four sign-in chips: one account per role, from the backend's
  /// docs/demo-accounts.md (Sara Mansour, organizer 1, the audio vendor, the
  /// admin). Mock ids stay the app's own; the server's are 29, 2, 31 and 1.
  static const demoUsers = [
    AppUser(id: attendeeId, name: 'Sara Mansour', nameAr: 'سارة منصور', email: 'sara.mansour@demo.smartevent.local', role: UserRole.attendee,
        phone: '+20 100 123 4567', city: 'Cairo', country: 'Egypt', jobTitle: 'Senior Product Designer', company: 'Innovate Egypt Tech',
        bio: 'مهتمة بتقنيات الذكاء الاصطناعي وتصميم تجارب المستخدم والفعاليات التقنية الكبرى في الشرق الأوسط.',
        preferences: AttendeePreferences(
            categories: ['Technology', 'Design & Creativity', 'Science & Research', 'Business & Entrepreneurship'], city: 'Cairo')),
    AppUser(id: organizerId, name: 'Nile Horizon Events', nameAr: 'أفق النيل للفعاليات', email: 'demo.organizer1@demo.smartevent.local', role: UserRole.organizer,
        phone: '+20 100 456 7890', organizationName: 'Nile Horizon Events', bio: 'Premier tech & business summits across Egypt.'),
    AppUser(id: vendorId, name: 'Pharos Audio & Lighting', nameAr: 'فاروس للصوتيات والإضاءة', email: 'vendor.audio@demo.smartevent.local', role: UserRole.vendor,
        phone: '+20 102 345 6789', organizationName: 'Pharos Audio & Lighting', kycStatus: KycStatus.verified),
    AppUser(id: adminId, name: 'System Administrator', nameAr: 'مدير النظام', email: 'admin@smartevent.com', role: UserRole.superAdmin),
  ];

  /// The backend's other demo accounts. They sign in with [demoPassword] too,
  /// but have no chip and little Mock data of their own.
  static const moreDemoUsers = [
    AppUser(id: 'demo-org-2', name: 'Delta Cultural Hub', nameAr: 'مركز الدلتا الثقافي', email: 'demo.organizer2@demo.smartevent.local',
        role: UserRole.organizer, organizationName: 'Delta Cultural Hub', bio: 'Community workshops, arts & startup expos.'),
    AppUser(id: 'demo-ven-catering', name: 'Nile Feast Catering', nameAr: 'ضيافة النيل', email: 'vendor.catering@demo.smartevent.local',
        role: UserRole.vendor, organizationName: 'Nile Feast Catering', city: 'Cairo', kycStatus: KycStatus.verified),
    AppUser(id: 'demo-ven-security', name: 'Shield Gate Security', nameAr: 'درع البوابات للأمن', email: 'vendor.security@demo.smartevent.local',
        role: UserRole.vendor, organizationName: 'Shield Gate Security', city: 'Giza', kycStatus: KycStatus.verified),
    AppUser(id: 'demo-ven-photo', name: 'Luxor Lens Media', nameAr: 'عدسة الأقصر للتصوير', email: 'vendor.photo@demo.smartevent.local',
        role: UserRole.vendor, organizationName: 'Luxor Lens Photography', city: 'Alexandria', kycStatus: KycStatus.verified),
    AppUser(id: 'demo-ven-pending', name: 'Delta Stage Builders', email: 'vendor.pending@demo.smartevent.local',
        role: UserRole.vendor, organizationName: 'Delta Stage Builders', city: 'Mansoura', kycStatus: KycStatus.pending),
    AppUser(id: 'demo-ven-rejected', name: 'Oasis Decor Co', email: 'vendor.rejected@demo.smartevent.local',
        role: UserRole.vendor, organizationName: 'Oasis Decor Co', city: 'Aswan', kycStatus: KycStatus.rejected),
  ];

  final _rng = Random();
  final Map<String, EventItem> events = {};
  final List<Booking> bookings = [];

  /// Booking id -> user id.
  final Map<String, String> bookingOwner = {};
  final Map<String, int> checkedIn = {};
  final Map<String, int> capacity = {};
  final _attendance = StreamController<AttendanceSnapshot>.broadcast();
  AppUser? currentUser;

  final List<OrganizerEvent> organizerEvents = [];

  /// Event id -> the organization that owns it.
  final Map<String, String> eventOwner = {};

  /// Wizard data per organizer event, so it can be edited and published.
  final Map<String, EventDraft> drafts = {};
  final List<EventReview> eventReviews = [];

  /// RFQs with every quotation they received.
  final List<Rfq> rfqs = [];

  /// One per accepted quotation (CONTRACTS -> SERVICE_ORDERS).
  final List<ServiceOrder> serviceOrders = [];
  int _orderSeq = 90;

  /// The vendor's public profile and payout settings by vendor id, and the
  /// figures the website hard-codes on its vendor tabs (win rate, delivered
  /// projects, on-time rate, total earnings, review count).
  final Map<String, VendorProfile> vendorProfiles = {};
  final Map<String, VendorPayoutSettings> payoutSettings = {};
  final Map<String, ({int winRate, int responseRate, int onTimeRate, int deliveredProjects, int totalEarnings, int reviewsCount})> vendorStatsExtra = {};

  /// The four averages of the vendor reviews tab (the website writes them as constants).
  final Map<String, ReviewScores> vendorScores = {};

  /// KYC per vendor id, the company info the admin queue shows, and the
  /// companies that sent their documents (the queue).
  final Map<String, VendorKyc> kyc = {};
  final Map<String, ({String name, String category, String city})> vendors = {};
  final Map<String, ({String contact, String email, String phone, DateTime submittedAt, int? established, DateTime? reviewedAt})> kycInfo = {};

  /// Rating built from older reviews that are not listed (average, count);
  /// new reviews in [reviews] are added on top.
  final Map<String, double> vendorRating = {};
  final Map<String, int> vendorRatingCount = {};

  /// AI-05 match per vendor (MarketplaceView `aiMatchScore`).
  final Map<String, double> matchScore = {};

  /// Event and vendor reviews, newest first.
  final List<Review> reviews = [];

  /// Notifications per user id, newest first, and the live feed.
  final Map<String, List<AppNotification>> notifications = {};
  final _notificationFeed = StreamController<({String userId, AppNotification n})>.broadcast();
  Stream<({String userId, AppNotification n})> get notificationStream => _notificationFeed.stream;

  /// User id -> saved event ids. The demo attendee starts with the website's two.
  final Map<String, Set<String>> favorites = {MockStore.attendeeId: {'1', '2'}};

  /// Ticket type id -> user ids waiting for a seat, oldest first.
  final Map<String, List<String>> waitlists = {};
  final Map<String, List<VendorService>> services = {};
  final List<Dispute> disputes = [];

  /// AD08 / AD11 / AD12 (adminData.ts): categories, broadcasts, settings.
  final List<PlatformCategory> categories = [];
  final List<Broadcast> broadcasts = [];
  PlatformSettings settings = const PlatformSettings();
  int _categorySeq = 100;
  int _broadcastSeq = 100;

  /// Accounts created from the "Create account" tab, with their passwords.
  final List<({AppUser user, String password})> registered = [];
  int _seq = 400;
  int _ticketSeq = 745;
  int _bookingSeq = 1943;

  String nextId(String prefix) => '$prefix${_seq++}';

  /// More accounts for the Super Admin's user list (UR-20). They cannot sign in.
  final List<AppUser> otherUsers = [];
  final Map<String, ({AccountStatus status, String? reason})> accountStatus = {};
  final Map<String, DateTime> joinedAt = {};
  final Map<String, DateTime> lastLogin = {};

  /// The user dossier (adminData.ts `eventsCount`, `bookingsCount`,
  /// `rfqsCount`, `spentOrEarned`) and its audit trail.
  final Map<String, ({int? events, int? bookings, int? rfqs, int? volume})> activity = {};
  final Map<String, List<AuditEntry>> audit = {};
  int _userSeq = 200;

  /// Everyone with an account, with their latest profile.
  List<AppUser> get allUsers => [
        for (final u in [...demoUsers, ...moreDemoUsers, ...registered.map((r) => r.user), ...otherUsers]) profiles[u.id] ?? u,
      ];

  /// Profile edits and new passwords, by user id (on top of the seeded accounts).
  final Map<String, AppUser> profiles = {};
  /// The website's defaults: e-mail on, SMS off, weekly AI digest on.
  final Map<String, NotificationPreferences> notificationPrefs = {attendeeId: const NotificationPreferences(marketingAlerts: true)};
  final Map<String, String> passwords = {};

  AppUser? userByEmail(String email) {
    final e = email.trim().toLowerCase();
    final base = [...demoUsers, ...moreDemoUsers].where((u) => u.email == e).firstOrNull ?? registered.where((r) => r.user.email == e).firstOrNull?.user;
    return base == null ? null : profiles[base.id] ?? base;
  }

  String? passwordOf(AppUser user) =>
      passwords[user.id] ??
      ([...demoUsers, ...moreDemoUsers].any((u) => u.id == user.id) ? demoPassword : registered.where((r) => r.user.id == user.id).firstOrNull?.password);

  String vendorName(String id) => vendors[id]?.name ?? 'Vendor';

  /// The account behind an organization name (null for demo organizations
  /// nobody can sign in as).
  String? organizerUserId(String organizationName) => allUsers
      .where((u) => u.role == UserRole.organizer && u.organizationName == organizationName)
      .map((u) => u.id)
      .firstOrNull;

  Iterable<String> get adminIds => demoUsers.where((u) => u.role == UserRole.superAdmin).map((u) => u.id);

  /// What the server does when something happens: store the notification for
  /// [userId] and push it on the socket.
  void notify(String? userId, NotificationType type, Map<String, Object?> data, {DateTime? at, bool read = false}) {
    if (userId == null) return;
    final n = AppNotification(
      id: nextId('n'),
      type: type,
      createdAt: at ?? DateTime.now(),
      read: read,
      data: {for (final e in data.entries) if (e.value != null) e.key: '${e.value}'},
    );
    notifications.putIfAbsent(userId, () => []).insert(0, n);
    _notificationFeed.add((userId: userId, n: n));
  }

  Iterable<Review> vendorReviewsOf(String id) => reviews.where((r) => r.kind == ReviewKind.vendor && r.vendorId == id);

  /// What the server computes: older rating blended with the listed reviews.
  int vendorReviewCount(String id) => (vendorRatingCount[id] ?? 0) + vendorReviewsOf(id).length;
  double vendorAverage(String id) => _blend(vendorRating[id] ?? 0, vendorRatingCount[id] ?? 0, vendorReviewsOf(id).toList());

  static double _blend(double baseAverage, int baseCount, List<Review> listed) {
    final total = baseCount + listed.length;
    if (total == 0) return 0;
    return (baseAverage * baseCount + listed.fold<int>(0, (a, r) => a + r.rating)) / total;
  }

  ReviewSummary summarize(List<Review> items, {double? average, int? count, Review? mine, bool canReview = false}) {
    final avg = average ?? (items.isEmpty ? 0.0 : items.fold<int>(0, (a, r) => a + r.rating) / items.length);
    return ReviewSummary(average: avg, count: count ?? items.length, items: items, mine: mine, canReview: canReview);
  }

  /// Demo dates are relative to today so the demo never goes stale.
  static DateTime inDays(int days, int hour) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + days, hour);
  }

  Future<void> latency() => Future.delayed(Duration(milliseconds: 250 + _rng.nextInt(250)));

  String newQrToken(String ticketId) =>
      'EVQ1.$ticketId.${List.generate(16, (_) => _rng.nextInt(16).toRadixString(16)).join()}';

  /// The wizard data behind a listed event.
  static EventDraft draftOf(EventItem e) {
    final d = EventDraft()
      ..title = e.title
      ..category = e.category
      ..description = e.description
      ..format = e.format
      ..venue = e.venue
      ..city = e.city
      ..address = e.address ?? '';
    final days = DateTime(e.endsAt.year, e.endsAt.month, e.endsAt.day).difference(DateTime(e.startsAt.year, e.startsAt.month, e.startsAt.day)).inDays + 1;
    for (var i = 0; i < days; i++) {
      d.schedule.add(ScheduleSlot(
        date: DateTime(e.startsAt.year, e.startsAt.month, e.startsAt.day + i),
        startMinutes: e.startsAt.hour * 60 + e.startsAt.minute,
        endMinutes: e.endsAt.hour * 60 + e.endsAt.minute,
      ));
    }
    d.tickets.addAll(e.ticketTypes
        .map((t) => TicketTierDraft(id: t.id, name: t.name, price: t.price, capacity: t.capacity, cancellable: t.cancellable, perks: [...t.perks])));
    d
      ..coverImage = e.imageUrl ?? ''
      ..totalCapacity = e.capacity > d.ticketCapacity ? e.capacity : 0;
    if (d.schedule.isNotEmpty) {
      d.dailyStart = d.schedule.first.startMinutes;
      d.dailyEnd = d.schedule.first.endMinutes;
    }
    for (final a in e.agenda) {
      final at = a.startsAt;
      if (at == null) continue;
      final day = d.schedule.indexWhere((x) => x.date.year == at.year && x.date.month == at.month && x.date.day == at.day);
      d.agenda.add(AgendaDraft(day: day < 0 ? 0 : day, minutes: at.hour * 60 + at.minute, title: a.title, speaker: a.speaker ?? ''));
    }
    d.speakers.addAll(e.speakers.map((s) => SpeakerDraft(name: s.name, bio: s.bio ?? '')));
    d.sponsors.addAll(e.sponsors.map((s) => s.name));
    return d;
  }

  ServiceOrder replaceOrder(ServiceOrder updated) {
    final i = serviceOrders.indexWhere((o) => o.id == updated.id);
    serviceOrders[i] = updated;
    return updated;
  }

  void replaceRfq(Rfq updated) {
    final i = rfqs.indexWhere((r) => r.id == updated.id);
    rfqs[i] = updated;
  }

  /// The Super Admin's emergency suspension (website EventModerationView):
  /// CANCELLED, tickets cancelled, holders told, hired vendors released.
  /// [byOrganizer]: the organizer's own cancellation (team backend
  /// `POST /events/:id/cancel`), allowed in every status but COMPLETED and
  /// CANCELLED.
  void cancelEvent(String eventId, String reason, {bool byOrganizer = false}) {
    final listed = events[eventId];
    final i = organizerEvents.indexWhere((x) => x.id == eventId);
    if (listed == null && i < 0) throw const ApiException('Event not found', code: 'NOT_FOUND', statusCode: 404);
    final status = i >= 0 ? organizerEvents[i].status : listed!.status;
    if (byOrganizer ? !canCancelEvent(status) : (status != 'PUBLISHED' && status != 'ACTIVE')) {
      throw const ApiException('Only published or active events can be cancelled', code: 'INVALID_STATE', statusCode: 409);
    }
    if (reason.trim().isEmpty) throw const ApiException('A reason is required', code: 'VALIDATION_ERROR', statusCode: 422);
    if (i >= 0) organizerEvents[i] = organizerEvents[i].copyWith(status: 'CANCELLED', statusReason: reason.trim());
    if (listed != null) events[eventId] = listed.copyWith(status: 'CANCELLED');
    final title = listed?.title ?? organizerEvents[i].title;
    for (final b in bookings.where((b) => b.eventId == eventId).toList()) {
      replaceBooking(b.copyWith(
        status: BookingStatus.cancelled,
        tickets: [for (final t in b.tickets) t.status == TicketStatus.used ? t : t.copyWith(status: TicketStatus.cancelled)],
      ));
      notify(bookingOwner[b.id], NotificationType.eventCancelled, {'eventId': eventId, 'eventTitle': title, 'reason': reason.trim()});
    }
    for (final o in serviceOrders.where((o) => o.eventId == eventId && o.status.isActive).toList()) {
      notifyOrder(replaceOrder(o.withStatus(ServiceOrderStatus.cancelled, note: reason.trim())), toVendor: true);
    }
  }

  /// The other side hears about every status change.
  void notifyOrder(ServiceOrder o, {required bool toVendor}) => notify(
        toVendor ? o.vendorId : organizerUserId(o.organizerName),
        NotificationType.serviceOrderUpdated,
        {
          'serviceOrderId': o.id,
          'orderCode': o.code,
          'status': serviceOrderStatusToApi(o.status),
          'eventTitle': o.eventTitle,
          'vendorName': o.vendorName,
          'organizerName': o.organizerName,
          if (o.closeReason != null) 'reason': o.closeReason,
        },
      );

  String nextOrderCode() => 'SO-2026-${(_orderSeq++).toString().padLeft(3, '0')}';

  /// What `PATCH /rfq/:id/select-vendor` does: the contract and its order.
  ServiceOrder orderFor(Rfq r, Quotation q, {required String id, required DateTime at}) => ServiceOrder(
        id: id,
        code: nextOrderCode(),
        quotationId: q.id,
        rfqId: r.id,
        rfqCode: r.code,
        eventId: r.eventId ?? '',
        eventTitle: r.eventTitle,
        eventDate: r.eventDate,
        service: r.service,
        organizerName: r.organizerName,
        vendorId: q.vendorId,
        vendorName: q.vendorName,
        items: q.items,
        total: q.total,
        terms: q.terms,
        status: ServiceOrderStatus.pending,
        createdAt: at,
        history: [ServiceOrderEvent(status: ServiceOrderStatus.pending, at: at)],
      );

  String nextTicketNumber() => (_ticketSeq++).toString().padLeft(5, '0');
  String nextBookingNumber() => (_bookingSeq++).toString().padLeft(5, '0');

  AttendanceSnapshot snapshot(String eventId) =>
      AttendanceSnapshot(eventId: eventId, checkedIn: checkedIn[eventId] ?? 0, capacity: capacity[eventId] ?? 0);

  void bumpAttendance(String eventId) {
    checkedIn[eventId] = (checkedIn[eventId] ?? 0) + 1;
    _attendance.add(snapshot(eventId));
  }

  Stream<AttendanceSnapshot> attendance(String eventId) async* {
    yield snapshot(eventId);
    yield* _attendance.stream.where((s) => s.eventId == eventId);
  }

  /// All tickets of an event, for the "simulate camera scan" chips.
  List<Ticket> ticketsFor(String eventId) => [
        for (final b in bookings)
          if (b.eventId == eventId) ...b.tickets.where((t) => t.status != TicketStatus.reserved),
      ];

  void replaceBooking(Booking updated) {
    final i = bookings.indexWhere((b) => b.id == updated.id);
    if (i >= 0) bookings[i] = updated;
  }
}

ApiException _notFound(String what) => ApiException('$what not found', code: 'NOT_FOUND', statusCode: 404);
ApiException _conflict(String message) => ApiException(message, code: 'INVALID_STATE', statusCode: 409);
ApiException _invalid(String message) => ApiException(message, code: 'VALIDATION_ERROR', statusCode: 422);
ApiException _forbidden(String message) => ApiException(message, code: 'FORBIDDEN', statusCode: 403);

class MockAuthRepository implements AuthRepository {
  final _store = MockStore.instance;

  @override
  Future<AuthSession> signIn(String email, String password) async {
    await _store.latency();
    final user = _store.userByEmail(email);
    if (user == null || password != _store.passwordOf(user)) {
      throw const ApiException('Wrong email or password', code: 'INVALID_CREDENTIALS', statusCode: 401);
    }
    final status = _store.accountStatus[user.id];
    if (status?.status == AccountStatus.suspended) {
      throw ApiException('This account is suspended: ${status!.reason ?? ''}', code: 'ACCOUNT_SUSPENDED', statusCode: 403);
    }
    _store.currentUser = user;
    return AuthSession(token: 'demo-token-${user.id}', refreshToken: 'demo-refresh-${user.id}', user: user);
  }

  @override
  Future<void> requestPasswordReset(String email) => _store.latency();

  @override
  Future<void> resendVerification(String email) => _store.latency();

  /// Demo rule: any 6 digits are accepted, except 000000 (so the error path
  /// can be tried).
  static void _checkCode(String code) {
    if (!RegExp(r'^\d{6}$').hasMatch(code) || code == '000000') {
      throw const ApiException('The code is wrong or has expired', code: 'INVALID_CODE', statusCode: 400);
    }
  }

  @override
  Future<void> verifyEmail({required String email, required String code}) async {
    await _store.latency();
    _checkCode(code);
  }

  @override
  Future<void> resetPassword({required String email, required String code, required String newPassword}) async {
    await _store.latency();
    _checkCode(code);
    if (newPassword.length < 8 || !RegExp('[0-9]').hasMatch(newPassword)) {
      throw _invalid('At least 8 characters with one number');
    }
    // The server does not say whether the email exists; only a known account changes.
    final user = _store.userByEmail(email);
    if (user != null) _store.passwords[user.id] = newPassword;
  }

  @override
  Future<AuthSession?> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? organizationName,
  }) async {
    await _store.latency();
    if (role == UserRole.superAdmin) throw _forbidden('Super Admin accounts cannot be self-registered');
    if (_store.userByEmail(email) != null) {
      throw const ApiException('This email is already registered', code: 'EMAIL_TAKEN', statusCode: 409);
    }
    final user = AppUser(
      id: _store.nextId('usr_'),
      name: name.trim(),
      email: email.trim().toLowerCase(),
      role: role,
      organizationName: organizationName?.trim(),
      kycStatus: role == UserRole.vendor ? KycStatus.unverified : null,
    );
    _store.registered.add((user: user, password: password));
    _store.joinedAt[user.id] = DateTime.now();
    if (role == UserRole.vendor) {
      _store.vendors[user.id] = (name: user.organizationName ?? user.name, category: 'Sound & Audio', city: 'Cairo');
      _store.kyc[user.id] = const VendorKyc(status: KycStatus.unverified, documents: {});
      _store.services[user.id] = [];
    }
    _store.currentUser = user;
    return AuthSession(token: 'demo-token-${user.id}', user: user);
  }
}

class MockAccountRepository implements AccountRepository {
  final _store = MockStore.instance;

  AppUser get _me {
    final u = _store.currentUser;
    if (u == null) throw const ApiException('Sign in first', code: 'UNAUTHORIZED', statusCode: 401);
    final current = _store.profiles[u.id] ?? u;
    final kyc = _store.kyc[u.id]?.status;
    return kyc == null ? current : current.copyWith(kycStatus: kyc);
  }

  @override
  Future<AppUser> me() async {
    await _store.latency();
    return _me;
  }

  @override
  Future<AppUser> updateProfile({required String name, String? organizationName, AttendeePreferences? preferences, ProfileDetails? details}) async {
    await _store.latency();
    final me = _me;
    if (name.trim().length < 2) throw _invalid('Enter your full name');
    final org = organizationName?.trim();
    if (me.role == UserRole.vendor && org != null && org != me.organizationName) {
      // The Super Admin checks the company name against the KYC documents.
      final kyc = _store.kyc[me.id]?.status;
      if (kyc == KycStatus.pending || kyc == KycStatus.verified) {
        throw _conflict('The company name is locked while KYC is under review or verified');
      }
      if (org.isEmpty) throw _invalid('Enter the company name');
      final v = _store.vendors[me.id];
      if (v != null) _store.vendors[me.id] = (name: org, category: v.category, city: v.city);
    }
    if (me.role == UserRole.organizer && org != null && org.isEmpty) throw _invalid('Enter the organization name');
    final updated = AppUser(
      id: me.id,
      name: name.trim(),
      nameAr: me.nameAr,
      email: me.email,
      phone: details != null ? details.cleaned().phone : me.phone,
      role: me.role,
      organizationName: me.role == UserRole.attendee || me.role == UserRole.superAdmin ? null : (org ?? me.organizationName),
      kycStatus: me.kycStatus,
      city: details != null ? details.cleaned().city : me.city,
      preferences: me.role == UserRole.attendee ? preferences : null,
      jobTitle: details != null ? details.cleaned().jobTitle : me.jobTitle,
      company: details != null ? details.cleaned().company : me.company,
      country: details != null ? details.cleaned().country : me.country,
      bio: details != null ? details.cleaned().bio : me.bio,
      avatarUrl: me.avatarUrl,
    );
    _store.profiles[me.id] = updated;
    _store.currentUser = updated;
    return updated;
  }

  @override
  Future<AppUser> uploadAvatar({required String filePath, required String fileName}) async {
    await _store.latency();
    final updated = _me.copyWith(avatarUrl: filePath);
    _store.profiles[updated.id] = updated;
    _store.currentUser = updated;
    return updated;
  }

  @override
  Future<AppUser> removeAvatar() async {
    await _store.latency();
    final updated = _me.copyWith(clearAvatar: true);
    _store.profiles[updated.id] = updated;
    _store.currentUser = updated;
    return updated;
  }

  @override
  Future<NotificationPreferences> notificationPreferences() async {
    await _store.latency();
    return _store.notificationPrefs[_me.id] ?? const NotificationPreferences();
  }

  @override
  Future<NotificationPreferences> updateNotificationPreferences(NotificationPreferences next) async {
    await _store.latency();
    return _store.notificationPrefs[_me.id] = next;
  }

  @override
  Future<void> changePassword({required String current, required String next}) async {
    await _store.latency();
    final me = _me;
    if (current != _store.passwordOf(me)) throw _forbidden('Your current password is wrong');
    if (next.length < 8 || !RegExp('[0-9]').hasMatch(next)) throw _invalid('At least 8 characters with one number');
    if (next == current) throw _invalid('Choose a new password');
    _store.passwords[me.id] = next;
  }
}

class MockEventRepository implements EventRepository {
  final _store = MockStore.instance;

  Iterable<EventItem> get _bookable {
    final now = DateTime.now();
    return _store.events.values.where((e) => e.endsAt.isAfter(now) && (e.status == 'PUBLISHED' || e.status == 'ACTIVE'));
  }

  @override
  Future<List<EventItem>> listEvents({String? query, String? category, String? city, String? date}) async {
    await _store.latency();
    final q = (query ?? '').trim().toLowerCase();
    final now = DateTime.now();
    bool inDate(EventItem e) => switch (date) {
          // Egypt's weekend.
          'weekend' => e.startsAt.weekday == DateTime.friday || e.startsAt.weekday == DateTime.saturday,
          'month' => e.startsAt.year == now.year && e.startsAt.month == now.month,
          _ => true,
        };
    return _bookable
        .where((e) => category == null || e.category == category)
        .where((e) => city == null || e.city == city)
        .where(inDate)
        .where((e) => q.isEmpty || '${e.title} ${e.city} ${e.venue} ${e.category} ${e.organizerName}'.toLowerCase().contains(q))
        .toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  @override
  Future<List<EventItem>> recommended() async {
    await _store.latency();
    final me = _store.currentUser;
    final prefs = (me == null ? null : _store.profiles[me.id]?.preferences ?? me.preferences) ?? const AttendeePreferences();
    // Stand-in for AI-03: events meeting more of the attendee's preferences
    // come first, then by AI score; over-budget events go last.
    int met(EventItem e) {
      if (prefs.maxBudget != null && e.minPrice > prefs.maxBudget!) return -1;
      return (prefs.categories.contains(e.category) ? 2 : 0) +
          (prefs.city != null && prefs.city == e.city ? 1 : 0) +
          (prefs.format != null && prefs.format == e.format ? 1 : 0);
    }

    return _bookable.where((e) => e.matchScore != null || met(e) >= 2).toList()
      ..sort((a, b) {
        final byPrefs = met(b).compareTo(met(a));
        return byPrefs != 0 ? byPrefs : (b.matchScore ?? 0).compareTo(a.matchScore ?? 0);
      });
  }

  @override
  Future<EventItem> getEvent(String id) async {
    await _store.latency();
    return _store.events[id] ?? (throw _notFound('Event'));
  }

  @override
  Future<Set<String>> favorites() async {
    await _store.latency();
    return {...(_store.favorites[_store.currentUser?.id ?? MockStore.attendeeId] ?? const <String>{})};
  }

  @override
  Future<void> setFavorite(String eventId, bool saved) async {
    await _store.latency();
    if (!_store.events.containsKey(eventId)) throw _notFound('Event');
    final set = _store.favorites.putIfAbsent(_store.currentUser?.id ?? MockStore.attendeeId, () => {});
    saved ? set.add(eventId) : set.remove(eventId);
  }

  @override
  Future<int> joinWaitingList(String eventId, String ticketTypeId) async {
    await _store.latency();
    final me = _store.currentUser?.id ?? MockStore.attendeeId;
    final queue = _store.waitlists.putIfAbsent(ticketTypeId, () => []);
    if (!queue.contains(me)) queue.add(me);
    // Demo: as if 11 people were already waiting.
    return 11 + queue.indexOf(me) + 1;
  }
}

class MockBookingRepository implements BookingRepository {
  final _store = MockStore.instance;
  String get _me => _store.currentUser?.id ?? MockStore.attendeeId;

  @override
  Future<Booking> createBooking(String eventId, Map<String, int> quantities) async {
    await _store.latency();
    final event = _store.events[eventId] ?? (throw _notFound('Event'));
    var total = 0;
    final reserved = <Ticket>[];
    final types = [...event.ticketTypes];
    for (final entry in quantities.entries.where((e) => e.value > 0)) {
      final i = types.indexWhere((t) => t.id == entry.key);
      if (i < 0) throw _notFound('Ticket type');
      final type = types[i];
      if (type.remaining < entry.value) {
        throw ApiException('Not enough ${type.name} tickets left', code: 'SOLD_OUT', statusCode: 409);
      }
      types[i] = type.copyWith(remaining: type.remaining - entry.value);
      total += type.price * entry.value;
      for (var n = 0; n < entry.value; n++) {
        final number = _store.nextTicketNumber();
        reserved.add(Ticket(
          id: 'TKT-$number',
          code: 'EVQ-2026-E${event.id.toUpperCase()}-$number',
          holderName: '',
          ticketTypeName: type.name,
          price: type.price,
          cancellable: type.cancellable,
          status: TicketStatus.reserved,
          qrToken: '',
        ));
      }
    }
    if (reserved.isEmpty) throw _invalid('Pick at least one ticket');
    _store.events[eventId] = event.copyWith(ticketTypes: types);
    final id = 'BK-2026-${_store.nextBookingNumber()}';
    final booking = Booking(
      id: id,
      code: id,
      eventId: event.id,
      eventTitle: event.title,
      eventStartsAt: event.startsAt,
      venue: event.venue,
      city: event.city,
      status: BookingStatus.pending,
      total: total,
      tickets: reserved,
      expiresAt: DateTime.now().add(const Duration(minutes: 10)),
      createdAt: DateTime.now(),
    );
    _store.bookings.add(booking);
    _store.bookingOwner[id] = _me;
    return booking;
  }

  @override
  Future<Booking> pay(String bookingId, List<String> holderNames) async {
    await _store.latency();
    final booking = _store.bookings.where((b) => b.id == bookingId).firstOrNull ?? (throw _notFound('Booking'));
    if (booking.expiresAt != null && DateTime.now().isAfter(booking.expiresAt!)) {
      throw const ApiException('Seat hold expired', code: 'HOLD_EXPIRED', statusCode: 410);
    }
    final tickets = [
      for (var i = 0; i < booking.tickets.length; i++)
        booking.tickets[i].copyWith(
          holderName: i < holderNames.length ? holderNames[i] : '',
          status: TicketStatus.confirmed,
          qrToken: _store.newQrToken(booking.tickets[i].id),
        ),
    ];
    final confirmed = booking.copyWith(status: BookingStatus.confirmed, tickets: tickets);
    _store.replaceBooking(confirmed);
    _store.notify(_me, NotificationType.bookingConfirmed,
        {'eventId': booking.eventId, 'eventTitle': booking.eventTitle, 'bookingId': booking.id, 'count': tickets.length});
    return confirmed;
  }

  @override
  Future<List<Booking>> myBookings() async {
    await _store.latency();
    final now = DateTime.now();
    return _store.bookings
        .where((b) => _store.bookingOwner[b.id] == _me)
        .where((b) => b.status != BookingStatus.pending || b.expiresAt == null || b.expiresAt!.isAfter(now))
        .toList();
  }

  @override
  Future<void> cancelBooking(String bookingId) async {
    await _store.latency();
    final booking = _store.bookings.where((b) => b.id == bookingId && _store.bookingOwner[b.id] == _me).firstOrNull ??
        (throw _notFound('Booking'));
    if (!booking.canCancel) throw _conflict('This booking cannot be cancelled');
    _store.replaceBooking(booking.copyWith(
      status: BookingStatus.cancelled,
      tickets: [for (final t in booking.tickets) t.status == TicketStatus.confirmed ? t.copyWith(status: TicketStatus.cancelled) : t],
    ));
    // Freed seats go back on sale; the first person waiting is told.
    final event = _store.events[booking.eventId];
    if (event == null) return;
    final freed = <String, int>{};
    for (final t in booking.tickets.where((t) => t.status == TicketStatus.confirmed)) {
      freed[t.ticketTypeName] = (freed[t.ticketTypeName] ?? 0) + 1;
    }
    _store.events[event.id] = event.copyWith(ticketTypes: [
      for (final type in event.ticketTypes) type.copyWith(remaining: type.remaining + (freed[type.name] ?? 0)),
    ]);
    for (final type in event.ticketTypes.where((t) => freed.containsKey(t.name))) {
      final queue = _store.waitlists[type.id];
      if (queue != null && queue.isNotEmpty) {
        _store.notify(queue.removeAt(0), NotificationType.waitlistPromoted,
            {'eventId': booking.eventId, 'eventTitle': booking.eventTitle, 'ticketType': type.name});
      }
    }
  }
}

class MockOrganizerRepository implements OrganizerRepository {
  final _store = MockStore.instance;

  String get _org => _store.currentUser?.organizationName ?? 'Nile Horizon Events';

  Iterable<OrganizerEvent> get _mine => _store.organizerEvents.where((e) => _store.eventOwner[e.id] == _org);

  OrganizerEvent _event(String id) => _mine.where((e) => e.id == id).firstOrNull ?? (throw _notFound('Event'));

  OrganizerEvent _replaceEvent(OrganizerEvent e) {
    final i = _store.organizerEvents.indexWhere((x) => x.id == e.id);
    _store.organizerEvents[i] = e;
    return e;
  }

  @override
  Future<List<OrganizerEvent>> myEvents() async {
    await _store.latency();
    return _mine.map(_withRevenue).toList();
  }

  /// Sales and category of the event, as the server sends them (`revenue`,
  /// `category`). Revenue is what the website shows: seats sold times the
  /// ticket price, summed over the ticket types. An event that is not
  /// published yet has sold nothing.
  OrganizerEvent _withRevenue(OrganizerEvent e) {
    final types = _store.events[e.id]?.ticketTypes ?? const <TicketType>[];
    final revenue = types.fold<int>(0, (sum, t) => sum + (t.capacity - t.remaining) * t.price);
    return OrganizerEvent(
        id: e.id,
        title: e.title,
        city: e.city,
        startsAt: e.startsAt,
        status: e.status,
        sold: e.sold,
        capacity: e.capacity,
        statusReason: e.statusReason,
        revenue: revenue,
        category: _store.drafts[e.id]?.category ?? _store.events[e.id]?.category);
  }

  @override
  Future<void> cancelEvent(String eventId, {required String reason}) async {
    await _store.latency();
    _event(eventId);
    if (reason.trim().length < 3) throw _invalid('A reason is required');
    _store.cancelEvent(eventId, reason, byOrganizer: true);
    final i = _store.eventReviews.indexWhere((e) => e.id == eventId);
    if (i >= 0) _store.eventReviews[i] = _store.eventReviews[i].decided('CANCELLED', reason: reason.trim());
  }

  @override
  Future<void> submitForApproval(String eventId) async {
    await _store.latency();
    final e = _event(eventId);
    if (e.status != 'DRAFT' && e.status != 'REJECTED') throw _conflict('Only drafts can be submitted');
    final d = _store.drafts[eventId];
    if (d == null || d.schedule.isEmpty || d.tickets.isEmpty) {
      throw _invalid('Add a schedule and at least one ticket type before submitting');
    }
    _queueForReview(_replaceEvent(e.copyWith(status: 'PENDING_APPROVAL')));
  }

  void _queueForReview(OrganizerEvent e) {
    for (final id in _store.adminIds) {
      _store.notify(id, NotificationType.eventSubmitted, {'eventId': e.id, 'eventTitle': e.title, 'organizerName': _org});
    }
    final d = _store.drafts[e.id];
    final review = EventReview(
      id: e.id,
      title: e.title,
      organizerName: _org,
      organizerEmail: _store.currentUser?.email,
      category: d?.category ?? '',
      venue: d?.venue ?? '',
      city: e.city,
      startsAt: d?.startsAt ?? e.startsAt,
      endsAt: d?.endsAt ?? e.startsAt,
      description: d?.description ?? '',
      ticketTypes: d?.tickets.length ?? 0,
      capacity: e.capacity,
      speakers: d?.speakers.length ?? 0,
      organizerVerified: true,
      submittedAt: DateTime.now(),
      status: 'PENDING_APPROVAL',
      tiers: [for (final t in d?.tickets ?? const <TicketTierDraft>[]) TierAudit(t.name, t.price, t.capacity)],
      agenda: [
        for (final a in d?.agenda ?? const <AgendaDraft>[])
          AgendaAudit('${(a.minutes ~/ 60).toString().padLeft(2, '0')}:${(a.minutes % 60).toString().padLeft(2, '0')}', a.title),
      ],
    );
    final i = _store.eventReviews.indexWhere((r) => r.id == e.id);
    if (i >= 0) {
      _store.eventReviews[i] = review;
    } else {
      _store.eventReviews.insert(0, review);
    }
  }

  @override
  Future<void> publish(String eventId) async {
    await _store.latency();
    final e = _event(eventId);
    if (e.status != 'APPROVED') throw _conflict('Only approved events can be published');
    _replaceEvent(e.copyWith(status: 'PUBLISHED'));
    _store.capacity[eventId] = e.capacity;
    _store.checkedIn.putIfAbsent(eventId, () => 0);
    final d = _store.drafts[eventId];
    var n = 0;
    _store.events[eventId] = EventItem(
      id: eventId,
      title: e.title,
      organizerName: _org,
      organizerId: _store.currentUser?.id,
      category: d?.category ?? 'Technology',
      city: e.city,
      venue: d?.venue ?? e.city,
      address: d?.address,
      startsAt: d?.startsAt ?? e.startsAt,
      endsAt: d?.endsAt ?? e.startsAt,
      format: d?.format ?? 'IN_PERSON',
      description: d?.description ?? '',
      capacity: e.capacity,
      imageUrl: (d?.coverImage ?? '').isEmpty ? null : d!.coverImage,
      agenda: d == null ? const [] : _agendaOf(d),
      ticketTypes: [
        for (final t in d?.tickets ?? const <TicketTierDraft>[])
          TicketType(id: t.id ?? '$eventId-${n++}', name: t.name, price: t.price, capacity: t.capacity, remaining: t.capacity, cancellable: t.cancellable, perks: t.perks),
      ],
      speakers: [for (final s in d?.speakers ?? const <SpeakerDraft>[]) Speaker(id: s.name, name: s.name, bio: s.bio)],
      sponsors: [for (final s in d?.sponsors ?? const <String>[]) Sponsor(id: s, name: s)],
    );
  }

  /// The ticket types cannot hold more people than the event.
  void _checkCapacity(EventDraft d) {
    if (d.totalCapacity > 0 && d.totalCapacity < d.ticketCapacity) {
      throw _invalid('The ticket types hold ${d.ticketCapacity} people, more than the event capacity of ${d.totalCapacity}');
    }
  }

  /// The program as attendees and the Super Admin read it.
  static List<AgendaItem> _agendaOf(EventDraft d) => [
        for (var i = 0; i < d.agenda.length; i++)
          if (d.schedule.isNotEmpty)
            AgendaItem(
              id: 'ag-$i',
              title: d.agenda[i].title,
              startsAt: d.schedule[d.agenda[i].day.clamp(0, d.schedule.length - 1)].date
                  .add(Duration(minutes: d.agenda[i].minutes)),
              speaker: d.agenda[i].speaker.isEmpty ? null : d.agenda[i].speaker,
            ),
      ];

  /// New ticket types get their ids when saved, as the server does.
  EventDraft _withTierIds(EventDraft draft) {
    final saved = draft.copy();
    for (var i = 0; i < saved.tickets.length; i++) {
      final t = saved.tickets[i];
      if (t.id == null) {
        saved.tickets[i] = TicketTierDraft(id: _store.nextId('tt-'), name: t.name, price: t.price, capacity: t.capacity, cancellable: t.cancellable, perks: t.perks);
      }
    }
    return saved;
  }

  @override
  Future<EventDraft> eventDraft(String eventId) async {
    await _store.latency();
    _event(eventId);
    return (_store.drafts[eventId] ?? (throw _notFound('Event'))).copy();
  }

  @override
  Future<OrganizerEvent> updateEvent(String eventId, EventDraft draft, {bool submit = false}) async {
    await _store.latency();
    final e = _event(eventId);
    final level = editLevelFor(e.status);
    final stored = _store.drafts[eventId];
    if (level == EventEditLevel.none || stored == null) throw _conflict('This event cannot be edited in its current status');
    if (draft.title.trim().isEmpty) throw _invalid('Event title is required');
    if (level == EventEditLevel.limited) {
      if (submit) throw _conflict('This event is already approved');
      final problem = limitedEditProblem(stored, draft);
      if (problem != null) throw _conflict('Not editable after approval ($problem)');
    }
    if (submit && (draft.schedule.isEmpty || draft.tickets.isEmpty)) {
      throw _invalid('Add a schedule and at least one ticket type before submitting');
    }
    _checkCapacity(draft);
    final saved = _withTierIds(draft);
    _store.drafts[eventId] = saved;
    final status = level == EventEditLevel.full ? (submit ? 'PENDING_APPROVAL' : 'DRAFT') : e.status;
    final updated = _replaceEvent(e.copyWith(
        title: saved.title.trim(), city: saved.city, startsAt: saved.startsAt, status: status, capacity: saved.capacity));
    if (submit) _queueForReview(updated);
    // What attendees see follows the edit (new types, more seats, new text).
    final listed = _store.events[eventId];
    if (listed != null) {
      final types = [
        for (final t in saved.tickets)
          () {
            final old = listed.ticketTypes.where((x) => x.id == t.id).firstOrNull;
            final before = stored.tickets.where((x) => x.id == t.id).firstOrNull?.capacity ?? 0;
            return TicketType(
              id: t.id!,
              name: t.name,
              price: t.price,
              capacity: t.capacity,
              remaining: old == null ? t.capacity : old.remaining + (t.capacity - before),
              cancellable: t.cancellable,
              perks: t.perks,
            );
          }(),
      ];
      _store.events[eventId] = listed.copyWith(
          ticketTypes: types,
          description: saved.description,
          imageUrl: saved.coverImage.isEmpty ? null : saved.coverImage,
          capacity: saved.capacity,
          agenda: _agendaOf(saved));
      _store.capacity[eventId] = saved.capacity;
    }
    return updated;
  }

  @override
  Future<OrganizerEvent> createEvent(EventDraft draft, {required bool submit}) async {
    await _store.latency();
    if (draft.title.trim().isEmpty) throw _invalid('Event title is required');
    if (submit && (draft.schedule.isEmpty || draft.tickets.isEmpty)) {
      throw _invalid('Add a schedule and at least one ticket type before submitting');
    }
    _checkCapacity(draft);
    final e = OrganizerEvent(
      id: _store.nextId('ev-'),
      title: draft.title.trim(),
      city: draft.city,
      startsAt: draft.startsAt,
      status: submit ? 'PENDING_APPROVAL' : 'DRAFT',
      sold: 0,
      capacity: draft.capacity,
    );
    _store.drafts[e.id] = _withTierIds(draft);
    _store.eventOwner[e.id] = _org;
    _store.organizerEvents.insert(0, e);
    if (submit) _queueForReview(e);
    return e;
  }

  @override
  Future<List<VendorListing>> marketplace({String? query, String? category, String? eventId}) async {
    await _store.latency();
    final q = (query ?? '').trim().toLowerCase();
    final list = <VendorListing>[];
    for (final entry in _store.vendors.entries) {
      final id = entry.key;
      final v = entry.value;
      final active = (_store.services[id] ?? const <VendorService>[]).where((s) => s.active).toList();
      // Only verified execution companies with an active catalog are listed.
      if (_store.kyc[id]?.status != KycStatus.verified || active.isEmpty) continue;
      if (category != null && v.category != category) continue;
      if (q.isNotEmpty && !'${v.name} ${v.category} ${active.map((s) => s.name).join(' ')}'.toLowerCase().contains(q)) continue;
      list.add(VendorListing(
        id: id,
        companyName: v.name,
        category: v.category,
        city: v.city,
        verified: true,
        rating: _store.vendorAverage(id),
        reviewsCount: _store.vendorReviewCount(id),
        services: active,
        // Stand-in for AI-05 for the selected event.
        matchScore: eventId == null ? null : _store.matchScore[id] ?? 0.78 + ((id + eventId).hashCode.abs() % 21) / 100,
      ));
    }
    list.sort((a, b) => (b.matchScore ?? b.rating / 5).compareTo(a.matchScore ?? a.rating / 5));
    return list;
  }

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
    await _store.latency();
    if (vendorIds.isEmpty) throw _invalid('Invite at least one vendor');
    for (final id in vendorIds) {
      if (_store.kyc[id]?.status != KycStatus.verified) throw _forbidden('RFQs can only be sent to verified vendors');
    }
    if (budget <= 0 || requirements.trim().isEmpty) throw _invalid('Enter a budget and the requirements');
    final e = _event(eventId);
    final id = _store.nextId('rfq-');
    final rfq = Rfq(
      id: id,
      code: 'RFQ-2026-${id.substring(4).padLeft(4, '0')}',
      eventId: e.id,
      eventTitle: e.title,
      organizerName: _org,
      eventDate: e.startsAt,
      service: service,
      budget: budget,
      requirements: requirements.trim(),
      state: RfqState.open,
      deadline: deadline ?? DateTime.now().add(const Duration(days: 7)),
      items: items,
      invitedVendorIds: vendorIds,
      createdAt: DateTime.now(),
    );
    _store.rfqs.insert(0, rfq);
    for (final v in vendorIds) {
      _store.notify(v, NotificationType.rfqReceived, {'rfqId': rfq.id, 'organizerName': _org, 'service': service, 'eventTitle': e.title});
    }
    return rfq;
  }

  @override
  Future<List<Rfq>> rfqs() async {
    await _store.latency();
    return _store.rfqs.where((r) => r.organizerName == _org).toList();
  }

  @override
  Future<ServiceOrder> selectQuotation(String rfqId, String quotationId) async {
    await _store.latency();
    final rfq = _store.rfqs.where((r) => r.id == rfqId && r.organizerName == _org).firstOrNull ?? (throw _notFound('RFQ'));
    final chosen = rfq.quotations.where((q) => q.id == quotationId).firstOrNull ?? (throw _notFound('Quotation'));
    if (!rfq.canAward || chosen.status != QuotationStatus.pending) throw _conflict('Only a pending quotation of an open RFQ can be selected');
    final quotations = [
      for (final q in rfq.quotations)
        q.id == quotationId ? q.withStatus(QuotationStatus.accepted) : (q.status == QuotationStatus.pending ? q.withStatus(QuotationStatus.rejected) : q),
    ];
    final awarded = rfq.copyWith(state: RfqState.awarded, quotations: quotations);
    _store.replaceRfq(awarded);
    for (final q in rfq.quotations.where((q) => q.id != quotationId && q.status == QuotationStatus.pending)) {
      _store.notify(q.vendorId, NotificationType.quoteLost, {'rfqId': rfq.id, 'service': rfq.service, 'eventTitle': rfq.eventTitle});
    }
    final order = _store.orderFor(awarded, chosen.withStatus(QuotationStatus.accepted), id: _store.nextId('ord-'), at: DateTime.now());
    _store.serviceOrders.insert(0, order);
    _store.notify(order.vendorId, NotificationType.quoteAccepted, {'rfqId': rfq.id, 'service': rfq.service, 'eventTitle': rfq.eventTitle});
    _store.notify(order.vendorId, NotificationType.serviceOrderCreated, {
      'serviceOrderId': order.id,
      'orderCode': order.code,
      'rfqId': order.rfqId,
      'organizerName': order.organizerName,
      'eventTitle': order.eventTitle,
    });
    return order;
  }

  Iterable<ServiceOrder> get _orders => _store.serviceOrders.where((o) => o.organizerName == _org);

  @override
  Future<List<ServiceOrder>> serviceOrders() async {
    await _store.latency();
    return _orders.toList();
  }

  @override
  Future<ServiceOrder> serviceOrder(String id) async {
    await _store.latency();
    return _orders.where((o) => o.id == id).firstOrNull ?? (throw _notFound('Service order'));
  }

  @override
  Future<ServiceOrder> cancelServiceOrder(String id, {required String reason}) async {
    final o = await serviceOrder(id);
    if (!o.status.organizerCanCancel) throw _conflict('This order can no longer be cancelled');
    if (reason.trim().isEmpty) throw _invalid('A reason is required');
    final cancelled = _store.replaceOrder(o.withStatus(ServiceOrderStatus.cancelled, note: reason.trim()));
    _store.notifyOrder(cancelled, toVendor: true);
    return cancelled;
  }

  @override
  Future<CheckInResult> checkIn(String eventId, {String? qrToken, String? ticketCode}) async {
    await _store.latency();
    for (final booking in _store.bookings.where((b) => b.eventId == eventId)) {
      for (final t in booking.tickets) {
        final matches = (qrToken != null && qrToken.isNotEmpty && t.qrToken == qrToken) ||
            (ticketCode != null && t.code.toUpperCase() == ticketCode.trim().toUpperCase());
        if (!matches) continue;
        final info = (holder: t.holderName, type: t.ticketTypeName, code: t.code);
        if (t.status == TicketStatus.used) {
          return CheckInResult(
              outcome: CheckInOutcome.duplicate, holderName: info.holder, ticketTypeName: info.type, ticketCode: info.code, reason: 'ALREADY_USED');
        }
        if (t.status != TicketStatus.confirmed) break;
        _store.replaceBooking(booking.copyWith(
          tickets: [for (final x in booking.tickets) x.id == t.id ? x.copyWith(status: TicketStatus.used) : x],
        ));
        _store.bumpAttendance(eventId);
        return CheckInResult(outcome: CheckInOutcome.success, holderName: info.holder, ticketTypeName: info.type, ticketCode: info.code);
      }
    }
    return const CheckInResult(outcome: CheckInOutcome.invalid, reason: 'FORGED');
  }

  @override
  Stream<AttendanceSnapshot> watchAttendance(String eventId) => _store.attendance(eventId);

  @override
  Future<List<AttendeeRecord>> attendees({String? eventId}) async {
    await _store.latency();
    final mine = _mine.map((e) => e.id).toSet();
    return [
      for (final b in _store.bookings.where((b) => mine.contains(b.eventId) && (eventId == null || b.eventId == eventId)))
        for (final t in b.tickets.where((t) => t.status == TicketStatus.confirmed || t.status == TicketStatus.used))
          AttendeeRecord(
            id: t.id,
            code: t.code,
            holderName: t.holderName,
            eventId: b.eventId,
            eventTitle: b.eventTitle,
            tierName: t.ticketTypeName,
            seat: t.seat,
            status: t.status,
          ),
    ];
  }

  /// The website's AI planner package (INITIAL_AI_LOGISTICS_ITEMS), scaled
  /// by the number of attendees as `AiPlannerView.handleGeneratePlan` does.
  @override
  Future<List<LogisticsItem>> logisticsPlan(LogisticsRequest request) async {
    await _store.latency();
    if (request.attendees < 1) throw _invalid('Enter the expected number of attendees');
    final m = max(0.8, request.attendees / 500);
    final ar = request.language == 'ar';
    return [
      for (final i in _logisticsBase)
        LogisticsItem(
          id: i.id,
          category: i.category,
          name: ar ? _logisticsAr[i.id]!.$1 : i.name,
          quantity: i.unit.contains('Pax') ? request.attendees : max(1, (i.quantity * (m > 1.5 ? 1.5 : 1)).round()),
          unit: ar ? _logisticsAr[i.id]!.$2 : i.unit,
          specs: ar ? _logisticsAr[i.id]!.$3 : i.specs,
          costMin: (i.costMin * m).round(),
          costMax: (i.costMax * m).round(),
          selected: i.selected,
        ),
    ];
  }
}

/// The website's Arabic names, units and specs (`nameAr`, `unitAr`, `specsAr`).
const _logisticsAr = {
  'log-1': ('نظام صوتي متكامل Line Array (500-1000 فرد)', 'طقم متكامل', 'برجين لاين أري، صب ووفرز، ميكسر ديجيتال 32 قناة، 6 مايكات وايرلس، مهندس صوت مقيم.'),
  'log-2': ('هيكل ترَس إضاءة مسرح مع إضاءة موجهة', 'هيكل ترَس كامل', 'ترس 12م، 8 إضاءات بيم متحركة، 12 بار ليد، إضاءة بروفايل دافئة للمتحدثين، لوحة DMX.'),
  'log-3': ('شاشة ليد خلفية فائقة الوضوح P2.6 (6م × 3.5م)', 'شاشة 21 متر مربع', 'شاشة P2.6 داخلية، معالج فيديو 4K، سويتش تبديل فوري، مشغل فيديو مخصص.'),
  'log-4': ('إنتاج تصوير 4K متعدد الكاميرات وتغطية فوتوغرافية', 'طاقم كامل (يومان)', '3 كاميرات 4K سوني، مرسلات وايرلس، مصور جيمبل، مصور فوتوغرافي، فيديو ملخص يومي.'),
  'log-5': ('منصة طباعة بطاقات رقمية فورية بتقنية QR الحرارية', 'محطات عمل', '3 طابعات بطاقات حرارية فائقة السرعة، شرائط مخصصة، قارئات باركود، 3 مسؤولات استقبال.'),
  'log-6': ('استراحات قهوة فاخرة وبوفيه غداء', 'فرد / اليوم', 'إفطار صباحي، محطة قهوة إسبريسو وشاي، بوفيه غداء ساخن، طاقم خدمة وضيافة.'),
};

const _logisticsBase = [
  LogisticsItem(
      id: 'log-1',
      category: 'Sound & Audio',
      name: 'Line Array PA Sound System (500-1000 pax)',
      quantity: 2,
      unit: 'Complete Set',
      costMin: 35000,
      costMax: 50000,
      specs: '2x Active Line Array towers, subwoofers, 32-ch digital mixer, 6x UHF wireless handheld mics, FOH sound engineer.'),
  LogisticsItem(
      id: 'log-2',
      category: 'Stage & Lighting',
      name: 'Dynamic Stage Lighting Truss & Keylights',
      quantity: 1,
      unit: 'Full Truss Rig',
      costMin: 25000,
      costMax: 40000,
      specs: '12m front truss, 8x beam moving heads, 12x LED par wash, warm profile keylights for speaker podium, DMX console.'),
  LogisticsItem(
      id: 'log-3',
      category: 'Visual & LED Screens',
      name: 'P2.6 High-Definition Backdrop LED Screen (6m x 3.5m)',
      quantity: 1,
      unit: '21 sqm Screen',
      costMin: 45000,
      costMax: 65000,
      specs: 'P2.6 indoor curveable die-cast cabinets, 4K video processor, live seamless switching, video operator.'),
  LogisticsItem(
      id: 'log-4',
      category: 'Photography & Live Stream',
      name: 'Multi-Camera 4K Live Production & Photography',
      quantity: 1,
      unit: 'Full Crew (2 Days)',
      costMin: 22000,
      costMax: 32000,
      specs: '3x Sony FX3 4K cameras, wireless HDMI transmitters, gimbal operator, event photographer, same-day highlight reel.'),
  LogisticsItem(
      id: 'log-5',
      category: 'Badges & Gate Registration',
      name: 'Digital Badging Desk with Fast QR Thermal Printing',
      quantity: 3,
      unit: 'Workstations',
      costMin: 12000,
      costMax: 18000,
      specs: '3x High-speed thermal badge printers, customized lanyard badges, barcode scanners, 3 trained hostesses.'),
  LogisticsItem(
      id: 'log-6',
      category: 'Catering & Hospitality',
      name: 'Executive Coffee Breaks & Buffet',
      quantity: 500,
      unit: 'Pax / Day',
      costMin: 75000,
      costMax: 110000,
      specs: 'Morning continental breakfast, premium espresso & tea station, lunch buffet with hot main dishes, waitstaff.',
      selected: false),
];

/// A rule-based stand-in for the AI service: it fills the same five slots
/// and asks for what is missing, in English or Arabic.
class MockAiRepository implements AiRepository {
  final _store = MockStore.instance;
  final Map<String, String> _slots = {};

  static const _domains = {
    'Technology': ['tech', 'technology', 'ai', 'llm', 'تقني', 'تكنولوجيا', 'برمجة', 'ذكاء'],
    'Design & Creativity': ['design', 'ux', 'تصميم'],
    'Business & Entrepreneurship': ['startup', 'pitch', 'business', 'ريادة', 'ستارت', 'أعمال'],
    'Music & Entertainment': ['music', 'concert', 'festival', 'موسيقى', 'حفل', 'مهرجان'],
    'Health & Wellness': ['yoga', 'health', 'wellness', 'يوغا', 'صحة'],
    'Science & Research': ['science', 'quantum', 'research', 'علوم', 'بحث'],
    'Networking & Community': ['networking', 'founders', 'breakfast', 'تواصل'],
  };
  static const _cities = {
    'Cairo': ['cairo', 'القاهرة'],
    'Giza': ['giza', 'الجيزة'],
    'Alexandria': ['alexandria', 'alex', 'الإسكندرية', 'اسكندرية'],
  };
  static const _formats = {
    'ONLINE': ['online', 'أونلاين', 'اونلاين'],
    'HYBRID': ['hybrid', 'هجين'],
    'IN_PERSON': ['in person', 'in-person', 'حضوري'],
  };

  String? _find(Map<String, List<String>> table, String text) {
    for (final entry in table.entries) {
      if (entry.value.any((w) => RegExp('(^|[^a-z])${RegExp.escape(w)}').hasMatch(text))) return entry.key;
    }
    return null;
  }

  @override
  Future<AiReply> chat(String message, {List<ChatMessage> history = const [], Map<String, String> slots = const {}, String? language}) async {
    await _store.latency();
    final text = message.toLowerCase();
    final arabic = language == 'ar' || RegExp(r'[؀-ۿ]').hasMatch(message);
    String t(String en, String ar) => arabic ? ar : en;
    bool has(List<String> words) => words.any(text.contains);

    switch (_store.currentUser?.role) {
      case UserRole.organizer:
        return _organizer(text, t, has);
      case UserRole.vendor:
        return _vendor(t, has);
      case UserRole.superAdmin:
        return _admin(t, has);
      default:
        return _attendee(text, arabic);
    }
  }

  Future<AiReply> _organizer(String text, String Function(String, String) t, bool Function(List<String>) has) async {
    final gate = _gateHelp(t, has);
    if (gate != null) return gate;
    if (has(['vendor', 'sound', 'light', 'stage', 'screen', 'led', 'badge', 'مورد', 'صوت', 'إضاءة', 'اضاءة', 'مسرح', 'شاش', 'بطاقات'])) {
      final category = has(['light', 'stage', 'إضاءة', 'اضاءة', 'مسرح'])
          ? 'Stage & Lighting'
          : has(['screen', 'led', 'شاش'])
              ? 'Visual & LED Screens'
              : has(['badge', 'بطاقات'])
                  ? 'Badges & Gate Registration'
                  : has(['sound', 'صوت'])
                      ? 'Sound & Audio'
                      : null;
      final vendors = await MockOrganizerRepository().marketplace(category: category, eventId: '1');
      return AiReply(
        text: vendors.isEmpty
            ? t('No verified vendors match that yet.', 'لا يوجد مورّدون موثّقون يطابقون طلبك حاليًا.')
            : t('Top verified vendors for your next event, ranked by match:', 'أفضل المورّدين الموثّقين لفعاليتك القادمة، مرتبين حسب التطابق:'),
        vendors: vendors.take(3).toList(),
      );
    }
    if (has(['price', 'ticket', 'سعر', 'تذكرة', 'تذاكر'])) {
      final prices = _store.events.values.expand((e) => e.ticketTypes).map((x) => x.price).where((p) => p > 0).toList()..sort();
      final mid = prices.isEmpty ? 200 : prices[prices.length ~/ 2];
      return AiReply(
        text: t(
          'Similar events on Eviq price a regular ticket around $mid EGP. A common setup: Student ~50% lower with a small quota, Regular at $mid EGP, and VIP about 2.5x with cancellation allowed.',
          'الفعاليات المشابهة على Eviq تسعّر التذكرة العادية بنحو $mid جنيه. توزيع شائع: تذكرة طلاب أقل بنحو 50% بكمية محدودة، وRegular بـ $mid جنيه، وVIP بنحو 2.5 ضعف مع إمكانية الإلغاء.',
        ),
      );
    }
    if (has(['description', 'describe', 'وصف', 'اكتب'])) {
      return AiReply(
        text: t(
          'Draft: "A one-day gathering of engineers, founders and investors with keynotes on applied AI, hands-on workshops and curated networking." Edit it to match your agenda before submitting.',
          'مسودة: «يوم يجمع المهندسين والمؤسسين والمستثمرين، مع كلمات رئيسية عن تطبيقات الذكاء الاصطناعي، وورش عمل تطبيقية، وجلسات تواصل منظمة.» عدّلها لتطابق جدولك قبل الإرسال.',
        ),
      );
    }
    final pending = _store.organizerEvents.where((e) => e.status == 'PENDING_APPROVAL').length;
    return AiReply(
      text: t(
        'I can find vendors for your event, suggest ticket prices, draft a description or help at the gate. You have $pending event(s) waiting for Super Admin approval.',
        'أستطيع أن أقترح مورّدين لفعاليتك، أو أسعار التذاكر، أو أكتب وصف الفعالية، أو أساعدك عند البوابة. لديك $pending فعالية بانتظار موافقة المشرف.',
      ),
    );
  }

  Future<AiReply> _vendor(String Function(String, String) t, bool Function(List<String>) has) async {
    final me = _store.currentUser?.id ?? MockStore.vendorId;
    final open = _store.rfqs
        .where((r) => r.invitedVendorIds.contains(me) && r.canAward && !r.quotations.any((q) => q.vendorId == me))
        .toList();
    if (has(['kyc', 'verif', 'توثيق', 'مستند'])) {
      final status = _store.kyc[me]?.status ?? KycStatus.unverified;
      return AiReply(
        text: switch (status) {
          KycStatus.verified => t('Your company is verified — you can quote on any open RFQ.', 'شركتك موثّقة، ويمكنك التسعير على أي طلب مفتوح.'),
          KycStatus.pending => t('Your documents are with the Super Admin for review.', 'مستنداتك لدى المشرف العام للمراجعة.'),
          _ => t('Upload your Commercial Register and Tax Card in the KYC tab, then submit for review.',
              'ارفع السجل التجاري والبطاقة الضريبية من تبويب التوثيق، ثم أرسلها للمراجعة.'),
        },
      );
    }
    if (has(['price', 'quote', 'سعر', 'عرض', 'تسعير']) && open.isNotEmpty) {
      final r = open.first;
      return AiReply(
        text: t(
          'For ${r.code} (${r.eventTitle}) the organizer budget is ${r.budget} EGP. Quotes that land 5–10% under budget with clear line items win most often: aim for about ${(r.budget * 0.92).round()} EGP.',
          'في ${r.code} (${r.eventTitle}) ميزانية المنظّم ${r.budget} جنيه. العروض الأقل من الميزانية بـ 5–10% مع بنود واضحة هي الأكثر قبولًا: استهدف نحو ${(r.budget * 0.92).round()} جنيه.',
        ),
      );
    }
    return AiReply(
      text: open.isEmpty
          ? t('No new RFQs right now. Keep your services catalog active so organizers can find you.', 'لا توجد طلبات جديدة الآن. أبقِ كتالوج خدماتك مفعّلًا ليجدك المنظّمون.')
          : t(
              'You have ${open.length} new RFQ(s): ${open.map((r) => '${r.eventTitle} (${r.budget} EGP)').join(', ')}. Ask me to suggest a price.',
              'لديك ${open.length} طلبات جديدة: ${open.map((r) => '${r.eventTitle} (${r.budget} جنيه)').join('، ')}. اطلب مني اقتراح سعر.',
            ),
    );
  }

  /// Help for the organizer while scanning tickets at the gate.
  AiReply? _gateHelp(String Function(String, String) t, bool Function(List<String>) has) {
    if (has(['duplicate', 'twice', 'already used', 'مرتين', 'مستخدمة'])) {
      return AiReply(
        text: t(
          '"Already checked in" means this ticket entered before. Do not admit again — check the holder name on the pass and the booking with the attendee.',
          '«سُجّل دخوله من قبل» تعني أن التذكرة دخلت سابقًا. لا تسمح بالدخول مرة أخرى، وراجع اسم الحاضر والحجز معه.',
        ),
      );
    }
    if (has(['camera', 'scan', 'كاميرا', 'مسح'])) {
      return AiReply(
        text: t(
          'If the camera cannot read a code, raise the attendee screen brightness, turn on the torch, or use Manual entry with the ticket ID printed under the QR.',
          'إذا لم تقرأ الكاميرا الرمز: ارفع سطوع شاشة الحاضر، أو شغّل الفلاش، أو استخدم الإدخال اليدوي برقم التذكرة المكتوب تحت الرمز.',
        ),
      );
    }
    if (has(['checked in', 'check-in', 'attendance', 'حضور', 'دخول'])) {
      final live = _store.organizerEvents.where((e) => e.canScan);
      final counts = live.map((e) => '${e.title}: ${_store.checkedIn[e.id] ?? 0}/${_store.capacity[e.id] ?? e.capacity}');
      return AiReply(text: t('Live check-ins — ${counts.join(' · ')}.', 'الحضور المسجّل الآن — ${counts.join(' · ')}.'));
    }
    return null;
  }

  Future<AiReply> _admin(String Function(String, String) t, bool Function(List<String>) has) async {
    final pendingEvents = _store.eventReviews.where((e) => e.isPending).toList();
    final pendingKyc = _store.kyc.entries.where((e) => e.value.status == KycStatus.pending).map((e) => _store.vendorName(e.key)).toList();
    if (has(['kyc', 'vendor', 'توثيق', 'مورد'])) {
      return AiReply(
        text: pendingKyc.isEmpty
            ? t('No vendors are waiting for KYC review.', 'لا يوجد مورّدون بانتظار مراجعة التوثيق.')
            : t('${pendingKyc.length} vendor(s) waiting for KYC: ${pendingKyc.join(', ')}.', '${pendingKyc.length} مورّدين بانتظار التوثيق: ${pendingKyc.join('، ')}.'),
      );
    }
    if (has(['event', 'approv', 'فعالي', 'موافق'])) {
      final flagged = pendingEvents.where((e) => e.speakers == 0).map((e) => e.title).toList();
      return AiReply(
        text: t(
          '${pendingEvents.length} event(s) waiting for approval.${flagged.isEmpty ? '' : ' Check first: ${flagged.join(', ')} — no speakers listed.'}',
          '${pendingEvents.length} فعاليات بانتظار الموافقة.${flagged.isEmpty ? '' : ' راجع أولًا: ${flagged.join('، ')} — لا يوجد متحدثون.'}',
        ),
      );
    }
    return AiReply(
      text: t(
        'Today: ${pendingEvents.length} event approval(s) and ${pendingKyc.length} KYC review(s) waiting. Ask me about either queue.',
        'اليوم: ${pendingEvents.length} موافقات فعاليات و${pendingKyc.length} مراجعات توثيق بالانتظار. اسألني عن أيٍّ منهما.',
      ),
    );
  }

  AiReply _attendee(String text, bool arabic) {
    final domain = _find(_domains, text);
    final city = _find(_cities, text);
    final format = _find(_formats, text);
    if (domain != null) _slots['domain'] = domain;
    if (city != null) _slots['city'] = city;
    if (format != null) _slots['format'] = format;
    if (text.contains('free') || text.contains('مجان')) _slots['budget'] = '0';
    final budget = RegExp(r'(\d{2,6})').firstMatch(text)?.group(1);
    if (budget != null) _slots['budget'] = budget;
    if (text.contains('weekend') || text.contains('الويكند') || text.contains('نهاية الأسبوع')) _slots['date'] = 'This weekend';
    if (text.contains('next month') || text.contains('الشهر القادم')) _slots['date'] = 'Next month';

    if (!_slots.containsKey('domain')) {
      return AiReply(
        text: arabic
            ? 'ما المجال الذي يهمك؟ تقنية، تصميم، ريادة أعمال، موسيقى أم صحة؟'
            : 'Which field interests you — tech, design, business, music or wellness?',
        slots: Map.of(_slots),
      );
    }
    if (!_slots.containsKey('city')) {
      return AiReply(
        text: arabic ? 'في أي مدينة؟ القاهرة، الجيزة أم الإسكندرية؟' : 'Which city — Cairo, Giza or Alexandria?',
        slots: Map.of(_slots),
      );
    }

    final maxPrice = int.tryParse(_slots['budget'] ?? '');
    final now = DateTime.now();
    final matches = _store.events.values
        .where((e) => e.endsAt.isAfter(now) && e.status == 'PUBLISHED')
        .where((e) => e.category == _slots['domain'])
        .where((e) => e.city == _slots['city'])
        .where((e) => maxPrice == null || e.minPrice <= maxPrice)
        .where((e) => !_slots.containsKey('format') || e.format == _slots['format'])
        .toList();

    return AiReply(
      text: matches.isEmpty
          ? (arabic ? 'لم أجد فعاليات مطابقة. جرّب ميزانية أعلى أو مدينة أخرى.' : 'No matching events yet. Try a higher budget or another city.')
          : (arabic ? 'وجدت ${matches.length} فعالية مناسبة:' : 'I found ${matches.length} matching event(s):'),
      slots: Map.of(_slots),
      events: matches,
    );
  }
}

class MockVendorRepository implements VendorRepository {
  final _store = MockStore.instance;
  String get _me => _store.currentUser?.id ?? MockStore.vendorId;
  VendorKyc get _kyc => _store.kyc[_me] ?? const VendorKyc(status: KycStatus.unverified, documents: {});

  /// RFQs this vendor was invited to, with its own quotation only.
  Iterable<Rfq> get _mine => _store.rfqs.where((r) => r.invitedVendorIds.contains(_me)).map(_asSeenByMe);

  Rfq _asSeenByMe(Rfq r) {
    final mine = r.quotations.where((q) => q.vendorId == _me).firstOrNull;
    return Rfq(
      id: r.id,
      code: r.code,
      eventId: r.eventId,
      eventTitle: r.eventTitle,
      organizerName: r.organizerName,
      eventDate: r.eventDate,
      service: r.service,
      budget: r.budget,
      requirements: r.requirements,
      state: r.state,
      deadline: r.deadline,
      items: r.items,
      invitedVendorIds: [_me],
      quote: mine,
      matchScore: r.matchScore ?? _store.matchScore[_me],
      matchReasons: r.matchReasons,
      city: r.city,
      expectedAttendees: r.expectedAttendees,
      createdAt: r.createdAt,
      organizerEmail: r.organizerEmail,
      organizerPhone: r.organizerPhone,
    );
  }

  List<VendorService> get _services => _store.services.putIfAbsent(_me, () => []);

  @override
  Future<VendorStats> stats() async {
    await _store.latency();
    final mine = _mine.toList();
    final quotes = [for (final r in mine) if (r.quote != null) r.quote!];
    final extra = _store.vendorStatsExtra[_me];
    final orders = _store.serviceOrders.where((o) => o.vendorId == _me).toList();
    final decided = quotes.where((q) => q.status != QuotationStatus.pending).length;
    return VendorStats(
      newRfqs: mine.where((r) => r.status == RfqStatus.newRequest).length,
      acceptedQuotes: mine.where((r) => r.status == RfqStatus.accepted).length,
      rating: _store.vendorAverage(_me),
      activeOrders: orders.where((o) => o.status.isActive).length,
      pendingQuotes: quotes.where((q) => q.status == QuotationStatus.pending).length,
      totalQuotes: quotes.length,
      pipelineValue: quotes.fold(0, (sum, q) => sum + q.total),
      // The website hard-codes these for its demo company; a new company
      // gets them from what it actually has.
      winRatePercent: extra?.winRate ?? (decided == 0 ? 0 : (100 * quotes.where((q) => q.status == QuotationStatus.accepted).length / decided).round()),
      deliveredProjects: extra?.deliveredProjects ?? orders.where((o) => o.status == ServiceOrderStatus.completed).length,
      totalEarnings: extra?.totalEarnings ?? orders.fold(0, (sum, o) => sum + o.paidAmount),
      onTimeRate: extra?.onTimeRate ?? 0,
      responseRate: extra?.responseRate ?? 0,
      reviewsCount: extra?.reviewsCount ?? _store.vendorReviewCount(_me),
    );
  }

  VendorProfile _defaultProfile() {
    final me = _store.allUsers.where((u) => u.id == _me).firstOrNull;
    final v = _store.vendors[_me];
    final kyc = _kyc;
    return VendorProfile(
      name: v?.name ?? me?.organizationName ?? me?.name ?? '',
      nameAr: v?.name ?? '',
      categories: [if (v != null && v.category.isNotEmpty) v.category],
      categoriesAr: [if (v != null && v.category.isNotEmpty) v.category],
      cities: [if (v != null && v.city.isNotEmpty) v.city],
      phone: me?.phone ?? '',
      email: me?.email ?? '',
      crNumber: kyc.documents[KycDocType.commercialRegister]?.docNumber ?? '',
      taxNumber: kyc.documents[KycDocType.taxCard]?.docNumber ?? '',
      kycSubmittedAt: _store.kycInfo[_me]?.submittedAt,
    );
  }

  @override
  Future<VendorProfile> profile() async {
    await _store.latency();
    final base = _store.vendorProfiles[_me] ?? _defaultProfile();
    final orders = _store.serviceOrders.where((o) => o.vendorId == _me);
    // Ratings follow the live reviews; the website's other figures are fixed
    // for the demo company.
    return VendorProfile(
      name: base.name,
      nameAr: base.nameAr,
      tagline: base.tagline,
      taglineAr: base.taglineAr,
      bio: base.bio,
      bioAr: base.bioAr,
      logoUrl: base.logoUrl,
      coverUrl: base.coverUrl,
      categories: base.categories,
      categoriesAr: base.categoriesAr,
      cities: base.cities,
      address: base.address,
      addressAr: base.addressAr,
      phone: base.phone,
      email: base.email,
      website: base.website,
      establishedYear: base.establishedYear,
      crNumber: _kyc.documents[KycDocType.commercialRegister]?.docNumber ?? base.crNumber,
      taxNumber: _kyc.documents[KycDocType.taxCard]?.docNumber ?? base.taxNumber,
      kycSubmittedAt: base.kycSubmittedAt,
      kycReviewedAt: base.kycReviewedAt,
      averageRating: _store.vendorAverage(_me),
      totalReviews: _store.vendorReviewCount(_me),
      completedOrders: _store.vendorStatsExtra[_me]?.deliveredProjects ?? orders.where((o) => o.status == ServiceOrderStatus.completed).length,
      activeOrders: orders.where((o) => o.status.isActive).length,
      totalEarnings: _store.vendorStatsExtra[_me]?.totalEarnings ?? orders.fold(0, (sum, o) => sum + o.paidAmount),
      responseRate: _store.vendorStatsExtra[_me]?.responseRate ?? 0,
      onTimeRate: _store.vendorStatsExtra[_me]?.onTimeRate ?? 0,
      isAvailable: base.isAvailable,
      gallery: base.gallery,
    );
  }

  @override
  Future<VendorProfile> updateProfile(VendorProfile next) async {
    await _store.latency();
    if (next.name.trim().isEmpty) throw _invalid('Company name is required');
    final cur = _store.vendorProfiles[_me] ?? _defaultProfile();
    _store.vendorProfiles[_me] = cur.copyWith(
      name: next.name.trim(),
      nameAr: next.nameAr.trim(),
      tagline: next.tagline.trim(),
      taglineAr: next.taglineAr.trim(),
      bio: next.bio.trim(),
      bioAr: next.bioAr.trim(),
      logoUrl: next.logoUrl.trim(),
      coverUrl: next.coverUrl.trim(),
      address: next.address.trim(),
      addressAr: next.addressAr.trim(),
      phone: next.phone.trim(),
      email: next.email.trim(),
      website: next.website.trim(),
      isAvailable: next.isAvailable,
    );
    final v = _store.vendors[_me];
    if (v != null) _store.vendors[_me] = (name: next.name.trim(), category: v.category, city: v.city);
    return profile();
  }

  @override
  Future<VendorPayoutSettings> payoutSettings() async {
    await _store.latency();
    return _store.payoutSettings[_me] ?? const VendorPayoutSettings();
  }

  @override
  Future<VendorPayoutSettings> savePayoutSettings(VendorPayoutSettings next) async {
    await _store.latency();
    if (next.bankName.trim().isEmpty || next.accountHolderName.trim().isEmpty || next.iban.trim().isEmpty || next.swiftCode.trim().isEmpty) {
      throw _invalid('Bank name, account holder, IBAN and SWIFT code are required');
    }
    return _store.payoutSettings[_me] = next;
  }

  @override
  Future<VendorKyc> myKyc() async {
    await _store.latency();
    return _kyc;
  }

  @override
  Future<VendorKyc> uploadKycDocument(KycDocType type, {required String filePath, required String fileName, required int sizeBytes}) async {
    await _store.latency();
    if (!_kyc.editable) throw _conflict('Documents are locked while under review');
    final docs = Map.of(_kyc.documents)..[type] = KycDocument(type: type, fileName: fileName, sizeBytes: sizeBytes, uploadedAt: DateTime.now());
    return _store.kyc[_me] = VendorKyc(status: _kyc.status, documents: docs, rejectionReason: _kyc.rejectionReason);
  }

  @override
  Future<VendorKyc> submitKyc({String? crNumber, String? taxNumber}) async {
    await _store.latency();
    if (!_kyc.editable) throw _conflict('Documents are locked while under review');
    if (!_kyc.hasAllDocuments) throw _invalid('Upload both documents first');
    final docs = Map.of(_kyc.documents);
    KycDocument withNumber(KycDocument d, String? n) => n == null || n.trim().isEmpty
        ? d
        : KycDocument(type: d.type, fileName: d.fileName, sizeBytes: d.sizeBytes, uploadedAt: d.uploadedAt, url: d.url, docNumber: n.trim());
    docs[KycDocType.commercialRegister] = withNumber(docs[KycDocType.commercialRegister]!, crNumber);
    docs[KycDocType.taxCard] = withNumber(docs[KycDocType.taxCard]!, taxNumber);
    _store.kyc[_me] = VendorKyc(status: _kyc.status, documents: docs, rejectionReason: _kyc.rejectionReason);
    final me = _store.allUsers.where((u) => u.id == _me).firstOrNull;
    _store.kycInfo[_me] = (contact: me?.name ?? '', email: me?.email ?? '', phone: me?.phone ?? '', submittedAt: DateTime.now(), established: null, reviewedAt: null);
    for (final id in _store.adminIds) {
      _store.notify(id, NotificationType.kycSubmitted, {'vendorId': _me, 'vendorName': _store.vendorName(_me)});
    }
    return _store.kyc[_me] = VendorKyc(status: KycStatus.pending, documents: _kyc.documents);
  }

  @override
  Future<List<Rfq>> rfqs() async {
    await _store.latency();
    return _mine.toList();
  }

  @override
  Future<Rfq> rfq(String id) async {
    await _store.latency();
    return _mine.where((r) => r.id == id).firstOrNull ?? (throw _notFound('RFQ'));
  }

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
    await _store.latency();
    if (_kyc.status != KycStatus.verified) throw _forbidden('Your company must be KYC verified to submit quotes');
    final rfq = _store.rfqs.where((r) => r.id == rfqId && r.invitedVendorIds.contains(_me)).firstOrNull ?? (throw _notFound('RFQ'));
    if (!rfq.canAward || rfq.quotations.any((q) => q.vendorId == _me)) throw _conflict('This RFQ is no longer open');
    if (items.isEmpty || items.any((i) => i.name.trim().isEmpty || i.quantity <= 0 || i.unitPrice <= 0)) {
      throw _invalid('Add at least one item with a quantity and a price');
    }
    final total = items.fold<int>(0, (sum, i) => sum + i.lineTotal); // computed here, not trusted from the form
    final quote = Quotation(
      id: _store.nextId('quot_'),
      rfqId: rfq.id,
      vendorId: _me,
      vendorName: _store.vendorName(_me),
      items: items,
      total: total,
      validUntil: validUntil,
      terms: terms,
      scope: scope,
      durationDays: durationDays,
      depositPercent: depositPercent,
      status: QuotationStatus.pending,
      submittedAt: DateTime.now(),
      matchScore: _store.matchScore[_me],
      vendorRating: _store.vendorAverage(_me),
    );
    _store.replaceRfq(rfq.copyWith(state: RfqState.quoted, quotations: [...rfq.quotations, quote]));
    _store.notify(_store.organizerUserId(rfq.organizerName), NotificationType.quoteReceived, {
      'rfqId': rfq.id,
      'vendorName': quote.vendorName,
      'service': rfq.service,
      'eventTitle': rfq.eventTitle,
      'total': total,
    });
    return _mine.firstWhere((r) => r.id == rfqId);
  }

  @override
  Future<void> withdrawQuote(String rfqId) async {
    await _store.latency();
    final rfq = _store.rfqs.where((r) => r.id == rfqId && r.invitedVendorIds.contains(_me)).firstOrNull ?? (throw _notFound('RFQ'));
    final mine = rfq.quotations.where((q) => q.vendorId == _me).firstOrNull ?? (throw _notFound('Quotation'));
    if (mine.status != QuotationStatus.pending) throw _conflict('Only a pending quotation can be withdrawn');
    final left = rfq.quotations.where((q) => q.id != mine.id).toList();
    _store.replaceRfq(rfq.copyWith(state: left.isEmpty ? RfqState.open : RfqState.quoted, quotations: left));
  }

  Iterable<ServiceOrder> get _myOrders => _store.serviceOrders.where((o) => o.vendorId == _me);

  @override
  Future<List<ServiceOrder>> serviceOrders() async {
    await _store.latency();
    return _myOrders.toList();
  }

  @override
  Future<ServiceOrder> serviceOrder(String id) async {
    await _store.latency();
    return _myOrders.where((o) => o.id == id).firstOrNull ?? (throw _notFound('Service order'));
  }

  Future<ServiceOrder> _move(String id, bool Function(ServiceOrderStatus) allowed, ServiceOrderStatus next) async {
    final o = await serviceOrder(id);
    if (!allowed(o.status)) throw _conflict('Not allowed in the current status');
    final moved = _store.replaceOrder(o.withStatus(next));
    _store.notifyOrder(moved, toVendor: false);
    return moved;
  }

  @override
  Future<ServiceOrder> acceptServiceOrder(String id) => _move(id, (s) => s.vendorCanAccept, ServiceOrderStatus.accepted);

  @override
  Future<ServiceOrder> startServiceOrder(String id) => _move(id, (s) => s.vendorCanStart, ServiceOrderStatus.inProgress);

  @override
  Future<ServiceOrder> completeServiceOrder(String id) => _move(id, (s) => s.vendorCanComplete, ServiceOrderStatus.completed);

  @override
  Future<List<VendorService>> services() async {
    await _store.latency();
    return List.of(_services);
  }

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
    await _store.latency();
    _checkService(name, fromPrice, maxPrice, turnaroundDays);
    final svc = VendorService(
        id: _store.nextId('srv_'),
        name: name.trim(),
        nameAr: nameAr.trim(),
        category: category.isEmpty ? (_store.vendors[_me]?.category ?? '') : category,
        description: description.trim(),
        fromPrice: fromPrice,
        maxPrice: maxPrice,
        unitLabel: unitLabel == null || unitLabel.trim().isEmpty ? null : unitLabel.trim(),
        pricingModel: pricingModel,
        turnaroundDays: turnaroundDays,
        features: [for (final f in features) if (f.trim().isNotEmpty) f.trim()],
        imageUrl: imageUrl.trim(),
        active: true);
    _services.add(svc);
    return svc;
  }

  void _checkService(String name, int fromPrice, int? maxPrice, int? turnaroundDays) {
    if (name.trim().isEmpty || fromPrice <= 0) throw _invalid('Enter a service name and a price');
    if (maxPrice != null && maxPrice < fromPrice) throw _invalid('The highest price cannot be lower than the starting price');
    if (turnaroundDays != null && turnaroundDays < 1) throw _invalid('Setup takes at least one day');
  }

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
    await _store.latency();
    final i = _services.indexWhere((s) => s.id == id);
    if (i < 0) throw _notFound('Service');
    final old = _services[i];
    _checkService(name ?? old.name, fromPrice ?? old.fromPrice, maxPrice ?? old.maxPrice, turnaroundDays ?? old.turnaroundDays);
    return _services[i] = old.copyWith(
      active: active,
      fromPrice: fromPrice,
      name: name?.trim(),
      nameAr: nameAr?.trim(),
      category: category,
      description: description?.trim(),
      maxPrice: maxPrice,
      pricingModel: pricingModel,
      turnaroundDays: turnaroundDays,
      features: features == null ? null : [for (final f in features) if (f.trim().isNotEmpty) f.trim()],
      imageUrl: imageUrl?.trim(),
    );
  }

  @override
  Future<void> deleteService(String id) async {
    await _store.latency();
    _services.removeWhere((s) => s.id == id);
  }
}

class MockReviewRepository implements ReviewRepository {
  final _store = MockStore.instance;
  AppUser get _me => _store.currentUser ?? MockStore.demoUsers.first;

  static void _validate(int rating, String comment) {
    if (rating < minRating || rating > maxRating) throw _invalid('Rating must be 1 to 5 stars');
    if (comment.length > maxReviewComment) throw _invalid('Comment is too long');
  }

  /// Attended = one of the attendee's tickets for this event was scanned.
  bool _attended(String eventId) => _store.bookings
      .where((b) => b.eventId == eventId && _store.bookingOwner[b.id] == _me.id)
      .any((b) => b.tickets.any((t) => t.status == TicketStatus.used));

  Review? _mine(String eventId) =>
      _store.reviews.where((r) => r.kind == ReviewKind.event && r.eventId == eventId && r.reviewerName == _me.name).firstOrNull;

  @override
  Future<ReviewSummary> eventReviews(String eventId) async {
    await _store.latency();
    final event = _store.events[eventId];
    final items = _store.reviews.where((r) => r.kind == ReviewKind.event && r.eventId == eventId).toList();
    final mine = _mine(eventId);
    final canReview = _me.role == UserRole.attendee && mine == null && _attended(eventId);
    // The website gives each event a rating and a review count; listed
    // reviews are added on top, as the server would compute it.
    final baseCount = event?.reviewsCount ?? 0;
    return _store.summarize(items,
        average: MockStore._blend(event?.rating ?? 0, baseCount, items), count: baseCount + items.length, mine: mine, canReview: canReview);
  }

  @override
  Future<Review> reviewEvent(String eventId, {required int rating, String comment = ''}) async {
    await _store.latency();
    final event = _store.events[eventId] ?? (throw _notFound('Event'));
    if (_me.role != UserRole.attendee || !_attended(eventId)) throw _forbidden('Only attendees who checked in can review this event');
    if (_mine(eventId) != null) throw const ApiException('You already reviewed this event', code: 'ALREADY_REVIEWED', statusCode: 409);
    _validate(rating, comment.trim());
    final review = Review(
      id: _store.nextId('rev_'),
      kind: ReviewKind.event,
      rating: rating,
      comment: comment.trim(),
      reviewerName: _me.name,
      createdAt: DateTime.now(),
      eventId: eventId,
      eventTitle: event.title,
    );
    _store.reviews.insert(0, review);
    return review;
  }

  @override
  Future<Review> reviewServiceOrder(String orderId, {required String vendorId, required int rating, String comment = ''}) async {
    await _store.latency();
    final org = _me.organizationName ?? 'Nile Horizon Events';
    final i = _store.serviceOrders.indexWhere((o) => o.id == orderId && o.organizerName == org && o.vendorId == vendorId);
    if (_me.role != UserRole.organizer || i < 0) throw _notFound('Service order');
    final order = _store.serviceOrders[i];
    if (order.status != ServiceOrderStatus.completed) throw _conflict('Vendors can be reviewed once the order is completed');
    if (order.review != null) throw const ApiException('This order was already reviewed', code: 'ALREADY_REVIEWED', statusCode: 409);
    _validate(rating, comment.trim());
    final review = Review(
      id: _store.nextId('rev_'),
      kind: ReviewKind.vendor,
      rating: rating,
      comment: comment.trim(),
      reviewerName: order.organizerName,
      createdAt: DateTime.now(),
      eventId: order.eventId,
      eventTitle: order.eventTitle,
      vendorId: order.vendorId,
      serviceOrderId: order.id,
    );
    _store.reviews.insert(0, review);
    _store.serviceOrders[i] = order.withReview(review);
    _store.notify(order.vendorId, NotificationType.reviewReceived,
        {'rating': rating, 'organizerName': order.organizerName, 'eventTitle': order.eventTitle, 'serviceOrderId': order.id});
    return review;
  }

  @override
  Future<Review> replyToReview(String reviewId, String text) async {
    await _store.latency();
    if (text.trim().isEmpty) throw _invalid('Write a reply first');
    final i = _store.reviews.indexWhere((r) => r.id == reviewId && r.kind == ReviewKind.vendor && r.vendorId == _me.id);
    if (i < 0) throw _notFound('Review');
    if (_store.reviews[i].reply != null) throw _conflict('This review already has a reply');
    return _store.reviews[i] = _store.reviews[i].withReply(text.trim());
  }

  @override
  Future<ReviewSummary> vendorReviews(String vendorId) async {
    await _store.latency();
    final listed = _store.vendorReviewsOf(vendorId).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final base = _store.summarize(listed, average: _store.vendorAverage(vendorId), count: _store.vendorReviewCount(vendorId));
    final scores = _store.vendorScores[vendorId];
    return scores == null
        ? base
        : ReviewSummary(average: base.average, count: base.count, items: base.items, mine: base.mine, canReview: base.canReview, scores: scores);
  }
}

class MockNotificationRepository implements NotificationRepository {
  final _store = MockStore.instance;
  String get _me => _store.currentUser?.id ?? MockStore.attendeeId;
  List<AppNotification> get _mine => _store.notifications.putIfAbsent(_me, () => []);

  @override
  Future<NotificationFeed> feed() async {
    await _store.latency();
    final items = List.of(_mine);
    return NotificationFeed(items: items, unread: items.where((n) => !n.read).length);
  }

  @override
  Future<void> markRead(String id) async {
    await _store.latency();
    final list = _mine;
    final i = list.indexWhere((n) => n.id == id);
    if (i < 0) throw _notFound('Notification');
    list[i] = list[i].copyWith(read: true);
  }

  @override
  Future<void> markAllRead() async {
    await _store.latency();
    final list = _mine;
    for (var i = 0; i < list.length; i++) {
      list[i] = list[i].copyWith(read: true);
    }
  }

  @override
  Stream<AppNotification> watch() => _store.notificationStream.where((e) => e.userId == _me).map((e) => e.n);
}

class MockAdminRepository implements AdminRepository {
  final _store = MockStore.instance;

  @override
  Future<AdminOverview> overview() async {
    await _store.latency();
    // The website's overview (admin/OverviewView.tsx): the queues and users
    // come from the store, the other figures are the ones printed there, so
    // the demo never shows a dash.
    final pendingEvents = _store.eventReviews.where((e) => e.isPending).toList();
    final pendingKyc = _store.kycInfo.keys.where((id) => _store.kyc[id]?.status == KycStatus.pending).toList();
    final openDisputes = _store.disputes.where((d) => d.isOpen).toList();
    return AdminOverview(
      pendingEvents: pendingEvents.length,
      pendingKyc: pendingKyc.length,
      totalUsers: _store.allUsers.length,
      totalEvents: 148,
      totalBookings: 11930,
      verifiedVendors: 46,
      revenue: 1840000,
      openDisputes: openDisputes.length,
      latestPendingEvent: pendingEvents.firstOrNull?.title,
      latestPendingKyc: pendingKyc.isEmpty ? null : _store.vendors[pendingKyc.first]?.name,
      latestOpenDispute: openDisputes.firstOrNull?.title,
      usersGrowth: 9.1,
      eventsGrowth: 12.0,
      bookingsGrowth: 15.3,
      kycCoverage: 100,
      gateVerifySeconds: 0.29,
      audienceUsers: 8214,
      issuedTickets: 18420,
      attendanceRate: 88.4,
      avgTicketPrice: 154,
      refundedTickets: 42,
      refundedPercent: 0.2,
      verifiedOrganizers: 312,
      publishedEvents: 42,
      completedEvents: 96,
      activeRfqs: 68,
      quotesSubmitted: 342,
      contractsAwarded: 89,
      avgResponseHours: 4.2,
      aiSuggestions: 24810,
      slotExtractionRate: 94.6,
      scansToday: 4120,
      replaysBlocked: 0,
      growth: const [
        GrowthPoint('Jul', 25, 18),
        GrowthPoint('Aug', 35, 28),
        GrowthPoint('Sep', 45, 40),
        GrowthPoint('Oct', 58, 52),
        GrowthPoint('Nov', 70, 65),
        GrowthPoint('Dec', 82, 78),
        GrowthPoint('Jan', 92, 89),
        GrowthPoint('Feb', 100, 96),
      ],
      categories: const [
        CategoryShare('Technology & AI', 'التكنولوجيا والذكاء الاصطناعي', 42, 38),
        CategoryShare('Business & Finance', 'ريادة الأعمال والمالية', 28, 25),
        CategoryShare('Music & Concerts', 'الموسيقى والحفلات', 24, 21),
        CategoryShare('Design & Creative', 'التصميم والإبداع', 19, 17),
        CategoryShare('Health & Sports', 'الصحة والرياضة', 11, 10),
      ],
    );
  }

  @override
  Future<List<EventReview>> eventReviews() async {
    await _store.latency();
    return List.of(_store.eventReviews);
  }

  @override
  Future<EventReview> eventReview(String id) async {
    await _store.latency();
    return _store.eventReviews.where((e) => e.id == id).firstOrNull ?? (throw _notFound('Event'));
  }

  @override
  Future<EventReview> decideEvent(String id, {required bool approve, String? reason}) async {
    await _store.latency();
    if (!approve && (reason == null || reason.trim().isEmpty)) throw _invalid('A rejection needs a reason');
    final i = _store.eventReviews.indexWhere((e) => e.id == id);
    if (i < 0) throw _notFound('Event');
    if (!_store.eventReviews[i].isPending) throw _conflict('This event was already reviewed');
    final decided = _store.eventReviews[i].decided(approve ? 'APPROVED' : 'REJECTED', reason: reason?.trim());
    _store.eventReviews[i] = decided;
    // Keep the organizer's dashboard in sync (Event Lifecycle State Diagram).
    final j = _store.organizerEvents.indexWhere((e) => e.id == id);
    if (j >= 0) _store.organizerEvents[j] = _store.organizerEvents[j].copyWith(status: decided.status, statusReason: decided.rejectionReason);
    _store.notify(_store.organizerUserId(decided.organizerName), approve ? NotificationType.eventApproved : NotificationType.eventRejected,
        {'eventId': id, 'eventTitle': decided.title, if (!approve) 'reason': reason!.trim()});
    return decided;
  }

  @override
  Future<void> cancelEvent(String eventId, {required String reason}) async {
    await _store.latency();
    final i = _store.eventReviews.indexWhere((e) => e.id == eventId);
    final known = _store.events[eventId] != null || _store.organizerEvents.any((e) => e.id == eventId);
    if (i >= 0 && !known) {
      // An approved submission that only exists in the moderation queue.
      if (!_store.eventReviews[i].isLive) throw _conflict('Only approved events can be suspended');
      if (reason.trim().isEmpty) throw _invalid('A reason is required');
      _store.eventReviews[i] = _store.eventReviews[i].decided('CANCELLED', reason: reason.trim());
      return;
    }
    _store.cancelEvent(eventId, reason);
    if (i >= 0) _store.eventReviews[i] = _store.eventReviews[i].decided('CANCELLED', reason: reason.trim());
  }

  KycReview _review(String vendorId) {
    final v = _store.vendors[vendorId] ?? (throw _notFound('Company'));
    final info = _store.kycInfo[vendorId];
    final kyc = _store.kyc[vendorId] ?? const VendorKyc(status: KycStatus.unverified, documents: {});
    return KycReview(
      vendorId: vendorId,
      companyName: v.name,
      category: v.category,
      city: v.city,
      kyc: kyc,
      contactPerson: info?.contact,
      email: info?.email,
      phone: info?.phone,
      submittedAt: info?.submittedAt,
      commercialRegistrationNumber: kyc.documents[KycDocType.commercialRegister]?.docNumber,
      taxRegistrationNumber: kyc.documents[KycDocType.taxCard]?.docNumber,
      establishedYear: info?.established,
      reviewedAt: info?.reviewedAt,
    );
  }

  @override
  Future<List<KycReview>> kycQueue() async {
    await _store.latency();
    return [for (final id in _store.kycInfo.keys) _review(id)]
      ..sort((a, b) => (b.submittedAt ?? DateTime(0)).compareTo(a.submittedAt ?? DateTime(0)));
  }

  @override
  Future<KycReview> kycReview(String vendorId) async {
    await _store.latency();
    return _review(vendorId);
  }

  @override
  Future<KycReview> decideKyc(String vendorId, {required KycStatus status, String? reason}) async {
    await _store.latency();
    if (status != KycStatus.verified && status != KycStatus.rejected && status != KycStatus.revisionRequested) {
      throw _invalid('Choose verified, rejected or revision requested');
    }
    if (status != KycStatus.verified && (reason == null || reason.trim().isEmpty)) throw _invalid('A rejection needs a reason');
    final current = _store.kyc[vendorId] ?? (throw _notFound('Company'));
    _store.kyc[vendorId] = VendorKyc(
      status: status,
      documents: current.documents,
      rejectionReason: status == KycStatus.verified ? null : reason!.trim(),
    );
    final info = _store.kycInfo[vendorId];
    if (info != null) {
      _store.kycInfo[vendorId] =
          (contact: info.contact, email: info.email, phone: info.phone, submittedAt: info.submittedAt, established: info.established, reviewedAt: DateTime.now());
    }
    _store.notify(vendorId, status == KycStatus.verified ? NotificationType.kycVerified : NotificationType.kycRejected,
        {if (status != KycStatus.verified) 'reason': reason!.trim()});
    return _review(vendorId);
  }

  AdminUser _adminUser(AppUser u) {
    final st = _store.accountStatus[u.id];
    final a = _store.activity[u.id];
    return AdminUser(
      id: u.id,
      name: u.name,
      nameAr: u.nameAr,
      email: u.email,
      phone: u.phone,
      role: u.role,
      status: st?.status ?? AccountStatus.active,
      suspendReason: st?.reason,
      createdAt: _store.joinedAt[u.id] ?? DateTime.now(),
      lastLogin: _store.lastLogin[u.id],
      organizationName: u.organizationName,
      eventsCount: a?.events,
      bookingsCount: a?.bookings,
      rfqsCount: a?.rfqs,
      volumeEgp: a?.volume,
      auditLog: List.of(_store.audit[u.id] ?? const []),
    );
  }

  AppUser _user(String id) => _store.allUsers.where((u) => u.id == id).firstOrNull ?? (throw _notFound('User'));

  void _log(String userId, String action, String actionAr, String details, String detailsAr) =>
      (_store.audit[userId] ??= []).insert(
          0,
          AuditEntry(
              id: _store.nextId('LOG-'),
              action: action,
              actionAr: actionAr,
              at: DateTime.now(),
              details: details,
              detailsAr: detailsAr,
              actor: 'Super Admin'));

  @override
  Future<List<AdminUser>> users({String? query, UserRole? role, AccountStatus? status}) async {
    await _store.latency();
    final q = (query ?? '').trim().toLowerCase();
    return _store.allUsers
        .where((u) => role == null || u.role == role)
        .where((u) => status == null || (_store.accountStatus[u.id]?.status ?? AccountStatus.active) == status)
        .where((u) => q.isEmpty || '${u.name} ${u.nameAr ?? ''} ${u.email} ${u.phone ?? ''} ${u.organizationName ?? ''}'.toLowerCase().contains(q))
        .map(_adminUser)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<AdminUser> createUser(NewUser user) async {
    await _store.latency();
    final email = user.email.trim().toLowerCase();
    if (user.name.trim().isEmpty || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) throw _invalid('A name and a valid e-mail are required');
    if (_store.allUsers.any((u) => u.email.toLowerCase() == email)) throw _conflict('This e-mail already has an account');
    final id = 'USR-${++_store._userSeq}';
    _store.otherUsers.add(AppUser(
      id: id,
      name: user.name.trim(),
      nameAr: user.nameAr.trim().isEmpty ? null : user.nameAr.trim(),
      email: email,
      role: user.role,
      phone: user.phone.trim().isEmpty ? null : user.phone.trim(),
    ));
    _store.joinedAt[id] = DateTime.now();
    if (!user.active) _store.accountStatus[id] = (status: AccountStatus.suspended, reason: 'Created in suspended state pending audit');
    _log(id, 'Account Created', 'إنشاء الحساب', 'Provisioned by Super Admin as ${roleToString(user.role)}', 'إنشاء الحساب بواسطة المشرف العام');
    return _adminUser(_user(id));
  }

  @override
  Future<AdminUser> suspendUser(String userId, {required String reason}) async {
    await _store.latency();
    final u = _user(userId);
    if (u.role == UserRole.superAdmin) throw _forbidden('Super Admin accounts cannot be suspended here');
    if (reason.trim().isEmpty) throw _invalid('A reason is required');
    _store.accountStatus[userId] = (status: AccountStatus.suspended, reason: reason.trim());
    _log(userId, 'Account Suspended', 'تجميد الحساب إدارياً', 'Suspended by Super Admin: ${reason.trim()}', 'تجميد الحساب من قبل المشرف: ${reason.trim()}');
    return _adminUser(u);
  }

  @override
  Future<AdminUser> reactivateUser(String userId) async {
    await _store.latency();
    final u = _user(userId);
    _store.accountStatus.remove(userId);
    _log(userId, 'Account Reactivated', 'إعادة تفعيل الحساب', 'Reactivated by Super Admin', 'إعادة تفعيل الحساب من قبل المشرف');
    return _adminUser(u);
  }

  @override
  Future<List<Dispute>> disputes() async {
    await _store.latency();
    return List.of(_store.disputes)
      ..sort((a, b) => a.isOpen != b.isOpen ? (a.isOpen ? -1 : 1) : b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<Dispute> dispute(String id) async {
    await _store.latency();
    return _store.disputes.where((d) => d.id == id).firstOrNull ?? (throw _notFound('Dispute'));
  }

  @override
  Future<Dispute> updateDispute(String id, {required DisputeStatus status, String? note}) async {
    final d = await dispute(id);
    if (!d.isOpen) throw _conflict('This dispute is already resolved');
    if (status == DisputeStatus.resolved && (note == null || note.trim().isEmpty)) throw _invalid('Write a resolution note');
    if (status == d.status && (note == null || note.trim().isEmpty)) throw _invalid('Nothing to update');
    final admin = _store.currentUser;
    final entry = note == null || note.trim().isEmpty
        ? null
        : DisputeEntry(id: _store.nextId('TL-'), author: admin?.name ?? 'Platform Admin', role: UserRole.superAdmin, message: note.trim(), at: DateTime.now());
    final moved = d.moved(status, note: entry);
    _store.disputes[_store.disputes.indexWhere((x) => x.id == id)] = moved;
    return moved;
  }

  PlatformCategory _category(String id) =>
      _store.categories.where((c) => c.id == id).firstOrNull ?? (throw _notFound('Category'));

  @override
  Future<List<PlatformCategory>> categories() async {
    await _store.latency();
    return List.of(_store.categories);
  }

  @override
  Future<PlatformCategory> addCategory(PlatformCategory category) async {
    await _store.latency();
    if (category.name.trim().isEmpty || category.nameAr.trim().isEmpty) throw _invalid('Both names are required');
    final slug = (category.slug.trim().isEmpty ? category.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '-') : category.slug.trim());
    if (_store.categories.any((c) => c.kind == category.kind && c.slug == slug)) throw _conflict('This category already exists');
    final created = PlatformCategory(
      id: 'CAT-${category.kind == CategoryKind.event ? 'EV' : 'SRV'}-${++_store._categorySeq}',
      name: category.name.trim(),
      nameAr: category.nameAr.trim(),
      kind: category.kind,
      slug: slug,
      icon: category.icon,
      color: category.color,
      count: 0,
      active: true,
    );
    _store.categories.add(created);
    return created;
  }

  @override
  Future<PlatformCategory> setCategoryActive(String id, bool active) async {
    await _store.latency();
    final i = _store.categories.indexOf(_category(id));
    return _store.categories[i] = _store.categories[i].withActive(active);
  }

  @override
  Future<SystemHealth> systemHealth() async {
    await _store.latency();
    // INITIAL_ADMIN_SYSTEM_METRICS and the figures printed by
    // SystemHealthView.tsx; the scan count follows the demo gate.
    return const SystemHealth(
      apiLatencyMs: 42,
      apiSuccessRate: 99.94,
      aiLatencyMs: 118,
      aiUptimePercent: 99.85,
      aiExtractionAccuracy: 94.6,
      gateCheckinAvgMs: 295,
      gateThroughputPerMin: 180,
      activeGateSockets: 14,
      totalCheckinsToday: 4120,
      dbPoolUsagePercent: 28,
      memoryUsagePercent: 44,
      redisHitPercent: 94.6,
      redisRetrievalMs: 0.4,
      cpuLoadPercent: 18.2,
      kycVaultPercent: 100,
      dbConnections: 18,
      dbMaxConnections: 64,
      replaysRejected: 0,
      avgTokensPerQuery: 420,
      gateSlaSeconds: 1,
      services: [
        ServiceHealth(
            name: 'Core Backend Modular Monolith',
            nameAr: 'الخادم الخلفي المركزي (Modular Monolith)',
            endpoint: 'http://localhost:5000/api/v1',
            tech: 'Node.js 20.x · Express · TypeScript',
            latency: '42 ms',
            status: 'HEALTHY',
            badge: 'Authority'),
        ServiceHealth(
            name: 'Python AI Intelligence Microservice',
            nameAr: 'محرك الذكاء الاصطناعي (FastAPI)',
            endpoint: 'http://localhost:8000/internal/v1',
            tech: 'Python 3.11 · FastAPI · Pydantic',
            latency: '118 ms',
            status: 'HEALTHY',
            badge: 'Advisory Only (ADR-0002)'),
        ServiceHealth(
            name: 'Relational Database (MySQL 8.0)',
            nameAr: 'قاعدة البيانات العلائقية (MySQL 8.0)',
            endpoint: 'localhost:3306 (3NF / 6 Domains)',
            tech: 'MySQL 8.0+ · Prisma ORM',
            latency: '4 ms',
            status: 'HEALTHY',
            badge: '18 / 64 Conns'),
        ServiceHealth(
            name: 'Real-Time Gate Sync & Attendance',
            nameAr: 'بوابة التزامن اللحظي للبوابات',
            endpoint: 'ws://localhost:5000/socket.io',
            tech: 'Socket.IO · WebSocket Engine',
            latency: '18 ms',
            status: 'HEALTHY',
            badge: '14 Active Gates'),
        ServiceHealth(
            name: 'Mock Sandbox Payment Adapter',
            nameAr: 'محول بوابة الدفع التجريبي (Phase 1)',
            endpoint: 'Mock Pipeline (/api/v1/checkout)',
            tech: 'Sandbox Adapter (Stripe/Paymob ready)',
            latency: '650 ms',
            status: 'READY',
            badge: 'Mock Mode'),
        ServiceHealth(
            name: 'KYC Document Vault & Protected Storage',
            nameAr: 'خزينة وثائق السجلات والبطاقات الضريبية',
            endpoint: 'Internal Encrypted Vault',
            tech: 'Restricted Storage · Zero Public URLs',
            latency: '12 ms',
            status: 'SECURE',
            badge: 'Isolated Storage'),
      ],
      events: [
        TelemetryEvent(
            id: 'TEL-101',
            time: '21:30:42',
            type: 'gate',
            title: 'Gate Ingress Anti-Replay Verification',
            titleAr: 'تحقق بوابات الدخول ومكافحة التكرار',
            latency: '24ms',
            detail: 'Ticket #TCK-8812 verified atomically. Status -> USED. Replay prevention locked.',
            detailAr: 'تم مسح التذكرة TCK-8812 ذرياً. تم التحويل إلى USED وتأمين منع التكرار.'),
        TelemetryEvent(
            id: 'TEL-102',
            time: '21:30:15',
            type: 'ai',
            title: 'FastAPI Intent Extraction Pipeline',
            titleAr: 'استخراج متطلبات واستفسارات بالذكاء الاصطناعي',
            latency: '112ms',
            detail: 'Processed conversational query "حجز تذكرة مؤتمر الذكاء الاصطناعي". Slots: [event_type, qty]. Confidence: 96.2%',
            detailAr: 'معالجة استفسار المحادثة باللغة العربية. استخراج الأبعاد بدقة 96.2% ووضع مقترح استشاري.'),
        TelemetryEvent(
            id: 'TEL-103',
            time: '21:29:50',
            type: 'db',
            title: 'Prisma Connection Pool Health Check',
            titleAr: 'فحص دوري لمجمع اتصالات قاعدة البيانات MySQL',
            latency: '3ms',
            detail: '18 active connections healthy. 0 leaked connections. Pool utilization at 28%.',
            detailAr: '18 اتصال نشط بحالة ممتازة. لا توجد اتصالات معلقة، استهلاك المجمع 28%.'),
        TelemetryEvent(
            id: 'TEL-104',
            time: '21:28:30',
            type: 'cache',
            title: 'Redis Cache Hit Rate Sync',
            titleAr: 'تزامن الذاكرة المخبأة المؤقتة Redis',
            latency: '0.4ms',
            detail: 'Categories and active events keys synced. Cache hit ratio maintained at 94.6%.',
            detailAr: 'تحديث بيانات التصنيفات والفعاليات النشطة. نسبة إصابة الذاكرة 94.6%.'),
        TelemetryEvent(
            id: 'TEL-105',
            time: '21:26:10',
            type: 'security',
            title: 'KYC Vault Encrypted Access Audit',
            titleAr: 'تدقيق الأمان المشفر لمستندات التوثيق',
            latency: '12ms',
            detail: 'Commercial register document accessed by Super Admin. Vault token verified.',
            detailAr: 'الوصول لمستند السجل التجاري بواسطة المشرف العام. توثيق الرمز المشفر بنجاح.'),
      ],
    );
  }

  @override
  Future<List<Broadcast>> broadcasts() async {
    await _store.latency();
    return List.of(_store.broadcasts)..sort((a, b) => b.sentAt.compareTo(a.sentAt));
  }

  @override
  Future<Broadcast> sendBroadcast(BroadcastDraft draft) async {
    await _store.latency();
    if (draft.title.trim().isEmpty || draft.body.trim().isEmpty) throw _invalid('A title and a message are required');
    if (draft.channels.isEmpty) throw _invalid('Choose at least one channel');
    final sent = Broadcast(
      id: 'BRD-${++_store._broadcastSeq}',
      title: draft.title.trim(),
      titleAr: draft.titleAr.trim().isEmpty ? draft.title.trim() : draft.titleAr.trim(),
      body: draft.body.trim(),
      bodyAr: draft.bodyAr.trim().isEmpty ? draft.body.trim() : draft.bodyAr.trim(),
      audience: draft.audience,
      priority: draft.priority,
      sentAt: DateTime.now(),
      sentBy: 'Super Admin',
      recipients: broadcastReach(draft.audience),
      channels: draft.channels,
    );
    _store.broadcasts.add(sent);
    return sent;
  }

  @override
  Future<PlatformSettings> settings() async {
    await _store.latency();
    return _store.settings;
  }

  @override
  Future<PlatformSettings> saveSettings(PlatformSettings settings) async {
    await _store.latency();
    if (settings.aiTemperature < 0 || settings.aiTemperature > 1) throw _invalid('Temperature is between 0 and 1');
    if (settings.defaultCommissionPercent < 1 || settings.defaultCommissionPercent > 10) throw _invalid('Commission is between 1% and 10%');
    return _store.settings = settings;
  }
}
