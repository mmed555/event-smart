// The Material and Cupertino localization delegates are deprecated with Flutter 3.47 (see lib/core/material.dart).
// ignore_for_file: deprecated_member_use

import 'package:eviq_mobile/core/api_client.dart';
import 'package:eviq_mobile/core/l10n.dart';
import 'package:eviq_mobile/core/material.dart';
import 'package:eviq_mobile/core/theme.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/features/admin/admin_home_screen.dart';
import 'package:eviq_mobile/features/admin/broadcast_screen.dart';
import 'package:eviq_mobile/features/admin/categories_screen.dart';
import 'package:eviq_mobile/features/admin/event_approvals_screen.dart';
import 'package:eviq_mobile/features/admin/event_review_screen.dart';
import 'package:eviq_mobile/features/admin/kyc_queue_screen.dart';
import 'package:eviq_mobile/features/admin/kyc_review_screen.dart';
import 'package:eviq_mobile/features/governance/admin_users_screen.dart';
import 'package:eviq_mobile/models/governance.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:eviq_mobile/models/vendor.dart';
import 'package:eviq_mobile/features/admin/platform_settings_screen.dart';
import 'package:eviq_mobile/features/admin/system_health_screen.dart';
import 'package:eviq_mobile/models/admin.dart';
import 'package:eviq_mobile/models/platform.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Phase 6: the Super Admin's overview and the four platform screens
/// (categories, system health, broadcast, settings), against the demo backend.
void main() {
  final admin = MockAdminRepository();
  Matcher refusedWith(int code) => throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', code));

  group('demo data sends every figure the website prints', () {
    test('overview: no zero where the website shows a number', () async {
      final o = await admin.overview();
      expect(o.totalUsers, greaterThan(0));
      expect((o.totalEvents, o.totalBookings, o.verifiedVendors, o.revenue), (148, 11930, 46, 1840000));
      expect((o.usersGrowth, o.eventsGrowth, o.bookingsGrowth, o.kycCoverage), (9.1, 12.0, 15.3, 100));
      expect((o.audienceUsers, o.issuedTickets, o.attendanceRate, o.avgTicketPrice), (8214, 18420, 88.4, 154));
      expect((o.refundedTickets, o.refundedPercent), (42, 0.2));
      expect((o.verifiedOrganizers, o.publishedEvents, o.completedEvents), (312, 42, 96));
      expect((o.activeRfqs, o.quotesSubmitted, o.contractsAwarded, o.avgResponseHours), (68, 342, 89, 4.2));
      expect((o.aiSuggestions, o.slotExtractionRate, o.scansToday), (24810, 94.6, 4120));
      expect(o.gateVerifySeconds, 0.29);
      expect(o.growth.length, 8);
      expect(o.categories.map((c) => c.count), [42, 28, 24, 19, 11]);
      expect(o.latestPendingEvent, isNotNull);
      expect(o.latestPendingKyc, isNotNull);
      expect(o.latestOpenDispute, isNotNull);
      expect(o.actionNeeded, o.pendingEvents + o.pendingKyc + o.openDisputes);
    });

    test('overview JSON reads the same fields back', () {
      final o = AdminOverview.fromJson({
        'totalUsers': 6,
        'pendingEvents': 2,
        'issuedTickets': '18,420',
        'attendanceRate': 88.4,
        'growth': [
          {'month': 'Jul', 'users': 25, 'bookings': 18},
        ],
        'categories': [
          {'name': 'Technology & AI', 'count': 42, 'percent': 38},
        ],
      });
      expect((o.totalUsers, o.pendingEvents, o.issuedTickets, o.attendanceRate), (6, 2, 18420, 88.4));
      expect(o.growth.single.bookings, 18);
      expect(o.categories.single.percent, 38);
    });

    test('system health: six healthy services, five telemetry events and the cards', () async {
      final h = await admin.systemHealth();
      expect(h.services.length, 6);
      expect(h.allHealthy, isTrue);
      expect(h.events.length, 5);
      expect((h.apiLatencyMs, h.apiSuccessRate, h.aiLatencyMs, h.aiUptimePercent), (42, 99.94, 118, 99.85));
      expect((h.redisHitPercent, h.cpuLoadPercent, h.kycVaultPercent), (94.6, 18.2, 100));
      expect((h.activeGateSockets, h.gateThroughputPerMin, h.totalCheckinsToday), (14, 180, 4120));
      expect((h.dbConnections, h.dbMaxConnections, h.avgTokensPerQuery), (18, 64, 420));
    });
  });

  group('existing admin screens match the website', () {
    test('users: status filter, phone search, dossier counters and the audit trail', () async {
      final suspended = await admin.users(status: AccountStatus.suspended);
      expect(suspended.map((u) => u.id), ['USR-105']);
      expect((await admin.users(status: AccountStatus.active)).any((u) => u.id == 'USR-105'), isFalse);
      expect((await admin.users(query: '+20 106 555 4321')).single.id, 'USR-104');

      final karim = (await admin.users(query: 'karim@techevents')).single;
      expect((karim.eventsCount, karim.volumeEgp, karim.nameAr), (6, 420000, 'كريم مصطفى'));
      expect(karim.auditLog.map((e) => e.id), ['LOG-01', 'LOG-02']);
      expect(karim.auditLog.first.actionAr, 'إنشاء فعالية جديدة');
      final tarek = (await admin.users(query: 'tarek@soundwave')).single;
      expect((tarek.rfqsCount, tarek.volumeEgp), (14, 310000));
      expect((await admin.users(query: 'ahmed.hassan@gmail')).single.bookingsCount, 8);

      // A suspension and a reactivation are written to the trail.
      await admin.suspendUser('USR-103', reason: 'Spam');
      var salma = (await admin.users(query: 'salma@fintech')).single;
      expect(salma.auditLog.first.action, 'Account Suspended');
      expect(salma.auditLog.first.actor, 'Super Admin');
      await admin.reactivateUser('USR-103');
      salma = (await admin.users(query: 'salma@fintech')).single;
      expect(salma.auditLog.first.action, 'Account Reactivated');
      expect(salma.auditLog.length, 3);
    });

    test('users: add a user (any role), refuse a bad or repeated e-mail, start suspended', () async {
      final made = await admin.createUser(const NewUser(role: UserRole.vendor, name: 'Nadia Samir', nameAr: 'نادية سمير', email: 'Nadia@Example.com'));
      expect((made.role, made.email, made.suspended), (UserRole.vendor, 'nadia@example.com', false));
      expect(made.auditLog.single.action, 'Account Created');
      await expectLater(admin.createUser(const NewUser(role: UserRole.attendee, name: 'Again', email: 'nadia@example.com')), refusedWith(409));
      await expectLater(admin.createUser(const NewUser(role: UserRole.attendee, name: 'X', email: 'not-an-email')), refusedWith(422));
      final held = await admin.createUser(const NewUser(role: UserRole.organizer, name: 'Held', email: 'held@example.com', active: false));
      expect(held.suspended, isTrue);
      expect(const NewUser(role: UserRole.attendee, name: 'A', email: 'a@b.eg', active: false).toJson()['status'], 'SUSPENDED');
    });

    test('KYC queue: the website\'s four companies, with numbers, dates and contacts', () async {
      final q = await admin.kycQueue();
      final nile = q.firstWhere((r) => r.vendorId == 'KYC-2026-002');
      expect(nile.contactPerson, 'Eng. Mostafa Nour');
      expect(nile.phone, '+20 102 444 3322');
      expect((nile.establishedYear, nile.commercialRegistrationNumber, nile.taxRegistrationNumber), (2020, 'CR-209184', '419-725-881'));
      expect(nile.submittedAt, DateTime(2026, 11, 16, 14, 40));
      final cr = nile.kyc.documents[KycDocType.commercialRegister]!;
      expect((cr.issueDate, cr.expiryDate, cr.expired), (DateTime(2024, 1, 15), DateTime(2027, 1, 14), false));
      final apex = q.firstWhere((r) => r.vendorId == 'KYC-2026-003');
      expect(apex.kyc.status, KycStatus.revisionRequested);
      expect(apex.kyc.rejectionReason, contains('300dpi'));
      expect(apex.kyc.documents[KycDocType.commercialRegister]!.expired, isTrue);
      expect(q.where((r) => r.kyc.status == KycStatus.pending).length, 2);
    });

    test('KYC: a revision request needs notes, then records the review date', () async {
      await expectLater(admin.decideKyc('KYC-2026-003', status: KycStatus.revisionRequested), refusedWith(422));
      final r = await admin.decideKyc('KYC-2026-003', status: KycStatus.revisionRequested, reason: 'Re-upload the register in 300 dpi');
      expect(r.kyc.status, KycStatus.revisionRequested);
      expect(r.kyc.rejectionReason, 'Re-upload the register in 300 dpi');
      expect(r.reviewedAt, isNotNull);
    });

    test('events: tiers, agenda and organizer of the website\'s moderation queue; emergency suspend', () async {
      final fin = await admin.eventReview('901');
      expect(fin.tiers.map((t) => (t.name, t.price, t.capacity)), [('Standard Pass', 650, 400), ('VIP Investor Pass', 1800, 200)]);
      expect(fin.agenda.length, 3);
      expect(fin.agenda.first.time, '09:30 AM');
      expect((fin.organizerEmail, fin.venueConfirmed, fin.pricingValid, fin.contentClean), ('salma@fintechforum.org', true, true, true));
      expect((await admin.eventReview('902')).agenda.single.title, contains('Kubernetes'));

      await expectLater(admin.cancelEvent('901', reason: 'x'), refusedWith(409)); // still pending: not live
      final beats = await admin.eventReview('903');
      expect(beats.isLive, isTrue);
      await expectLater(admin.cancelEvent('903', reason: ' '), refusedWith(422));
      await admin.cancelEvent('903', reason: 'Permit withdrawn');
      final after = await admin.eventReview('903');
      expect((after.status, after.rejectionReason), ('CANCELLED', 'Permit withdrawn'));
      await expectLater(admin.cancelEvent('903', reason: 'again'), refusedWith(409));
    });

    test('events and KYC JSON read the website shapes', () {
      final e = EventReview.fromJson({
        'id': 901,
        'title': 'Fintech',
        'organizerName': 'Salma',
        'date': '2026-12-12T09:00:00',
        'status': 'PendingApproval',
        'tiers': [
          {'name': 'Standard', 'price': 650, 'capacity': 400},
        ],
        'agenda': [
          {'time': '09:30 AM', 'title': 'Open Banking'},
        ],
        'complianceCheck': {'venueConfirmed': true, 'pricingValid': false, 'termsAccepted': true, 'aiContentClean': true},
      });
      expect((e.tiers.single.price, e.agenda.single.time, e.pricingValid, e.isPending), (650, '09:30 AM', false, true));
      final u = AdminUser.fromJson({
        'id': 'USR-1',
        'name': 'Karim',
        'email': 'k@x.eg',
        'role': 'organizer',
        'active': true,
        'joinedDate': '2025-08-12',
        'eventsCount': 6,
        'spentOrEarned': 'EGP 420,000',
        'auditLog': [
          {'id': 'LOG-01', 'action': 'Created Event', 'timestamp': '2026-11-15 14:20', 'details': 'x', 'actor': 'Self'},
        ],
      });
      expect((u.eventsCount, u.volumeEgp, u.auditLog.single.at), (6, 420000, DateTime(2026, 11, 15, 14, 20)));
    });
  });

  group('categories (AD08)', () {
    test('twelve to start with, then add, refuse a duplicate, and disable', () async {
      final before = await admin.categories();
      expect(before.where((c) => c.kind == CategoryKind.event).length, 6);
      expect(before.where((c) => c.kind == CategoryKind.service).length, 6);

      final created = await admin.addCategory(const PlatformCategory(
          id: '', name: 'Sports', nameAr: 'رياضة', kind: CategoryKind.event, slug: '', icon: 'Heart', color: '#059669', count: 5, active: false));
      expect(created.slug, 'sports');
      expect(created.count, 0); // the server counts
      expect(created.active, isTrue);

      await expectLater(admin.addCategory(created), refusedWith(409));
      await expectLater(
          admin.addCategory(const PlatformCategory(
              id: '', name: ' ', nameAr: 'x', kind: CategoryKind.event, slug: 'x', icon: 'Tag', color: '#2563EB', count: 0, active: true)),
          refusedWith(422));

      final off = await admin.setCategoryActive(created.id, false);
      expect(off.active, isFalse);
      expect((await admin.categories()).firstWhere((c) => c.id == created.id).active, isFalse);
      await expectLater(admin.setCategoryActive('nope', true), refusedWith(404));
    });

    test('JSON takes the website shape and sends the contract body', () {
      final c = PlatformCategory.fromJson({
        'id': 'CAT-SRV-1',
        'name': 'Sound & Audio Engineering',
        'nameAr': 'هندسة الصوتيات والمؤثرات',
        'type': 'service',
        'slug': 'sound-audio',
        'iconName': 'Volume2',
        'color': '#2563EB',
        'count': 18,
        'active': true,
      });
      expect(c.kind, CategoryKind.service);
      expect(c.label(true), 'هندسة الصوتيات والمؤثرات');
      expect(c.toJson()['type'], 'service');
      expect(c.toJson()['iconName'], 'Volume2');
    });
  });

  group('broadcast (AD11)', () {
    test('the website\'s two broadcasts, newest first, then a new one reaches its audience', () async {
      final before = await admin.broadcasts();
      expect(before.map((b) => b.id), ['BRD-01', 'BRD-02']);
      expect(before.last.priority, BroadcastPriority.urgent);
      expect(before.last.audience, BroadcastAudience.vendor);
      expect(before.last.recipients, 46);

      final sent = await admin.sendBroadcast(const BroadcastDraft(title: 'Hello', body: 'World', audience: BroadcastAudience.organizer));
      expect(sent.recipients, 184);
      expect(sent.titleAr, 'Hello'); // the Arabic text falls back to the English
      expect(sent.channels, [BroadcastChannel.inApp, BroadcastChannel.email]);
      expect((await admin.broadcasts()).first.id, sent.id);

      await expectLater(admin.sendBroadcast(const BroadcastDraft(title: '', body: 'x')), refusedWith(422));
      await expectLater(admin.sendBroadcast(const BroadcastDraft(title: 'x', body: 'y', channels: [])), refusedWith(422));
    });

    test('reach per audience and the contract body', () {
      expect(BroadcastAudience.values.map(broadcastReach), [8240, 8008, 184, 48]);
      final body = const BroadcastDraft(title: 'T', body: 'B', priority: BroadcastPriority.critical, channels: [BroadcastChannel.push]).toJson();
      expect((body['targetRole'], body['priority']), ('all', 'critical'));
      expect(body['channels'], ['push']);
    });
  });

  group('settings (AD12)', () {
    test('the website\'s defaults, saved, and out-of-range values refused', () async {
      final s = await admin.settings();
      expect((s.aiModelName, s.aiProvider, s.aiTemperature, s.aiMaxTokens), ('gemini-1.5-pro', AiProvider.gemini, 0.2, 2048));
      expect((s.defaultCommissionPercent, s.ticketRefundGraceHours, s.sandboxGatewayLatencyMs), (3.5, 48, 650));
      expect(s.aiApiKeyMasked, 'AIzaSy...DEMO_KEY_CONFIGURED');

      final saved = await admin.saveSettings(s.copyWith(maintenanceMode: true, aiModelName: 'gpt-4o', aiProvider: AiProvider.openai));
      expect(saved.maintenanceMode, isTrue);
      expect((await admin.settings()).aiProvider, AiProvider.openai);
      await expectLater(admin.saveSettings(s.copyWith(aiTemperature: 1.5)), refusedWith(422));
      await expectLater(admin.saveSettings(s.copyWith(defaultCommissionPercent: 20)), refusedWith(422));
      await admin.saveSettings(s); // back to the defaults for the other tests
    });

    test('JSON round trip uses the website field names', () {
      final json = const PlatformSettings(aiProvider: AiProvider.fastapiLocal, requireKycForRfqs: false).toJson();
      expect(json['aiProvider'], 'fastapi_local');
      expect(json['requireKYCForRFQs'], false);
      expect(json.containsKey('aiApiKeyMasked'), isFalse);
      final back = PlatformSettings.fromJson(json);
      expect((back.aiProvider, back.requireKycForRfqs), (AiProvider.fastapiLocal, false));
    });

    test('every model option has a provider the settings know', () {
      expect(aiModelOptions.map((m) => m.provider).toSet(), AiProvider.values.toSet());
    });
  });

  group('screens (360 dp wide, English and Arabic)', () {
    Future<void> open(WidgetTester tester, Widget screen, String lang) async {
      await initializeDateFormatting(lang);
      MockStore.instance.currentUser = MockStore.demoUsers[3];
      tester.view.physicalSize = const Size(1080, 15000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          locale: Locale(lang),
          theme: ThemeData(extensions: const [AppPalette.light]),
          localizationsDelegates: const [S.delegate, GlobalWidgetsLocalizations.delegate, GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
          supportedLocales: S.supportedLocales,
          home: screen,
        ),
      ));
      await settle(tester);
    }

    for (final lang in ['en', 'ar']) {
      final s = S(Locale(lang));

      testWidgets('overview ($lang): the banner, the queues, the cards and the sectors, with no dash', (tester) async {
        await open(tester, const AdminHomeScreen(), lang);
        for (final k in [
          'admin-banner', 'action-required', 'pending-events', 'pending-kyc', 'open-disputes', 'stat-users', 'stat-events', 'stat-bookings',
          'stat-vendors', 'stat-revenue', 'stat-disputes', 'sector-ticketing', 'sector-organizers', 'sector-vendors', 'sector-ai',
          'growth-chart', 'category-bars', 'modules', 'module-categories', 'module-health', 'module-broadcast', 'module-settings',
        ]) {
          expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
        }
        expect(find.text(s.t('ovWelcome')), findsOneWidget);
        expect(find.text(s.t('ovGateSpeedValue', {'n': '0.29'})), findsOneWidget);
        expect(find.text('148'), findsWidgets);
        expect(find.text('11,930'), findsWidgets);
        expect(find.text('1.84M'), findsOneWidget);
        expect(find.text('18,420'), findsOneWidget);
        expect(find.text('24,810'), findsOneWidget);
        expect(find.text('312'), findsOneWidget);
        expect(find.text('342'), findsOneWidget);
        expect(find.text('—'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('categories ($lang): two tabs, a card per category, add and disable', (tester) async {
        await tester.runAsync(() => admin.setCategoryActive('CAT-SRV-1', true)); // the other language's run may have disabled it
        await open(tester, const CategoriesScreen(), lang);
        expect(find.byKey(const ValueKey('category-CAT-EV-1')), findsOneWidget);
        expect(find.byKey(const ValueKey('category-CAT-SRV-1')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('category-tab-service')));
        await settle(tester);
        expect(find.byKey(const ValueKey('category-CAT-SRV-1')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('category-toggle-CAT-SRV-1')));
        await settle(tester);
        expect(find.text(s.t('catDisabled')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('add-category')));
        await settle(tester);
        await tester.tap(find.byKey(const ValueKey('create-category')));
        await settle(tester);
        expect(find.text(s.t('required')), findsOneWidget); // names are needed
        await tester.pump(const Duration(seconds: 5));
        await tester.enterText(find.byKey(const ValueKey('category-name')), 'Cyber Security $lang');
        await tester.enterText(find.byKey(const ValueKey('category-name-ar')), 'الأمن السيبراني');
        await tester.tap(find.byKey(const ValueKey('create-category')));
        await settle(tester);
        expect(find.textContaining(lang == 'en' ? 'Cyber Security en' : 'الأمن السيبراني'), findsWidgets);
        expect(tester.takeException(), isNull);
      });

      testWidgets('system health ($lang): ribbon, cards, matrix, gate, AI and stream', (tester) async {
        await open(tester, const SystemHealthScreen(), lang);
        expect(find.byKey(const ValueKey('health-ribbon')), findsOneWidget);
        expect(find.text(s.t('hlAllHealthy', {'n': 6})), findsOneWidget);
        expect(find.text(s.t('hlSuccessRate', {'n': '99.94'})), findsOneWidget);
        expect(find.text(s.t('hlGatesOnline', {'n': 14})), findsOneWidget);
        expect(find.text('94.6%'), findsWidgets);
        expect(find.text('21:26:10'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('broadcast ($lang): reach follows the audience, a send lands in the history', (tester) async {
        await open(tester, const BroadcastScreen(), lang);
        expect(find.text(s.t('bcReach', {'n': '8,240'})), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('broadcast-audience')));
        await settle(tester);
        await tester.tap(find.text(s.t('bcVendor')).last);
        await settle(tester);
        expect(find.text(s.t('bcReach', {'n': '48'})), findsOneWidget);

        await tester.enterText(find.byKey(const ValueKey('broadcast-title')), 'Gate B closed ($lang)');
        await tester.enterText(find.byKey(const ValueKey('broadcast-body')), 'Use gate A today.');
        await tester.ensureVisible(find.byKey(const ValueKey('broadcast-send')));
        await tester.tap(find.byKey(const ValueKey('broadcast-send')));
        await settle(tester);
        expect(find.text(s.t('bcSent', {'n': 48})), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        expect(find.text('Gate B closed ($lang)'), findsOneWidget);
        expect(find.byKey(const ValueKey('broadcast-BRD-02')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('settings ($lang): tabs filter the cards, switches change and Save keeps them', (tester) async {
        await open(tester, const PlatformSettingsScreen(), lang);
        expect(find.byKey(const ValueKey('settings-ai')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('settings-tab-governance')));
        await settle(tester);
        expect(find.byKey(const ValueKey('settings-ai')), findsNothing);
        expect(find.byKey(const ValueKey('settings-marketplace')), findsOneWidget);

        await tester.ensureVisible(find.byKey(const ValueKey('maintenance')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('maintenance')));
        await settle(tester);
        await tester.ensureVisible(find.byKey(const ValueKey('settings-save')));
        await tester.tap(find.byKey(const ValueKey('settings-save')));
        await settle(tester);
        expect(find.text(s.t('stSaved')), findsOneWidget);
        expect((await tester.runAsync(admin.settings))!.maintenanceMode, isTrue);
        await tester.runAsync(() async => admin.saveSettings((await admin.settings()).copyWith(maintenanceMode: false)));
        await tester.pump(const Duration(seconds: 5));
        expect(tester.takeException(), isNull);
      });

      testWidgets('KYC queue ($lang): pill counts, search and a card that shows the contact', (tester) async {
        await open(tester, const KycQueueScreen(), lang);
        expect(find.byKey(const ValueKey('kyc-filter-pending')), findsOneWidget);
        expect(find.textContaining('· 2'), findsWidgets); // pending count of the website's four
        expect(find.byKey(const ValueKey('kyc-KYC-2026-002')), findsOneWidget);
        expect(find.text('Eng. Mostafa Nour'), findsOneWidget);
        expect(find.byKey(const ValueKey('kyc-KYC-2026-004')), findsNothing); // verified, not in Pending

        await tester.tap(find.byKey(const ValueKey('kyc-filter-all')));
        await settle(tester);
        expect(find.byKey(const ValueKey('kyc-KYC-2026-004')), findsOneWidget);
        await tester.enterText(find.byKey(const ValueKey('kyc-search')), 'apex');
        await settle(tester);
        expect(find.byKey(const ValueKey('kyc-KYC-2026-003')), findsOneWidget);
        expect(find.byKey(const ValueKey('kyc-KYC-2026-004')), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('KYC review ($lang): document facts, profile data, and Verify waits for the four checks', (tester) async {
        await open(tester, const KycReviewScreen(vendorId: 'KYC-2026-002'), lang);
        expect(find.byKey(const ValueKey('kyc-doc-card')), findsOneWidget);
        expect(find.text('CR-209184'), findsOneWidget);
        expect(find.byKey(const ValueKey('kyc-profile-card')), findsOneWidget);
        expect(find.text('2020'), findsOneWidget);
        expect(find.byKey(const ValueKey('decision-revise')), findsOneWidget);
        FilledButton approve() => tester.widget<FilledButton>(find.byKey(const ValueKey('decision-approve')));
        expect(approve().onPressed, isNull);
        for (final k in ['krCheckRegister', 'krCheckTax', 'krCheckActivity', 'krCheckSignatory']) {
          await tester.ensureVisible(find.byKey(ValueKey('check-$k')));
          await tester.tap(find.byKey(ValueKey('check-$k')));
          await tester.pump();
        }
        expect(approve().onPressed, isNotNull);
        expect(tester.takeException(), isNull);
      });

      testWidgets('events queue ($lang): pills with counts, search, and a review with tiers and the AI scan', (tester) async {
        await open(tester, const EventApprovalsScreen(), lang);
        expect(find.text('Fintech Revolution Cairo 2026'), findsOneWidget);
        expect(find.text('Red Sea Electronic Beats Festival'), findsNothing); // approved, not in Pending
        await tester.tap(find.byKey(const ValueKey('events-filter-all')));
        await settle(tester);
        expect(find.text('Red Sea Electronic Beats Festival'), findsOneWidget);
        await tester.enterText(find.byKey(const ValueKey('events-search')), 'alexandria');
        await settle(tester);
        expect(find.text('Alexandria Cloud Expo 2026'), findsOneWidget);
        expect(find.text('Fintech Revolution Cairo 2026'), findsNothing);
        expect(tester.takeException(), isNull);

        await open(tester, const EventReviewScreen(eventId: '901'), lang);
        for (final k in ['review-tiers', 'review-agenda', 'review-organizer', 'review-scan']) {
          expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
        }
        expect(find.text('salma@fintechforum.org'), findsOneWidget);
        expect(find.byKey(const ValueKey('emergency-suspend')), findsNothing); // pending, not live
        expect(tester.takeException(), isNull);
      });

      testWidgets('users ($lang): status pills, an activity line and the dossier with its audit trail', (tester) async {
        await open(tester, const AdminUsersScreen(), lang);
        expect(find.byKey(const ValueKey('add-user')), findsOneWidget);
        expect(find.byKey(const ValueKey('status-suspended')), findsOneWidget);
        expect(find.byKey(const ValueKey('activity-USR-101')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('status-suspended')));
        await settle(tester);
        expect(find.byKey(const ValueKey('activity-USR-105')), findsOneWidget);
        expect(find.byKey(const ValueKey('activity-USR-101')), findsNothing);

        await tester.tap(find.byKey(const ValueKey('activity-USR-105')));
        await settle(tester);
        expect(find.text(s.t('usAudit')), findsOneWidget);
        expect(find.byKey(const ValueKey('audit-LOG-07')), findsOneWidget);
        expect(find.text('USR-105'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}
