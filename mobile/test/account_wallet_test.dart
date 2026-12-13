import 'package:eviq_mobile/core/calendar.dart';
import 'package:eviq_mobile/core/material.dart';
import 'package:eviq_mobile/core/token_storage.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/data/ticket_cache.dart';
import 'package:eviq_mobile/main.dart';
import 'package:eviq_mobile/models/booking.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:eviq_mobile/router.dart';
import 'package:eviq_mobile/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _NoCache extends TicketCache {
  @override
  Future<void> clear() async {}
  @override
  Future<void> save(List<Booking> bookings) async {}
  @override
  Future<({List<Booking> bookings, DateTime? syncedAt})> load() async => (bookings: <Booking>[], syncedAt: null);
}

class _SignedIn extends TokenStorage {
  _SignedIn(this.user);
  final AppUser user;
  @override
  Future<void> clear() async {}
  @override
  Future<void> save(AuthSession session) async {}
  @override
  Future<String?> readToken() async => 'demo';
  @override
  Future<AuthSession?> readSession() async => AuthSession(token: 'demo', user: user);
}

/// Scrolls a lazily built list until [finder] exists.
Future<void> reveal(WidgetTester tester, Finder finder) => tester.scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

/// Phase 3 (second round): wallet, AI assistant, profile fields, notification
/// preferences and sharing.
void main() {
  final attendee = MockStore.demoUsers.firstWhere((u) => u.role == UserRole.attendee);
  final organizer = MockStore.demoUsers.firstWhere((u) => u.role == UserRole.organizer);

  Future<ProviderContainer> openApp(WidgetTester tester, {AppUser? user, String lang = 'en', required String at}) async {
    final me = user ?? attendee;
    await initializeDateFormatting(lang);
    MockStore.instance.currentUser = me;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container =
        ProviderContainer(overrides: [tokenStorageProvider.overrideWithValue(_SignedIn(me)), ticketCacheProvider.overrideWithValue(_NoCache())]);
    addTearDown(container.dispose);
    container.read(localeProvider.notifier).state = Locale(lang);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const EviqApp()));
    await settle(tester);
    container.read(routerProvider).go(at);
    await settle(tester);
    return container;
  }

  group('profile data', () {
    test('personal fields, photo and notification switches live in the account repository', () async {
      MockStore.instance.currentUser = organizer;
      final repo = MockAccountRepository();
      final saved = await repo.updateProfile(
        name: 'Mona Adel',
        organizationName: 'Nile Horizon Events',
        details: const ProfileDetails(phone: ' +20 100 000 0000 ', bio: 'Hello', jobTitle: '  '),
      );
      expect(saved.phone, '+20 100 000 0000');
      expect(saved.bio, 'Hello');
      expect(saved.jobTitle, isNull, reason: 'blank means cleared');

      final withPhoto = await repo.uploadAvatar(filePath: '/tmp/me.png', fileName: 'me.png');
      expect(withPhoto.avatarUrl, '/tmp/me.png');
      expect((await repo.removeAvatar()).avatarUrl, isNull);

      expect(await repo.notificationPreferences(), const NotificationPreferences());
      final next = const NotificationPreferences().copyWith(smsEnabled: true, marketingAlerts: true);
      expect(await repo.updateNotificationPreferences(next), next);
      expect(await repo.notificationPreferences(), next);
    });

    test('notification preferences read the schema and the camelCase names', () {
      final a = NotificationPreferences.fromJson({'email_enabled': 0, 'sms_enabled': 1, 'booking_updates': true, 'marketing_alerts': false});
      expect((a.emailEnabled, a.smsEnabled, a.bookingUpdates, a.marketingAlerts), (false, true, true, false));
      final b = NotificationPreferences.fromJson(a.toJson());
      expect(b, a);
    });

    testWidgets('the edit form saves phone, job title and bio', (tester) async {
      final container = await openApp(tester, at: '/a/profile/edit');
      for (final k in ['profile-phone', 'profile-job', 'profile-company', 'profile-city', 'profile-country', 'profile-bio', 'profile-photo']) {
        await reveal(tester, find.byKey(ValueKey(k)));
        expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
      }
      await reveal(tester, find.byKey(const ValueKey('profile-phone')));
      await tester.enterText(find.byKey(const ValueKey('profile-phone')), '+20 111 222 3333');
      await tester.enterText(find.byKey(const ValueKey('profile-job')), 'Lead Designer');
      await tester.enterText(find.byKey(const ValueKey('profile-bio')), 'Loves events');
      await reveal(tester, find.byKey(const ValueKey('profile-save')));
      await tester.tap(find.byKey(const ValueKey('profile-save')));
      await settle(tester);
      final user = container.read(authControllerProvider).user!;
      expect(user.phone, '+20 111 222 3333');
      expect(user.jobTitle, 'Lead Designer');
      expect(user.bio, 'Loves events');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the notification switches save at once', (tester) async {
      final container = await openApp(tester, at: '/a/profile');
      final sms = find.byKey(const ValueKey('notif-sms'));
      await reveal(tester, sms);
      await tester.ensureVisible(sms);
      await tester.pump();
      final before = container.read(notificationPrefsProvider).value!.smsEnabled;
      await tester.tap(sms);
      await settle(tester);
      expect(container.read(notificationPrefsProvider).value!.smsEnabled, !before);
      expect((await tester.runAsync(() => container.read(accountRepositoryProvider).notificationPreferences()))!.smsEnabled, !before);
      expect(tester.takeException(), isNull);
    });
  });

  group('wallet', () {
    testWidgets('three tabs, a pending banner, and Pay now resumes the held booking', (tester) async {
      final container = await openApp(tester, at: '/a/tickets');
      final held = (await tester.runAsync(() => container.read(bookingRepositoryProvider).createBooking('1', {'tier-1': 1})))!;
      container.invalidate(myBookingsProvider);
      await settle(tester);
      expect(find.text('My bookings and tickets'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(find.byKey(const ValueKey('payment-pending')), findsOneWidget);
      await tester.tap(find.text('All'));
      await settle(tester);
      final pay = find.byKey(ValueKey('pay-${held.id}'));
      await tester.scrollUntilVisible(pay, 200, scrollable: find.descendant(of: find.byType(RefreshIndicator).first, matching: find.byType(Scrollable)).first);
      expect(pay, findsOneWidget);
      // Unpaid tickets show as reserved and have no QR yet.
      expect(find.text('Reserved'), findsWidgets);
      await tester.ensureVisible(find.byKey(ValueKey('toggle-${held.id}')));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('toggle-${held.id}')));
      await tester.pump();
      expect(find.byKey(ValueKey('ticket-${held.tickets.first.id}')), findsNothing);
      await tester.ensureVisible(pay);
      await tester.pump();
      await tester.tap(pay);
      await settle(tester);
      expect(find.text('Checkout'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the wallet reads right to left in Arabic', (tester) async {
      await openApp(tester, at: '/a/tickets', lang: 'ar');
      expect(find.text('حجوزاتي وتذاكري'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a ticket pass offers the calendar and the share sheet', (tester) async {
      final container = await openApp(tester, at: '/a/tickets');
      final bookings = (await tester.runAsync(() => container.read(bookingRepositoryProvider).myBookings()))!;
      final ticket = bookings.expand((b) => b.tickets).firstWhere((t) => t.status == TicketStatus.confirmed);
      container.read(routerProvider).go('/a/ticket/${ticket.id}');
      await settle(tester);
      await reveal(tester, find.byKey(const ValueKey('add-to-calendar')));
      expect(find.byKey(const ValueKey('add-to-calendar')), findsOneWidget);
      expect(find.byKey(const ValueKey('share-ticket')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('the calendar link carries title, UTC times and place', () {
      final uri = calendarLink(title: 'Tech Summit', start: DateTime.utc(2027, 3, 14, 9), end: DateTime.utc(2027, 3, 14, 17), location: 'Cairo');
      expect(uri.host, 'calendar.google.com');
      expect(uri.queryParameters['text'], 'Tech Summit');
      expect(uri.queryParameters['dates'], '20270314T090000Z/20270314T170000Z');
      expect(uri.queryParameters['location'], 'Cairo');
      // No end time: two hours.
      expect(calendarLink(title: 't', start: DateTime.utc(2027, 1, 1, 10)).queryParameters['dates'], '20270101T100000Z/20270101T120000Z');
    });
  });

  group('share', () {
    testWidgets('event details have a share button', (tester) async {
      await openApp(tester, at: '/a/event/1');
      expect(find.byKey(const ValueKey('share-event')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('AI assistant', () {
    testWidgets('quick prompts send, active filters appear and can be removed, clear resets', (tester) async {
      final container = await openApp(tester, at: '/a/ai');
      expect(find.text('AI Event Assistant'), findsOneWidget);
      expect(find.byKey(const ValueKey('ai-slots')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('prompt-0')));
      await settle(tester);
      expect(find.byKey(const ValueKey('ai-slots')), findsOneWidget);
      final slots = container.read(aiChatProvider).slots;
      expect(slots, isNotEmpty);
      final key = slots.keys.first;
      await tester.tap(find.descendant(of: find.byKey(ValueKey('slot-$key')), matching: find.byTooltip('Remove filter')));
      await settle(tester);
      expect(container.read(aiChatProvider).slots.containsKey(key), isFalse);

      await tester.tap(find.byKey(const ValueKey('ai-clear')));
      await settle(tester);
      expect(container.read(aiChatProvider).messages, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Arabic assistant renders', (tester) async {
      await openApp(tester, at: '/a/ai', lang: 'ar');
      expect(find.text('مساعد الفعاليات الذكي'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
