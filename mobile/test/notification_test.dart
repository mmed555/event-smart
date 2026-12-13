import 'package:eviq_mobile/core/api_client.dart';
import 'package:eviq_mobile/core/l10n.dart';
import 'package:eviq_mobile/core/material.dart';
import 'package:eviq_mobile/core/theme.dart';
import 'package:eviq_mobile/core/token_storage.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/features/notifications/notifications_screen.dart';
import 'package:eviq_mobile/models/event_draft.dart';
import 'package:eviq_mobile/models/notification.dart';
import 'package:eviq_mobile/models/service_order.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:eviq_mobile/models/vendor.dart';
import 'package:eviq_mobile/state/providers.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _SignedIn extends TokenStorage {
  _SignedIn(this.user);
  final AppUser user;
  @override
  Future<String?> readToken() async => 'demo';
  @override
  Future<AuthSession?> readSession() async => AuthSession(token: 'demo', user: user);
}

void main() {
  final store = MockStore.instance;
  final users = MockStore.demoUsers;
  final attendee = users[0], organizer = users[1], vendorUser = users[2], admin = users[3];
  final notifications = MockNotificationRepository();
  void as(AppUser u) => store.currentUser = u;
  Future<List<AppNotification>> inbox(AppUser u) async {
    as(u);
    return (await notifications.feed()).items;
  }

  test('type names match the API and unknown types still parse', () {
    expect(notificationTypeToApi(NotificationType.serviceOrderUpdated), 'SERVICE_ORDER_UPDATED');
    expect(notificationTypeFromApi('KYC_VERIFIED'), NotificationType.kycVerified);
    final n = AppNotification.fromJson({'id': 'x', 'type': 'SOMETHING_NEW', 'title': 'Hello', 'message': 'From the server'});
    expect(n.type, NotificationType.other);
    expect(n.route(UserRole.attendee), isNull);
    final o = AppNotification.fromJson({'id': 'y', 'type': 'SERVICE_ORDER_UPDATED', 'data': {'serviceOrderId': 'so1'}});
    expect(o.route(UserRole.vendor), '/v/order/so1');
    expect(o.route(UserRole.organizer), '/o/order/so1');
  });

  test("the attendee starts with the website's three notifications; nobody sees another's", () async {
    final items = await inbox(attendee);
    expect(items.map((n) => n.type).toSet(),
        {NotificationType.bookingConfirmed, NotificationType.aiMatch, NotificationType.eventReminder});
    expect(items.first.createdAt.isAfter(items.last.createdAt), isTrue, reason: 'newest first');
    expect(items.where((n) => !n.read).length, 2);
    expect(items.first.route(UserRole.attendee), '/a/tickets');
    expect(await inbox(admin), isEmpty);
  });

  test('mark one read, then all; the unread count follows', () async {
    as(attendee);
    final before = await notifications.feed();
    expect(before.unread, greaterThan(0));
    final first = before.items.firstWhere((n) => !n.read);
    await notifications.markRead(first.id);
    expect((await notifications.feed()).unread, before.unread - 1);
    await notifications.markAllRead();
    expect((await notifications.feed()).unread, 0);
  });

  test('business events notify the other side', () async {
    // The organizer submits an event -> the Super Admin.
    as(organizer);
    final draft = EventDraft()
      ..title = 'Cairo Robotics Day'
      ..schedule.add(ScheduleSlot(date: DateTime.now().add(const Duration(days: 30))))
      ..tickets.add(TicketTierDraft(name: 'Regular', price: 100, capacity: 200));
    final created = await MockOrganizerRepository().createEvent(draft, submit: true);
    expect((await inbox(admin)).first.type, NotificationType.eventSubmitted);

    // The Super Admin rejects it -> the organizer, with the reason.
    as(admin);
    await MockAdminRepository().decideEvent(created.id, approve: false, reason: 'Add speakers');
    final rejected = (await inbox(organizer)).first;
    expect(rejected.type, NotificationType.eventRejected);
    expect(rejected.data['reason'], 'Add speakers');

    // The admin verifies a company in the KYC queue -> that company.
    as(admin);
    await MockAdminRepository().decideKyc('KYC-2026-001', status: KycStatus.verified);
    expect(store.notifications['KYC-2026-001']!.first.type, NotificationType.kycVerified);

    // Organizer sends an RFQ (only to verified vendors) -> the vendor.
    as(organizer);
    final rfq = await MockOrganizerRepository()
        .sendRfq(vendorIds: [MockStore.vendorId], eventId: '7', service: 'Sound & Audio', budget: 9000, requirements: 'Two mics');
    expect((await inbox(vendorUser)).first.type, NotificationType.rfqReceived);

    // The vendor quotes -> the organizer.
    as(vendorUser);
    await MockVendorRepository().submitQuote(rfq.id,
        items: const [QuoteItem(name: 'PA', quantity: 1, unitPrice: 8500)], validUntil: DateTime.now(), terms: '');
    final quote = (await inbox(organizer)).first;
    expect(quote.type, NotificationType.quoteReceived);
    expect(quote.data['total'], '8500');

    // Organizer selects SoundWave on rfq-201 -> a new order for the winner,
    // "not selected" for the competing quotes.
    as(organizer);
    final order = await MockOrganizerRepository().selectQuotation('rfq-201', 'quote-401');
    final vendorInbox = await inbox(vendorUser);
    expect(vendorInbox.first.type, NotificationType.serviceOrderCreated);
    expect(vendorInbox.first.data['serviceOrderId'], order.id);
    expect(vendorInbox[1].type, NotificationType.quoteAccepted);
    expect(store.notifications['ven-2']!.first.type, NotificationType.quoteLost);
    expect(store.notifications['ven-3']!.first.type, NotificationType.quoteLost);

    // Vendor accepts the order -> the organizer sees the new status.
    as(vendorUser);
    await MockVendorRepository().acceptServiceOrder(order.id);
    final update = (await inbox(organizer)).first;
    expect(update.type, NotificationType.serviceOrderUpdated);
    expect(serviceOrderStatusFromApi(update.data['status']), ServiceOrderStatus.accepted);
  });

  test('a cancelled booking frees its seats for the first person on the waiting list', () async {
    const waiting = AppUser(id: 'usr_9', name: 'Laila', email: 'laila@demo.eg', role: UserRole.attendee);
    as(waiting);
    await MockEventRepository().joinWaitingList('1', 'tier-2');
    final vipBefore = store.events['1']!.ticketTypes.firstWhere((t) => t.id == 'tier-2').remaining;
    as(attendee);
    await MockBookingRepository().cancelBooking('BK-2026-01942'); // Ahmed's three Tech Summit tickets
    final promoted = (store.notifications['usr_9'] ?? []).first;
    expect(promoted.type, NotificationType.waitlistPromoted);
    expect(promoted.data['ticketType'], 'VIP Pass');
    expect(store.waitlists['tier-2'], isEmpty);
    expect(store.events['1']!.ticketTypes.firstWhere((t) => t.id == 'tier-2').remaining, vipBefore + 1);
    await expectLater(MockBookingRepository().cancelBooking('BK-2026-01942'), throwsA(isA<ApiException>()));
  });

  test("the live feed only delivers the signed-in user's notifications", () async {
    as(organizer);
    final got = <AppNotification>[];
    final sub = notifications.watch().listen(got.add);
    store.notify(MockStore.vendorId, NotificationType.kycVerified, {});
    store.notify(MockStore.organizerId, NotificationType.eventApproved, {'eventId': '8', 'eventTitle': 'Egypt Science & Quantum Forum'});
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    expect(got.map((n) => n.type), [NotificationType.eventApproved]);
  });

  test("text is written in the user's language and falls back to the server text", () {
    final en = S(const Locale('en')), ar = S(const Locale('ar'));
    final order = AppNotification(
      id: '1',
      type: NotificationType.serviceOrderUpdated,
      createdAt: _t,
      data: {'orderCode': 'SO-2026-0014', 'status': 'IN_PROGRESS', 'eventTitle': 'AI Builders Meetup #12'},
    );
    expect(notificationText(en, order).title, 'Service order: In progress');
    expect(notificationText(ar, order).title, 'طلب الخدمة: قيد التنفيذ');
    expect(notificationText(en, order).body, 'SO-2026-0014 · AI Builders Meetup #12');

    // Data missing: use the server's message instead of showing "{reason}".
    final bare = AppNotification(id: '2', type: NotificationType.kycRejected, createdAt: _t, message: 'Tax card expired');
    expect(notificationText(en, bare).body, 'Tax card expired');
  });

  testWidgets('the bell shows the unread count and the list opens from it', (tester) async {
    await initializeDateFormatting('en');
    as(vendorUser);
    final container = ProviderContainer(overrides: [tokenStorageProvider.overrideWithValue(_SignedIn(vendorUser))]);
    addTearDown(container.dispose);
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: ThemeData(extensions: const [AppPalette.light]),
        localizationsDelegates: const [S.delegate, GlobalWidgetsLocalizations.delegate],
        supportedLocales: S.supportedLocales,
        home: Scaffold(appBar: AppBar(actions: const [NotificationBell()]), body: const NotificationsScreen()),
      ),
    ));
    store.notify(MockStore.vendorId, NotificationType.rfqReceived,
        {'rfqId': 'rfq_103', 'organizerName': 'MedEvent Global', 'service': 'Visual & LED Screens', 'eventTitle': 'Egypt Healthcare & Pharma Expo'});
    await settle();

    final unread = container.read(unreadNotificationsProvider);
    expect(unread, greaterThan(0));
    expect(find.text('$unread'), findsOneWidget); // the badge
    expect(find.text('Mark all read'), findsOneWidget);

    // Arrives live while the screen is open.
    store.notify(MockStore.vendorId, NotificationType.reviewReceived, {'rating': 4, 'organizerName': 'Nile Horizon Events', 'eventTitle': 'Demo'});
    await settle();
    expect(container.read(unreadNotificationsProvider), unread + 1);
    expect(find.text('New review · 4★'), findsOneWidget);

    await tester.tap(find.text('Mark all read'));
    await settle();
    expect(container.read(unreadNotificationsProvider), 0);
    expect(find.text('Mark all read'), findsNothing);
  });
}

final _t = DateTime(2026, 11, 20, 10);
