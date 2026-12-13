import 'package:eviq_mobile/core/api_client.dart';
import 'package:eviq_mobile/core/l10n.dart';
import 'package:eviq_mobile/core/material.dart';
import 'package:eviq_mobile/core/token_storage.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/data/ticket_cache.dart';
import 'package:eviq_mobile/main.dart';
import 'package:eviq_mobile/models/booking.dart';
import 'package:eviq_mobile/models/organizer.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:eviq_mobile/models/vendor.dart';
import 'package:eviq_mobile/router.dart';
import 'package:eviq_mobile/state/providers.dart';
import 'package:eviq_mobile/widgets/nav_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _NoCache extends TicketCache {
  @override
  Future<void> clear() async {}
}

class _Storage extends TokenStorage {
  _Storage(this.user);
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

/// Phase 4: the organizer's screens match the website (docs/TEAM_ALIGNMENT.md):
/// command center, bookings, AI planner, RFQ management and settings, plus the
/// overview, My Events and the gate entry.
void main() {
  final store = MockStore.instance;
  final mona = MockStore.demoUsers.firstWhere((u) => u.role == UserRole.organizer);
  final organizer = MockOrganizerRepository();

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  /// Brings the widget on screen (the phone is 360 dp wide; lists build lazily) and taps it.
  Future<void> tapKey(WidgetTester tester, String key, {Finder? scrollable}) async {
    final f = find.byKey(ValueKey(key));
    // Built but scrolled out (a chip row), or not built yet (a lazy list).
    if (find.byKey(ValueKey(key), skipOffstage: false).evaluate().isEmpty) {
      await tester.scrollUntilVisible(f, 300, scrollable: scrollable ?? find.byType(Scrollable).first);
    }
    await tester.ensureVisible(find.byKey(ValueKey(key), skipOffstage: false));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(f);
    await settle(tester);
  }

  Future<ProviderContainer> openApp(WidgetTester tester, {String lang = 'en', required String at}) async {
    await initializeDateFormatting(lang);
    store.currentUser = mona;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(overrides: [tokenStorageProvider.overrideWithValue(_Storage(mona)), ticketCacheProvider.overrideWithValue(_NoCache())]);
    addTearDown(container.dispose);
    container.read(localeProvider.notifier).state = Locale(lang);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const EviqApp()));
    await settle(tester);
    container.read(routerProvider).go(at);
    await settle(tester);
    return container;
  }

  group('data', () {
    setUp(() => store.currentUser = mona);

    test('attendees: the tickets sold for the organizer\'s events, by event', () async {
      final all = await organizer.attendees();
      expect(all, isNotEmpty);
      expect(all.every((a) => a.status == TicketStatus.confirmed || a.status == TicketStatus.used), isTrue);
      final one = await organizer.attendees(eventId: '1');
      expect(one.every((a) => a.eventId == '1'), isTrue);
      expect(await organizer.attendees(eventId: 'nope'), isEmpty);
      expect(AttendeeRecord.toCsv(one).split('\n').first, 'Attendee,Event,Tier,Ticket code,Seat,Status');
    });

    test('the AI plan scales with the attendees and speaks Arabic on request', () async {
      final base = await organizer.logisticsPlan(const LogisticsRequest(eventType: 'Tech Conference', attendees: 500, budget: 120000, city: 'Cairo'));
      expect(base.length, 6);
      expect(base.where((i) => i.selected).length, 5); // the catering line starts unticked, as on the website
      final big = await organizer.logisticsPlan(const LogisticsRequest(eventType: 'Tech Conference', attendees: 1000, budget: 300000, city: 'Cairo'));
      expect(big.first.costMin, base.first.costMin * 2);
      expect(big.last.quantity, 1000); // "Pax / Day" lines follow the head count
      final ar = await organizer.logisticsPlan(const LogisticsRequest(eventType: 'Tech Conference', attendees: 500, budget: 1, city: 'Cairo', language: 'ar'));
      expect(ar.first.name, contains('نظام صوتي'));
      await expectLater(
          organizer.logisticsPlan(const LogisticsRequest(eventType: 'Workshop', attendees: 0, budget: 1, city: 'Cairo')),
          throwsA(isA<ApiException>()));
    });

    test('an RFQ keeps its line items; the events carry their confirmed sales', () async {
      final rfq = await organizer.sendRfq(
        vendorIds: [MockStore.vendorId],
        eventId: '1',
        service: 'Sound & Audio',
        budget: 40000,
        requirements: 'PA system',
        items: const [RfqItem(name: 'Line Array PA', quantity: 2, unit: 'Sets', specs: '6 mics')],
      );
      expect(rfq.items.single.name, 'Line Array PA');
      expect((await organizer.rfqs()).firstWhere((r) => r.id == rfq.id).items.single.quantity, 2);
      final events = await organizer.myEvents();
      final summit = store.events['1']!;
      expect(events.firstWhere((e) => e.id == '1').revenue, summit.ticketTypes.fold<int>(0, (a, t) => a + (t.capacity - t.remaining) * t.price));
      expect(events.every((e) => (e.category ?? '').isNotEmpty), isTrue);
    });

    test('the item list of the AI plan becomes RFQ items', () {
      const item = LogisticsItem(id: 'x', category: 'Sound & Audio', name: 'PA', quantity: 3, unit: 'Sets', costMin: 1, costMax: 2, specs: 's');
      final r = item.toRfqItem();
      expect([r.name, r.quantity, r.unit, r.specs], ['PA', 3, 'Sets', 's']);
    });
  });

  test('every tab of the website\'s organizer sidebar has an entry, in its section', () {
    final nav = navFor(UserRole.organizer);
    final more = {for (final d in nav.more) d.id: d};
    for (final id in ['command', 'checkin', 'bookings', 'planner', 'rfqs', 'reviews', 'settings']) {
      expect(more[id], isNotNull, reason: id);
      expect(more[id]!.pushed, isTrue, reason: id);
      expect(more[id]!.sectionKey, isNotNull, reason: id);
    }
    expect(more['command']!.sectionKey, 'sec_operationsGate');
    expect(more['planner']!.sectionKey, 'sec_aiProcurement');
    expect(more['settings']!.sectionKey, 'sec_feedbackSettings');
    expect(nav.bar.map((d) => d.id), ['home', 'events', 'create', 'vendors']);
  });

  for (final lang in ['en', 'ar']) {
    group('screens ($lang)', () {
      final s = S(Locale(lang));

      testWidgets('overview: banner, six KPIs, events with the command center, AI planner card', (tester) async {
        await openApp(tester, lang: lang, at: '/o/home');
        expect(find.byKey(const ValueKey('welcome-banner')), findsOneWidget);
        for (final k in ['totalEvents', 'ticketsSold', 'totalRevenue', 'liveCheckedIn', 'activeRfqs', 'serviceOrders']) {
          expect(find.text(s.t(k)), findsWidgets, reason: k);
        }
        await tester.scrollUntilVisible(find.byKey(const ValueKey('open-command-1')), 300, scrollable: find.byType(Scrollable).first);
        expect(find.byKey(const ValueKey('open-command-1')), findsOneWidget);
        await tester.scrollUntilVisible(find.byKey(const ValueKey('planner-card')), 300, scrollable: find.byType(Scrollable).first);
      });

      testWidgets('command center: tabs, tier list, adding a tier to a published event', (tester) async {
        await openApp(tester, lang: lang, at: '/o/command?event=1');
        expect(find.text(s.t('commandCenter')), findsWidgets);
        expect(find.text('Tech Summit Cairo 2026'), findsWidgets);
        await tapKey(tester, 'command-tiers');
        expect(find.byKey(const ValueKey('add-tiers')), findsOneWidget);
        await tapKey(tester, 'add-tiers');
        await tester.enterText(find.byKey(const ValueKey('tier-name')), 'Early Bird $lang');
        await tester.enterText(find.byKey(const ValueKey('tier-price')), '120');
        await tester.enterText(find.byKey(const ValueKey('tier-capacity')), '40');
        await tapKey(tester, 'tier-save');
        expect(find.text('Early Bird $lang'), findsOneWidget);
        final saved = await tester.runAsync(() => organizer.eventDraft('1'));
        expect(saved!.tickets.any((t) => t.name == 'Early Bird $lang' && t.capacity == 40), isTrue);
        // The agenda of a published event is locked: no "add session" button.
        await tapKey(tester, 'command-agenda');
        expect(find.byKey(const ValueKey('add-agenda')), findsNothing);
        await tapKey(tester, 'command-bookings');
        expect(find.text('Sara Mansour'), findsWidgets);
      });

      testWidgets('bookings: search and the checked-in filter', (tester) async {
        await openApp(tester, lang: lang, at: '/o/bookings');
        expect(find.text('Sara Mansour'), findsWidgets);
        await tester.enterText(find.byKey(const ValueKey('attendee-search')), 'zzz-nobody');
        await settle(tester);
        expect(find.text(s.t('noAttendees')), findsOneWidget);
        await tester.enterText(find.byKey(const ValueKey('attendee-search')), 'sara');
        await settle(tester);
        expect(find.text('Sara Mansour'), findsWidgets);
        await tapKey(tester, 'attendee-filter-checkedIn');
        expect(find.text(s.t('noAttendees')), findsOneWidget); // nobody has been scanned yet
      });

      testWidgets('AI planner: a plan opens at once, unticking a line lowers the total, and it converts to an RFQ', (tester) async {
        await openApp(tester, lang: lang, at: '/o/planner');
        await tester.scrollUntilVisible(find.byKey(const ValueKey('planner-total')), 300, scrollable: find.byType(Scrollable).first);
        final before = tester.widget<Text>(find.byKey(const ValueKey('planner-total'))).data;
        await tester.scrollUntilVisible(find.byKey(const ValueKey('plan-log-1')), 300, scrollable: find.byType(Scrollable).first);
        await tapKey(tester, 'plan-log-1');
        await tester.scrollUntilVisible(find.byKey(const ValueKey('planner-total')), -300, scrollable: find.byType(Scrollable).first);
        expect(tester.widget<Text>(find.byKey(const ValueKey('planner-total'))).data, isNot(before));
        await tapKey(tester, 'planner-to-rfq');
        expect(find.text(s.t('createRfqTitle')), findsOneWidget);
      });

      testWidgets('RFQ management: the website\'s RFQs, and a new one with line items', (tester) async {
        final container = await openApp(tester, lang: lang, at: '/o/rfqs');
        final before = container.read(organizerRfqsProvider).value!.length;
        expect(find.textContaining('RFQ-2026'), findsWidgets);
        await tapKey(tester, 'new-rfq');
        await tester.enterText(find.byKey(const ValueKey('rfq-item-name-0')), 'Wireless mics');
        await tester.ensureVisible(find.byKey(const ValueKey('rfq-publish')));
        await tapKey(tester, 'rfq-publish');
        final after = container.read(organizerRfqsProvider).value!;
        expect(after.length, before + 1);
        expect(after.first.items.single.name, 'Wireless mics');
      });

      testWidgets('settings: saves the organization and keeps the email fixed', (tester) async {
        final container = await openApp(tester, lang: lang, at: '/o/settings');
        expect(tester.widget<TextFormField>(find.byKey(const ValueKey('settings-email'))).enabled, isFalse);
        await tester.enterText(find.byKey(const ValueKey('settings-org')), 'Nile Horizon Events Co.');
        await tester.ensureVisible(find.byKey(const ValueKey('settings-save')));
        await tapKey(tester, 'settings-save');
        expect(container.read(authControllerProvider).user?.organizationName, 'Nile Horizon Events Co.');
        expect(find.text(s.t('settingsSaved')), findsOneWidget);
        // restore the demo organization for the other tests
        await tester.runAsync(() => MockAccountRepository().updateProfile(name: mona.name, organizationName: 'Nile Horizon Events'));
      });

      testWidgets('the gate entry lists the live events', (tester) async {
        await openApp(tester, lang: lang, at: '/o/checkin');
        expect(find.text(s.t('liveGateScanner')), findsWidgets);
        expect(find.text(s.t('openScanner')), findsWidgets);
      });

      testWidgets('vendor reviews open', (tester) async {
        await openApp(tester, lang: lang, at: '/o/reviews');
        expect(find.text(s.t('vendorReviewsTitle')), findsWidgets);
      });

      testWidgets('My Events: search narrows the list and each card opens its command center', (tester) async {
        await openApp(tester, lang: lang, at: '/o/events');
        await tapKey(tester, 'events-cat-Health & Wellness');
        expect(find.text('Tech Summit Cairo 2026'), findsNothing);
        await tapKey(tester, 'events-cat-Technology');
        expect(find.text('Tech Summit Cairo 2026'), findsWidgets);
        await tapKey(tester, 'events-cat-all');
        await tester.enterText(find.byKey(const ValueKey('events-search')), 'zzz-nothing');
        await settle(tester);
        expect(find.text(s.t('noEventsMatch')), findsOneWidget);
        await tester.enterText(find.byKey(const ValueKey('events-search')), 'summit');
        await settle(tester);
        await tapKey(tester, 'manage-1', scrollable: find.descendant(of: find.byType(TabBarView), matching: find.byType(Scrollable)).first);
        expect(find.text(s.t('commandCenter')), findsWidgets);
      });
    });
  }
}
