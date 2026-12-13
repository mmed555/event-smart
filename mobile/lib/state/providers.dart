import 'dart:async';

import '../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../core/token_storage.dart';
import '../data/backend.dart';
import '../data/http_repositories.dart';
import '../data/mock_repositories.dart';
import '../data/repositories.dart';
import '../data/ticket_cache.dart';
import '../models/admin.dart';
import '../models/platform.dart';
import '../models/ai.dart';
import '../models/booking.dart';
import '../models/checkin.dart';
import '../models/event.dart';
import '../models/event_draft.dart';
import '../models/governance.dart';
import '../models/notification.dart';
import '../models/organizer.dart';
import '../models/review.dart';
import '../models/service_order.dart';
import '../models/user.dart';
import '../models/vendor.dart';

// ───────────────────────── Infrastructure ─────────────────────────

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());
final ticketCacheProvider = Provider<TicketCache>((ref) => TicketCache());

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient(
      ref.watch(tokenStorageProvider),
      onUnauthorized: () => ref.read(authControllerProvider.notifier).signOut(),
    ));

/// Category, venue and service ids of the team backend, by name.
final backendCatalogProvider = Provider<BackendCatalog>((ref) => BackendCatalog(ref.watch(apiClientProvider)));

final authRepositoryProvider = Provider<AuthRepository>((ref) =>
    AppConfig.useMock ? MockAuthRepository() : HttpAuthRepository(ref.watch(apiClientProvider)));

final eventRepositoryProvider = Provider<EventRepository>((ref) =>
    AppConfig.useMock ? MockEventRepository() : HttpEventRepository(ref.watch(apiClientProvider), ref.watch(backendCatalogProvider)));

final bookingRepositoryProvider = Provider<BookingRepository>((ref) =>
    AppConfig.useMock ? MockBookingRepository() : HttpBookingRepository(ref.watch(apiClientProvider)));

final organizerRepositoryProvider = Provider<OrganizerRepository>((ref) => AppConfig.useMock
    ? MockOrganizerRepository()
    : HttpOrganizerRepository(
        ref.watch(apiClientProvider), ref.watch(tokenStorageProvider), ref.watch(backendCatalogProvider), MockOrganizerRepository()));

final aiRepositoryProvider = Provider<AiRepository>((ref) =>
    AppConfig.useMock ? MockAiRepository() : HttpAiRepository(ref.watch(apiClientProvider)));

final vendorRepositoryProvider = Provider<VendorRepository>((ref) =>
    AppConfig.useMock
        ? MockVendorRepository()
        : HttpVendorRepository(ref.watch(apiClientProvider), ref.watch(backendCatalogProvider), MockVendorRepository()));

final adminRepositoryProvider = Provider<AdminRepository>((ref) =>
    AppConfig.useMock ? MockAdminRepository() : HttpAdminRepository(ref.watch(apiClientProvider), MockAdminRepository()));

final accountRepositoryProvider = Provider<AccountRepository>((ref) =>
    AppConfig.useMock ? MockAccountRepository() : HttpAccountRepository(ref.watch(apiClientProvider), ref.watch(tokenStorageProvider)));

final reviewRepositoryProvider = Provider<ReviewRepository>((ref) =>
    AppConfig.useMock ? MockReviewRepository() : HttpReviewRepository(ref.watch(apiClientProvider)));

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) => AppConfig.useMock
    ? MockNotificationRepository()
    : HttpNotificationRepository(ref.watch(apiClientProvider), ref.watch(tokenStorageProvider)));

// ───────────────────────── Auth ─────────────────────────

/// Thrown when the account's real role (from the server) is not the role
/// card the user picked on the sign-in screen.
class WrongRoleException implements Exception {
  const WrongRoleException({required this.picked});
  final UserRole picked;
}

enum AuthStatus { unknown, signedOut, signedIn }

class AuthState {
  const AuthState(this.status, [this.user]);
  final AuthStatus status;
  final AppUser? user;
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    _restore();
    return const AuthState(AuthStatus.unknown);
  }

  Future<void> _restore() async {
    final session = await ref.read(tokenStorageProvider).readSession();
    if (session != null && AppConfig.useMock) MockStore.instance.currentUser = session.user;
    state = session == null ? const AuthState(AuthStatus.signedOut) : AuthState(AuthStatus.signedIn, session.user);
  }

  /// Throws [ApiException] on wrong credentials; the screen shows the message.
  /// The role always comes from the server. [asRole] is the card the user
  /// picked: it only has to match, it never grants a role.
  Future<void> signIn(String email, String password, {UserRole? asRole}) async {
    final session = await ref.read(authRepositoryProvider).signIn(email.trim(), password);
    if (asRole != null && session.user.role != asRole) throw WrongRoleException(picked: asRole);
    await ref.read(tokenStorageProvider).save(session);
    state = AuthState(AuthStatus.signedIn, session.user);
  }

  /// True when the new account is signed in; false when it must verify its
  /// email first (the team backend sends a token by email).
  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? organizationName,
  }) async {
    final session = await ref.read(authRepositoryProvider).register(
          name: name.trim(),
          email: email.trim(),
          password: password,
          role: role,
          organizationName: organizationName,
        );
    if (session == null) return false;
    await ref.read(tokenStorageProvider).save(session);
    state = AuthState(AuthStatus.signedIn, session.user);
    return true;
  }

  /// After a profile edit: the server's copy of the user replaces the one
  /// in the session (and in secure storage), so the app shows it everywhere.
  Future<void> replaceUser(AppUser user) async {
    final token = await ref.read(tokenStorageProvider).readToken();
    if (token != null) await ref.read(tokenStorageProvider).save(AuthSession(token: token, user: user));
    state = AuthState(AuthStatus.signedIn, user);
  }

  Future<void> signOut() async {
    await ref.read(tokenStorageProvider).clear();
    try {
      await ref.read(ticketCacheProvider).clear();
    } catch (_) {}
    ref.invalidate(myBookingsProvider);
    // favoritesProvider watches the auth state and rebuilds by itself.
    ref.invalidate(aiChatProvider);
    ref.invalidate(aiRepositoryProvider);
    state = const AuthState(AuthStatus.signedOut);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

// ───────────────────────── Locale ─────────────────────────

class LocaleController extends Notifier<Locale> {
  static const _key = 'eviq_locale';
  static const _storage = FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));

  @override
  Locale build() {
    _storage.read(key: _key).then((code) {
      if (code != null && code != state.languageCode) state = Locale(code);
    }).catchError((_) {});
    return const Locale('en');
  }

  Future<void> toggle() async {
    state = Locale(state.languageCode == 'ar' ? 'en' : 'ar');
    try {
      await _storage.write(key: _key, value: state.languageCode);
    } catch (_) {
      // Remembering the language is a convenience; never block the switch.
    }
  }
}

final localeProvider = NotifierProvider<LocaleController, Locale>(LocaleController.new);

// ───────────────────────── Theme ─────────────────────────

/// Light / dark / follow the phone. Defaults to the phone setting; the choice
/// made in the Account screen is remembered.
class ThemeModeController extends Notifier<ThemeMode> {
  static const _key = 'eviq_theme_mode';
  static const _storage = FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));

  @override
  ThemeMode build() {
    _storage.read(key: _key).then((name) {
      final saved = ThemeMode.values.where((m) => m.name == name).firstOrNull;
      if (saved != null && saved != state) state = saved;
    }).catchError((_) {});
    return ThemeMode.system;
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    try {
      await _storage.write(key: _key, value: mode.name);
    } catch (_) {
      // Remembering the theme is a convenience; never block the switch.
    }
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

// ───────────────────────── Events ─────────────────────────

final exploreQueryProvider = StateProvider<String>((ref) => '');
final exploreCategoryProvider = StateProvider<String?>((ref) => null);
final exploreCityProvider = StateProvider<String?>((ref) => null);

/// `weekend` or `month` (from the home screen's date picker), or null.
final exploreDateProvider = StateProvider<String?>((ref) => null);

/// Price range of the website's filter: all, free, under200, 200to500, over500.
final explorePriceProvider = StateProvider<String>((ref) => 'all');
final exploreSortProvider = StateProvider<ExploreSort>((ref) => ExploreSort.match);
final exploreFavoritesOnlyProvider = StateProvider<bool>((ref) => false);

enum ExploreSort { match, priceAsc, priceDesc, date }

/// Back to "all events" (the website's "Reset filters").
void resetExploreFilters(WidgetRef ref) {
  ref.read(exploreQueryProvider.notifier).state = '';
  ref.read(exploreCategoryProvider.notifier).state = null;
  ref.read(exploreCityProvider.notifier).state = null;
  ref.read(exploreDateProvider.notifier).state = null;
  ref.read(explorePriceProvider.notifier).state = 'all';
  ref.read(exploreSortProvider.notifier).state = ExploreSort.match;
  ref.read(exploreFavoritesOnlyProvider.notifier).state = false;
}

bool inPriceRange(EventItem e, String range) => switch (range) {
      'free' => e.minPrice == 0,
      'under200' => e.minPrice < 200,
      '200to500' => e.minPrice >= 200 && e.minPrice <= 500,
      'over500' => e.minPrice > 500,
      _ => true,
    };

/// The Explore list: the server filters by text, category, city and date; the
/// price range, saved-only and the order are applied here (as the website does).
final exploreEventsProvider = FutureProvider.autoDispose<List<EventItem>>((ref) async {
  final list = await ref.watch(eventRepositoryProvider).listEvents(
        query: ref.watch(exploreQueryProvider),
        category: ref.watch(exploreCategoryProvider),
        city: ref.watch(exploreCityProvider),
        date: ref.watch(exploreDateProvider),
      );
  final price = ref.watch(explorePriceProvider);
  final favsOnly = ref.watch(exploreFavoritesOnlyProvider);
  final favs = favsOnly ? await ref.watch(favoritesProvider.future) : const <String>{};
  final out = list.where((e) => inPriceRange(e, price) && (!favsOnly || favs.contains(e.id))).toList();
  switch (ref.watch(exploreSortProvider)) {
    case ExploreSort.match:
      out.sort((a, b) => (b.matchScore ?? 0).compareTo(a.matchScore ?? 0));
    case ExploreSort.priceAsc:
      out.sort((a, b) => a.minPrice.compareTo(b.minPrice));
    case ExploreSort.priceDesc:
      out.sort((a, b) => b.minPrice.compareTo(a.minPrice));
    case ExploreSort.date:
      out.sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }
  return out;
});

/// The signed-in user's notification switches (`/users/me/notification-preferences`).
class NotificationPrefsController extends AsyncNotifier<NotificationPreferences> {
  @override
  Future<NotificationPreferences> build() async {
    if (ref.watch(authControllerProvider.select((a) => a.user?.id)) == null) return const NotificationPreferences();
    return ref.watch(accountRepositoryProvider).notificationPreferences();
  }

  /// Flips the switch at once; put back if the server refuses.
  Future<void> save(NotificationPreferences next) async {
    final before = state.valueOrNull ?? const NotificationPreferences();
    state = AsyncData(next);
    try {
      state = AsyncData(await ref.read(accountRepositoryProvider).updateNotificationPreferences(next));
    } catch (_) {
      state = AsyncData(before);
      rethrow;
    }
  }
}

final notificationPrefsProvider = AsyncNotifierProvider<NotificationPrefsController, NotificationPreferences>(NotificationPrefsController.new);

/// The attendee's saved events (the heart on every event card).
class FavoritesController extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    if (ref.watch(authControllerProvider.select((a) => a.user?.role)) != UserRole.attendee) return const {};
    return ref.watch(eventRepositoryProvider).favorites();
  }

  /// Flips the heart at once; undone if the server refuses.
  Future<void> toggle(String eventId) async {
    final before = state.valueOrNull ?? const <String>{};
    final saved = !before.contains(eventId);
    state = AsyncData(saved ? {...before, eventId} : ({...before}..remove(eventId)));
    try {
      await ref.read(eventRepositoryProvider).setFavorite(eventId, saved);
    } catch (_) {
      state = AsyncData(before);
      rethrow;
    }
  }
}

final favoritesProvider = AsyncNotifierProvider<FavoritesController, Set<String>>(FavoritesController.new);

/// Organizers the attendee follows (home screen "Top organizers"). Kept on the
/// phone only, as on the website.
class FollowedOrganizersController extends Notifier<Set<String>> {
  static const _key = 'eviq_followed_orgs';
  static const _storage = FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));

  @override
  Set<String> build() {
    _storage.read(key: _key).then((raw) {
      if (raw != null) state = raw.split('\n').where((e) => e.isNotEmpty).toSet();
    }).catchError((_) {});
    return const {'Nile Horizon Events'};
  }

  Future<void> toggle(String organizer) async {
    state = state.contains(organizer) ? ({...state}..remove(organizer)) : {...state, organizer};
    try {
      await _storage.write(key: _key, value: state.join('\n'));
    } catch (_) {
      // Remembering the choice is a convenience; never block it.
    }
  }
}

final followedOrganizersProvider = NotifierProvider<FollowedOrganizersController, Set<String>>(FollowedOrganizersController.new);

final allEventsProvider =
    FutureProvider.autoDispose<List<EventItem>>((ref) => ref.watch(eventRepositoryProvider).listEvents());

final recommendedProvider =
    FutureProvider.autoDispose<List<EventItem>>((ref) => ref.watch(eventRepositoryProvider).recommended());

final eventProvider = FutureProvider.autoDispose.family<EventItem, String>(
    (ref, id) => ref.watch(eventRepositoryProvider).getEvent(id));

// ───────────────────────── Bookings & tickets ─────────────────────────

class BookingsState {
  const BookingsState({required this.bookings, required this.fromCache, this.syncedAt});
  final List<Booking> bookings;

  /// True when the server was unreachable and we are showing the saved copy.
  final bool fromCache;
  final DateTime? syncedAt;

  ({Booking booking, Ticket ticket})? findTicket(String ticketId) {
    for (final b in bookings) {
      for (final t in b.tickets) {
        if (t.id == ticketId) return (booking: b, ticket: t);
      }
    }
    return null;
  }
}

class MyBookingsNotifier extends AsyncNotifier<BookingsState> {
  @override
  Future<BookingsState> build() async {
    final cache = ref.read(ticketCacheProvider);
    try {
      final list = await ref.read(bookingRepositoryProvider).myBookings();
      // A failure to save the offline copy must never hide the tickets.
      try {
        await cache.save(list);
      } catch (_) {}
      return BookingsState(bookings: list, fromCache: false, syncedAt: DateTime.now());
    } on ApiException catch (e) {
      if (!e.isNetwork) rethrow;
      final saved = await cache.load();
      if (saved.bookings.isEmpty) rethrow;
      return BookingsState(bookings: saved.bookings, fromCache: true, syncedAt: saved.syncedAt);
    }
  }

  Future<void> reload() async {
    ref.invalidateSelf();
    await future;
  }

  Future<void> cancelBooking(String bookingId) async {
    await ref.read(bookingRepositoryProvider).cancelBooking(bookingId);
    await reload();
  }
}

final myBookingsProvider = AsyncNotifierProvider<MyBookingsNotifier, BookingsState>(MyBookingsNotifier.new);

// ───────────────────────── Organizer ─────────────────────────

final organizerEventsProvider =
    FutureProvider.autoDispose<List<OrganizerEvent>>((ref) => ref.watch(organizerRepositoryProvider).myEvents());

/// Tickets sold for the organizer's events (all of them, or one event).
final organizerAttendeesProvider = FutureProvider.autoDispose
    .family<List<AttendeeRecord>, String?>((ref, eventId) => ref.watch(organizerRepositoryProvider).attendees(eventId: eventId));

/// An event as the command center edits it: the wizard's data (`GET /events/:id`).
final organizerDraftProvider =
    FutureProvider.autoDispose.family<EventDraft, String>((ref, eventId) => ref.watch(organizerRepositoryProvider).eventDraft(eventId));

final attendanceProvider = StreamProvider.autoDispose.family<AttendanceSnapshot, String>(
    (ref, eventId) => ref.watch(organizerRepositoryProvider).watchAttendance(eventId));

// ───────────────────────── Notifications ─────────────────────────

/// The signed-in user's notifications. Reloads when the user changes, and
/// adds new ones as the socket delivers them.
class NotificationsController extends AsyncNotifier<NotificationFeed> {
  StreamSubscription<AppNotification>? _live;

  @override
  Future<NotificationFeed> build() async {
    final userId = ref.watch(authControllerProvider.select((a) => a.user?.id));
    if (userId == null) return NotificationFeed.empty;
    final repo = ref.watch(notificationRepositoryProvider);
    _live = repo.watch().listen(_arrived);
    ref.onDispose(() => _live?.cancel());
    return repo.feed();
  }

  void _arrived(AppNotification n) {
    final current = state.valueOrNull ?? NotificationFeed.empty;
    if (current.items.any((x) => x.id == n.id)) return;
    state = AsyncData(NotificationFeed(items: [n, ...current.items], unread: current.unread + (n.read ? 0 : 1)));
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(() => ref.read(notificationRepositoryProvider).feed());
  }

  /// Marks one as read right away; the server call follows.
  Future<void> markRead(String id) async {
    final current = state.valueOrNull;
    final n = current?.items.where((x) => x.id == id).firstOrNull;
    if (current == null || n == null || n.read) return;
    state = AsyncData(NotificationFeed(
      items: [for (final x in current.items) x.id == id ? x.copyWith(read: true) : x],
      unread: current.unread > 0 ? current.unread - 1 : 0,
    ));
    try {
      await ref.read(notificationRepositoryProvider).markRead(id);
    } catch (_) {
      // Stays read locally; the next refresh shows the server's state.
    }
  }

  Future<void> markAllRead() async {
    final current = state.valueOrNull;
    if (current == null || current.unread == 0) return;
    state = AsyncData(NotificationFeed(items: [for (final x in current.items) x.copyWith(read: true)], unread: 0));
    await ref.read(notificationRepositoryProvider).markAllRead();
  }
}

final notificationsProvider = AsyncNotifierProvider<NotificationsController, NotificationFeed>(NotificationsController.new);

/// Badge on the bell.
final unreadNotificationsProvider = Provider<int>((ref) => ref.watch(notificationsProvider).valueOrNull?.unread ?? 0);

// ───────────────────────── Governance (UR-20) ─────────────────────────

final adminUsersQueryProvider = StateProvider.autoDispose<String>((ref) => '');
final adminUsersRoleProvider = StateProvider.autoDispose<UserRole?>((ref) => null);
final adminUsersStatusProvider = StateProvider.autoDispose<AccountStatus?>((ref) => null);
final adminUsersProvider = FutureProvider.autoDispose<List<AdminUser>>((ref) => ref.watch(adminRepositoryProvider).users(
    query: ref.watch(adminUsersQueryProvider), role: ref.watch(adminUsersRoleProvider), status: ref.watch(adminUsersStatusProvider)));

final adminDisputesProvider =
    FutureProvider.autoDispose<List<Dispute>>((ref) => ref.watch(adminRepositoryProvider).disputes());
final adminDisputeProvider =
    FutureProvider.autoDispose.family<Dispute, String>((ref, id) => ref.watch(adminRepositoryProvider).dispute(id));

// ───────────────────────── Reviews ─────────────────────────

/// Ratings of an event (not the Super Admin approval queue, eventReviewsProvider).
final eventRatingsProvider = FutureProvider.autoDispose
    .family<ReviewSummary, String>((ref, eventId) => ref.watch(reviewRepositoryProvider).eventReviews(eventId));
final vendorReviewsProvider = FutureProvider.autoDispose
    .family<ReviewSummary, String>((ref, vendorId) => ref.watch(reviewRepositoryProvider).vendorReviews(vendorId));
/// The signed-in vendor's own reviews (`GET /companies/:id` with its id).
final myVendorReviewsProvider = FutureProvider.autoDispose<ReviewSummary>((ref) {
  final me = ref.watch(authControllerProvider.select((a) => a.user?.id));
  return me == null ? Future.value(ReviewSummary.empty) : ref.watch(reviewRepositoryProvider).vendorReviews(me);
});

// ───────────────────────── Service orders ─────────────────────────

final organizerOrdersProvider =
    FutureProvider.autoDispose<List<ServiceOrder>>((ref) => ref.watch(organizerRepositoryProvider).serviceOrders());
final vendorOrdersProvider =
    FutureProvider.autoDispose<List<ServiceOrder>>((ref) => ref.watch(vendorRepositoryProvider).serviceOrders());

/// One order, read through the signed-in side's API.
final serviceOrderProvider = FutureProvider.autoDispose.family<ServiceOrder, ({String id, bool asVendor})>((ref, key) =>
    key.asVendor
        ? ref.watch(vendorRepositoryProvider).serviceOrder(key.id)
        : ref.watch(organizerRepositoryProvider).serviceOrder(key.id));

// ───────────────────────── AI assistant ─────────────────────────

class AiChatState {
  const AiChatState({this.messages = const [], this.slots = const {}, this.sending = false});
  final List<ChatMessage> messages;
  final Map<String, String> slots;
  final bool sending;

  AiChatState copyWith({List<ChatMessage>? messages, Map<String, String>? slots, bool? sending}) => AiChatState(
        messages: messages ?? this.messages,
        slots: slots ?? this.slots,
        sending: sending ?? this.sending,
      );
}

class AiChatController extends Notifier<AiChatState> {
  @override
  AiChatState build() => const AiChatState();

  Future<void> send(String text) async {
    if (text.trim().isEmpty || state.sending) return;
    final history = state.messages;
    final user = ChatMessage(fromUser: true, text: text.trim());
    state = state.copyWith(messages: [...history, user], sending: true);
    try {
      final reply = await ref
          .read(aiRepositoryProvider)
          .chat(text.trim(), history: history, slots: state.slots, language: ref.read(localeProvider).languageCode);
      state = state.copyWith(
        messages: [...state.messages, ChatMessage(fromUser: false, text: reply.text, events: reply.events, vendors: reply.vendors)],
        slots: reply.slots,
        sending: false,
      );
    } on ApiException catch (e) {
      state = state.copyWith(
        messages: [...state.messages, ChatMessage(fromUser: false, text: e.message)],
        sending: false,
      );
    }
  }

  /// The website's removable filter chips: forget one extracted slot.
  void removeSlot(String key) => state = state.copyWith(slots: {...state.slots}..remove(key));

  void reset() => state = const AiChatState();
}

final aiChatProvider = NotifierProvider<AiChatController, AiChatState>(AiChatController.new);

// ───────────────────────── Vendor ─────────────────────────

final vendorStatsProvider = FutureProvider.autoDispose<VendorStats>((ref) => ref.watch(vendorRepositoryProvider).stats());
final vendorKycProvider = FutureProvider.autoDispose<VendorKyc>((ref) => ref.watch(vendorRepositoryProvider).myKyc());
final vendorProfileProvider = FutureProvider.autoDispose<VendorProfile>((ref) => ref.watch(vendorRepositoryProvider).profile());
final vendorPayoutProvider =
    FutureProvider.autoDispose<VendorPayoutSettings>((ref) => ref.watch(vendorRepositoryProvider).payoutSettings());
final rfqsProvider = FutureProvider.autoDispose<List<Rfq>>((ref) => ref.watch(vendorRepositoryProvider).rfqs());
final rfqProvider =
    FutureProvider.autoDispose.family<Rfq, String>((ref, id) => ref.watch(vendorRepositoryProvider).rfq(id));

// ───────────────────────── Super Admin ─────────────────────────

final adminOverviewProvider =
    FutureProvider.autoDispose<AdminOverview>((ref) => ref.watch(adminRepositoryProvider).overview());
final eventReviewsProvider =
    FutureProvider.autoDispose<List<EventReview>>((ref) => ref.watch(adminRepositoryProvider).eventReviews());
final eventReviewProvider = FutureProvider.autoDispose
    .family<EventReview, String>((ref, id) => ref.watch(adminRepositoryProvider).eventReview(id));
final kycQueueProvider = FutureProvider.autoDispose<List<KycReview>>((ref) => ref.watch(adminRepositoryProvider).kycQueue());
final kycReviewProvider = FutureProvider.autoDispose
    .family<KycReview, String>((ref, id) => ref.watch(adminRepositoryProvider).kycReview(id));

final adminCategoriesProvider =
    FutureProvider.autoDispose<List<PlatformCategory>>((ref) => ref.watch(adminRepositoryProvider).categories());
final systemHealthProvider = FutureProvider.autoDispose<SystemHealth>((ref) => ref.watch(adminRepositoryProvider).systemHealth());
final adminBroadcastsProvider =
    FutureProvider.autoDispose<List<Broadcast>>((ref) => ref.watch(adminRepositoryProvider).broadcasts());
final platformSettingsProvider =
    FutureProvider.autoDispose<PlatformSettings>((ref) => ref.watch(adminRepositoryProvider).settings());

final vendorServicesProvider =
    FutureProvider.autoDispose<List<VendorService>>((ref) => ref.watch(vendorRepositoryProvider).services());

// ───────────────────────── Organizer: vendors marketplace ─────────────────────────

final marketQueryProvider = StateProvider.autoDispose<String>((ref) => '');
final marketCategoryProvider = StateProvider.autoDispose<String?>((ref) => null);

/// The event the AI matches vendors against: the organizer's next event.
final matchEventProvider = FutureProvider.autoDispose<OrganizerEvent?>((ref) async {
  final events = await ref.watch(organizerEventsProvider.future);
  final open = events.where((e) => e.status != 'COMPLETED' && e.status != 'CANCELLED').toList()
    ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  return open.firstOrNull;
});

final marketplaceProvider = FutureProvider.autoDispose<List<VendorListing>>((ref) async {
  final event = await ref.watch(matchEventProvider.future);
  return ref.watch(organizerRepositoryProvider).marketplace(
        query: ref.watch(marketQueryProvider),
        category: ref.watch(marketCategoryProvider),
        eventId: event?.id,
      );
});

/// The organizer's RFQs with the quotations they received.
final organizerRfqsProvider = FutureProvider.autoDispose<List<Rfq>>((ref) => ref.watch(organizerRepositoryProvider).rfqs());
