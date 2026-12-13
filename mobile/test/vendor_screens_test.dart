import 'package:eviq_mobile/core/api_client.dart';
import 'package:eviq_mobile/core/material.dart';
import 'package:eviq_mobile/core/token_storage.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/data/ticket_cache.dart';
import 'package:eviq_mobile/core/l10n.dart';
import 'package:eviq_mobile/features/vendor/my_quotes_screen.dart';
import 'package:eviq_mobile/features/vendor/services_screen.dart' show servicePrice;
import 'package:eviq_mobile/features/vendor/vendor_profile_screen.dart';
import 'package:eviq_mobile/features/vendor/vendor_settings_screen.dart';
import 'package:eviq_mobile/main.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:eviq_mobile/models/vendor.dart';
import 'package:eviq_mobile/router.dart';
import 'package:eviq_mobile/state/providers.dart';
import 'package:eviq_mobile/widgets/nav_config.dart';
import 'package:flutter/services.dart';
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

/// Phase 5: the vendor's screens match the website (docs/TEAM_ALIGNMENT.md):
/// the overview numbers, company profile, My Quotations, Account & Payout and
/// the onboarding gate.
void main() {
  final store = MockStore.instance;
  final karim = MockStore.demoUsers.firstWhere((u) => u.role == UserRole.vendor);
  final vendor = MockVendorRepository();

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final f = find.byKey(ValueKey(key));
    if (find.byKey(ValueKey(key), skipOffstage: false).evaluate().isEmpty) {
      await tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(find.byKey(ValueKey(key), skipOffstage: false));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(f);
    await settle(tester);
  }

  Future<ProviderContainer> openApp(WidgetTester tester, {String lang = 'en', required String at, AppUser? as, bool tall = false}) async {
    final user = as ?? karim;
    await initializeDateFormatting(lang);
    store.currentUser = user;
    tester.view.physicalSize = Size(1080, tall ? 7200 : 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(overrides: [tokenStorageProvider.overrideWithValue(_Storage(user)), ticketCacheProvider.overrideWithValue(_NoCache())]);
    addTearDown(container.dispose);
    container.read(localeProvider.notifier).state = Locale(lang);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const EviqApp()));
    await settle(tester);
    container.read(routerProvider).go(at);
    await settle(tester);
    return container;
  }

  group('data', () {
    setUp(() => store.currentUser = karim);

    test('the overview numbers are the website\'s, not blanks', () async {
      final st = await vendor.stats();
      expect(st.newRfqs, 1);
      expect(st.acceptedQuotes, 1);
      expect(st.pendingQuotes, 2); // quot_2 and the organizer-side quote-401
      expect(st.totalQuotes, 3);
      expect(st.pipelineValue, 42000 + 225000 + 148000);
      expect(st.winRatePercent, 75);
      expect(st.deliveredProjects, 42);
      expect(st.totalEarnings, 1850000);
      expect(st.onTimeRate, 99);
      expect(st.responseRate, 98);
      expect(st.reviewsCount, 38);
      expect(st.rating, closeTo(4.9, 0.06));
      expect(st.activeOrders, greaterThanOrEqualTo(1));
    });

    test('the company profile has every field of the website\'s profile', () async {
      final p = await vendor.profile();
      expect(p.name, 'Pharos Audio & Lighting');
      expect(p.nameAr, isNotEmpty);
      expect(p.taglineAr, isNotEmpty);
      expect(p.categories.length, 4);
      expect(p.categoriesAr.length, 4);
      expect(p.cities, contains('Hurghada'));
      expect(p.gallery.length, 4);
      expect(p.totalReviews, 38);
      expect(p.completedOrders, 42);
      expect(p.responseRate, 98);
      expect(p.onTimeRate, 99);
      expect(p.crNumber, '109847291');
      expect(p.taxNumber, '482-910-385');
      expect(p.establishedYear, 2018);
      expect(p.website, 'https://soundwave-pro.eg');
      expect(p.isAvailable, isTrue);
    });

    test('editing the profile keeps the numbers and refuses an empty name', () async {
      await expectLater(vendor.updateProfile((await vendor.profile()).copyWith(name: '  ')), throwsA(isA<ApiException>()));
      final p = await vendor.profile();
      final saved = await vendor.updateProfile(p.copyWith(tagline: 'New tagline', phone: '+20 100 000 0000'));
      expect(saved.tagline, 'New tagline');
      expect(saved.phone, '+20 100 000 0000');
      expect(saved.completedOrders, 42);
      expect(saved.gallery.length, 4);
      await vendor.updateProfile(saved.copyWith(tagline: p.tagline, phone: p.phone)); // the demo as it was
    });

    test('payout settings: the website\'s account, validation, and the alert switches', () async {
      final s = await vendor.payoutSettings();
      expect(s.bankName, 'Commercial International Bank (CIB)');
      expect(s.iban, 'EG420010000400000109847291001');
      expect(s.swiftCode, 'CIBEGCAXXX');
      expect(s.instapayHandle, 'soundwave@instapay');
      expect(s.schedule, PayoutSchedule.weekly);
      expect(s.notifyRfqs && s.notifyQuotes && s.notifyReviews, isTrue);
      await expectLater(
        vendor.savePayoutSettings(const VendorPayoutSettings(bankName: 'CIB', accountHolderName: 'X', iban: '', swiftCode: 'S')),
        throwsA(isA<ApiException>()),
      );
      final next = await vendor.savePayoutSettings(VendorPayoutSettings(
        bankName: s.bankName,
        accountHolderName: s.accountHolderName,
        iban: s.iban,
        swiftCode: s.swiftCode,
        schedule: PayoutSchedule.monthly,
        notifyReviews: false,
      ));
      expect(next.schedule, PayoutSchedule.monthly);
      expect((await vendor.payoutSettings()).notifyReviews, isFalse);
      expect((await vendor.payoutSettings()).notifyRfqs, isTrue);
    });

    test('a quotation carries its scope, advance and timeline; it can be withdrawn while pending', () async {
      final sent = await vendor.submitQuote(
        'rfq_103',
        items: const [QuoteItem(name: '14x4m UHD LED', quantity: 1, unitPrice: 120000)],
        validUntil: DateTime.now().add(const Duration(days: 10)),
        terms: '50% advance',
        scope: 'Main screen and two monitors',
        durationDays: 4,
        depositPercent: 50,
      );
      expect(sent.quote!.depositPercent, 50);
      expect(sent.quote!.durationDays, 4);
      expect(sent.quote!.scope, 'Main screen and two monitors');
      expect(sent.status, RfqStatus.quoted);

      await vendor.withdrawQuote('rfq_103');
      expect((await vendor.rfq('rfq_103')).status, RfqStatus.newRequest);
      // An awarded quotation cannot be taken back.
      await expectLater(vendor.withdrawQuote('rfq_102'), throwsA(isA<ApiException>()));
    });

    test('the organizer\'s note and the advance come with the awarded quotation', () async {
      final awarded = await vendor.rfq('rfq_102');
      expect(awarded.quote!.depositPercent, 40);
      expect(awarded.quote!.organizerNote, startsWith('Awarded!'));
      expect(awarded.organizerEmail, 'events@deltaventures.eg');
      expect((await vendor.rfq('rfq_101')).organizerPhone, '+20 100 111 2233');
    });

    test('services keep their details and the highest price cannot be below the first', () async {
      final list = await vendor.services();
      expect(list.first.features.length, 4);
      expect(list.first.turnaroundDays, 2);
      expect(list.first.maxPrice, 65000);
      await expectLater(vendor.addService('Generators', 9000, maxPrice: 5000), throwsA(isA<ApiException>()));
      final added = await vendor.addService('Generators', 9000, category: 'Stage & Lighting', description: '100 kVA', maxPrice: 15000, unitLabel: 'per day');
      expect(added.maxPrice, 15000);
      expect(added.unitLabel, 'per day');
      expect(added.description, '100 kVA');
    });

    test('service form: titles, pricing model, setup days, features and image are kept; editing changes only what is sent', () async {
      final first = (await vendor.services()).first;
      expect(first.pricingModel, PricingModel.daily);
      expect(first.nameAr, contains('Line Array'));
      expect(first.imageUrl, contains('photo-1598488035139'));
      expect((await vendor.services()).firstWhere((x) => x.id == 'srv_3').pricingModel, PricingModel.perUnit);

      final added = await vendor.addService('Rigging crew', 4000,
          nameAr: 'فريق تعليق',
          category: 'Stage & Lighting',
          pricingModel: PricingModel.hourly,
          turnaroundDays: 1,
          features: ['Certified riggers', ' ', 'Insurance'],
          imageUrl: serviceImagePresets[3].url);
      expect((added.nameAr, added.pricingModel, added.turnaroundDays), ('فريق تعليق', PricingModel.hourly, 1));
      expect(added.features, ['Certified riggers', 'Insurance']);
      await expectLater(vendor.addService('x', 100, turnaroundDays: 0), throwsA(isA<ApiException>()));

      final edited = await vendor.updateService(added.id, pricingModel: PricingModel.perUnit, fromPrice: 4500, maxPrice: 6000, features: ['One']);
      expect((edited.pricingModel, edited.fromPrice, edited.maxPrice), (PricingModel.perUnit, 4500, 6000));
      expect(edited.features, ['One']);
      expect((edited.name, edited.nameAr, edited.imageUrl), ('Rigging crew', 'فريق تعليق', serviceImagePresets[3].url));
      await expectLater(vendor.updateService(added.id, maxPrice: 100), throwsA(isA<ApiException>())); // below the price
      await expectLater(vendor.updateService('nope', active: false), throwsA(isA<ApiException>()));
    });

    test('service JSON reads the website fields and sends them back by their API names', () {
      final v = VendorService.fromJson({
        'id': 'srv_9',
        'title': 'LED wall',
        'titleAr': 'شاشة',
        'pricingModel': 'per_unit',
        'basePrice': 1200,
        'maxPrice': 1800,
        'turnaroundDays': 2,
        'imageUrl': 'https://x/y.jpg',
        'isActive': true,
        'features': ['A'],
      });
      expect((v.pricingModel, v.nameAr, v.imageUrl, v.turnaroundDays), (PricingModel.perUnit, 'شاشة', 'https://x/y.jpg', 2));
      expect(PricingModel.values.map(pricingModelToApi), ['daily', 'fixed', 'per_unit', 'hourly', 'custom']);
      expect(pricingModelFromApi('PER_UNIT'), PricingModel.perUnit);
    });

    test('the price line follows the pricing model, in English and Arabic', () {
      VendorService svc(PricingModel m, {int? max}) => VendorService(id: 'a', name: 'A', fromPrice: 35000, maxPrice: max, active: true, pricingModel: m);
      final en = S(const Locale('en')), ar = S(const Locale('ar'));
      expect(servicePrice(en, svc(PricingModel.perUnit)), '35,000 EGP / m²');
      expect(servicePrice(ar, svc(PricingModel.perUnit)), '35,000 ج.م / م²');
      expect(servicePrice(en, svc(PricingModel.daily, max: 65000)), '35,000 – 65,000 EGP / day');
      expect(servicePrice(en, svc(PricingModel.fixed)), '35,000 EGP / event');
      expect(servicePrice(ar, svc(PricingModel.hourly)), '35,000 ج.م / ساعة');
      expect(servicePrice(en, svc(PricingModel.custom)), '35,000 EGP · custom quote');
      expect(servicePrice(ar, svc(PricingModel.custom)), '35,000 ج.م · حسب العرض');
    });

    test('a vendor answers a review once, only its own', () async {
      final reviews = MockReviewRepository();
      final reply = await reviews.replyToReview('rev_2', 'Thank you!');
      expect(reply.reply, 'Thank you!');
      await expectLater(reviews.replyToReview('rev_2', 'Again'), throwsA(isA<ApiException>()));
      await expectLater(reviews.replyToReview('rev_1', 'Edit'), throwsA(isA<ApiException>())); // already answered on the website
      final summary = await reviews.vendorReviews(MockStore.vendorId);
      expect(summary.items.firstWhere((r) => r.id == 'rev_2').reply, 'Thank you!');
      expect(summary.dimensions!.quality, 5.0);
      expect(summary.dimensions!.punctuality, 4.9);
      expect(summary.dimensions!.communication, 5.0);
      expect(summary.dimensions!.value, 4.8);
    });
  });

  group('navigation', () {
    test('the vendor has every tab of the website\'s sidebar', () {
      final ids = navFor(UserRole.vendor).destinations.map((d) => d.id).toSet();
      expect(ids, containsAll(['home', 'services', 'profile', 'rfqs', 'quotes', 'orders', 'reviews', 'kyc', 'settings']));
      final byId = {for (final d in navFor(UserRole.vendor).destinations) d.id: d};
      expect(byId['profile']!.sectionKey, 'sec_coreProfile');
      expect(byId['quotes']!.sectionKey, 'sec_rfqQuotations');
      expect(byId['settings']!.sectionKey, 'sec_governanceSettings');
      expect(byId['settings']!.pushed, isTrue);
    });

    for (final lang in ['en', 'ar']) {
      testWidgets('More lists the new entries and each opens ($lang)', (tester) async {
        await openApp(tester, lang: lang, at: '/v/home');
        for (final (id, screen) in [('profile', VendorProfileScreen), ('quotes', MyQuotesScreen), ('settings', VendorSettingsScreen)]) {
          await tester.tap(find.byKey(const ValueKey('nav-more')));
          await settle(tester);
          await tester.tap(find.byKey(ValueKey('more-$id')));
          await settle(tester);
          expect(find.byType(screen), findsOneWidget, reason: id);
          await tester.tap(find.byType(BackButton));
          await settle(tester);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('screens', () {
    setUp(() => store.currentUser = karim);

    testWidgets('overview: the website\'s five KPIs with their captions, the matched RFQs and the reputation box', (tester) async {
      await openApp(tester, at: '/v/home');
      expect(find.byKey(const ValueKey('vendor-banner')), findsOneWidget);
      expect(find.text('Verified vendor & market active'), findsOneWidget);
      for (final k in ['kpi-new-rfqs', 'kpi-active-quotes', 'kpi-orders', 'kpi-rating']) {
        expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
      }
      expect(find.text('75% win rate'), findsOneWidget);
      expect(find.text('From 38 reviews'), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('kpi-pipeline')), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('1,850k EGP'), findsOneWidget);
      expect(find.text('42 delivered projects'), findsOneWidget);
      // Nothing is a dash.
      expect(find.text('—'), findsNothing);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('vendor-reputation')), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('99% on-time'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('profile: name, rating, delivered projects, contacts, gallery; editing saves', (tester) async {
      await openApp(tester, at: '/v/profile');
      expect(find.byKey(const ValueKey('company-name')), findsOneWidget);
      expect(find.text('Pharos Audio & Lighting'), findsOneWidget);
      expect(find.text('42 delivered'), findsOneWidget);
      expect(find.text('Est. 2018'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('+20 102 345 6789'), 300, scrollable: find.byType(Scrollable).first);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('gallery-gal_4')), 300, scrollable: find.byType(Scrollable).first);
      expect(find.byKey(const ValueKey('gallery-gal_1'), skipOffstage: false), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('edit-company-profile')));
      await settle(tester);
      await tester.enterText(find.byKey(const ValueKey('edit-tagline')), 'Sound, light and stages');
      final sheet = find.descendant(of: find.byType(Form), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.byKey(const ValueKey('edit-profile-save')), 300, scrollable: sheet, maxScrolls: 20);
      await tester.tap(find.byKey(const ValueKey('edit-profile-save')));
      await settle(tester);
      await settle(tester);
      expect(find.text('Company profile saved'), findsOneWidget);
      expect((await tester.runAsync(() => vendor.profile()))!.tagline, 'Sound, light and stages');
    });

    testWidgets('My Quotations: totals, filter, search, view proposal and withdraw', (tester) async {
      await openApp(tester, at: '/v/quotes', tall: true);
      expect(find.text('Total proposals'), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('quote-card-rfq_102')), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Awarded & accepted'), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('quote-card-rfq_101')), 300, scrollable: find.byType(Scrollable).first);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await settle(tester);

      // The status filter.
      await tester.ensureVisible(find.text('Awarded'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Awarded'));
      await settle(tester);
      expect(find.byKey(const ValueKey('quote-card-rfq_102')), findsOneWidget);
      expect(find.byKey(const ValueKey('quote-card-rfq_101')), findsNothing);
      expect(find.textContaining('Organizer note:'), findsOneWidget);
      expect(find.text('Go to linked service order →'), findsOneWidget);
      await tester.drag(find.text('Awarded'), const Offset(600, 0)); // the chip row back to its start
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('All quotes'));
      await settle(tester);

      // Search.
      await tester.enterText(find.byKey(const ValueKey('quotes-search')), 'carnival');
      await settle(tester);
      expect(find.byKey(const ValueKey('quote-card-rfq_102')), findsOneWidget);
      expect(find.byKey(const ValueKey('quote-card-rfq_101')), findsNothing);
      await tester.enterText(find.byKey(const ValueKey('quotes-search')), '');
      await settle(tester);

      // The proposal, as the organizer sees it.
      await tapKey(tester, 'view-proposal-rfq_101');
      expect(find.text('Itemized deliverables'), findsOneWidget);
      expect(find.textContaining('UHD Curved P2.6 LED Screen'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);

      // Withdraw: only a pending quotation has the button.
      expect(find.byKey(const ValueKey('withdraw-rfq_102')), findsNothing);
      await tapKey(tester, 'withdraw-rfq_101');
      await tester.tap(find.byKey(const ValueKey('confirm-withdraw')));
      await settle(tester);
      expect(find.text('Quotation withdrawn'), findsOneWidget);
      expect(find.byKey(const ValueKey('quote-card-rfq_101')), findsNothing);
      expect((await tester.runAsync(() => vendor.rfq('rfq_101')))!.status, RfqStatus.newRequest);
    });

    testWidgets('Account & Payout: availability, bank account, wallets, alerts; Save sends it all', (tester) async {
      await openApp(tester, at: '/v/settings', tall: true);
      expect(find.text('Available for bids'), findsOneWidget);
      expect(find.text('Commercial International Bank (CIB)'), findsOneWidget);
      expect(find.text('EG420010000400000109847291001'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('availability-switch')));
      await tester.pump();
      expect(find.text('Temporarily paused'), findsOneWidget);

      // The IBAN is copied.
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tapKey(tester, 'copy-iban');
      expect(copied, 'EG420010000400000109847291001');
      await tester.pump(const Duration(seconds: 3));

      // A required field.
      await tester.enterText(find.byKey(const ValueKey('bank-swift')), '');
      await tapKey(tester, 'settings-save');
      expect(find.text('Required', skipOffstage: false), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('bank-swift')), 'CIBEGCAXXX');

      await tapKey(tester, 'notif-quotes');
      await tapKey(tester, 'settings-save');
      expect(find.text('Settings saved.'), findsOneWidget);
      expect((await tester.runAsync(() => vendor.profile()))!.isAvailable, isFalse);
      expect((await tester.runAsync(() => vendor.payoutSettings()))!.notifyQuotes, isFalse);
      // Back on, as the other tests expect.
      await tester.runAsync(() async => vendor.updateProfile((await vendor.profile()).copyWith(isAvailable: true)));
    });

    testWidgets('RFQ inbox: search by city, AI match and the quote-submitted badge', (tester) async {
      await openApp(tester, at: '/v/rfqs');
      expect(find.text('96% match'), findsWidgets);
      expect(find.text('Quote submitted'), findsWidgets);
      await tester.enterText(find.byKey(const ValueKey('rfq-search')), 'alexandria');
      await settle(tester);
      expect(find.byKey(const ValueKey('rfq-tile-rfq_102')), findsOneWidget);
      expect(find.byKey(const ValueKey('rfq-tile-rfq_103')), findsNothing);
    });

    testWidgets('RFQ detail: AI factors, expected attendance, organizer contact, and the quote form\'s new fields', (tester) async {
      await openApp(tester, at: '/v/rfq/rfq_103');
      expect(find.byKey(const ValueKey('rfq-ai-factors')), findsOneWidget);
      expect(find.text('1,800 people'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('procurement@medevent.org'), 300, scrollable: find.byType(Scrollable).first);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('quote-deposit')), 300, scrollable: find.byType(Scrollable).first);
      expect(find.byKey(const ValueKey('quote-scope')), findsOneWidget);
      expect(find.byKey(const ValueKey('quote-days')), findsOneWidget);
      final terms = tester.widget<TextField>(find.byKey(const ValueKey('quote-terms')));
      expect(terms.controller!.text, startsWith('40% deposit upon contract confirmation'));
    });

    testWidgets('services: search and category filter', (tester) async {
      await openApp(tester, at: '/v/services');
      expect(find.text('Concert Line-Array Audio System'), findsOneWidget);
      expect(find.text('35,000 – 65,000 EGP / day'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('services-search')), 'lighting');
      await settle(tester);
      expect(find.text('Concert Line-Array Audio System'), findsNothing);
      expect(find.text('Intelligent Beam & Wash Lighting Rig'), findsOneWidget);
    });

    testWidgets('services: the card shows the pricing model; the edit form is filled and saves every field', (tester) async {
      await openApp(tester, at: '/v/services', tall: true);
      expect(find.byKey(const ValueKey('price-srv_3')), findsOneWidget);
      expect(find.text('1,200 – 1,800 EGP / m²'), findsOneWidget);
      expect(find.text('40,000 – 90,000 EGP · custom quote'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('edit-srv_3')));
      await settle(tester);
      expect(tester.widget<TextField>(find.byKey(const ValueKey('service-name'))).controller!.text, startsWith('High-Resolution'));
      expect(tester.widget<TextField>(find.byKey(const ValueKey('service-name-ar'))).controller!.text, contains('P2.6'));
      expect(tester.widget<TextField>(find.byKey(const ValueKey('service-days'))).controller!.text, '2');
      expect(find.byKey(const ValueKey('feature-0')), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('service-price')), '1500');
      await tester.enterText(find.byKey(const ValueKey('service-feature')), 'Rain cover');
      await tester.tap(find.byKey(const ValueKey('add-feature')));
      await tester.pump();
      expect(find.byKey(const ValueKey('feature-4')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('save-service')));
      await tester.tap(find.byKey(const ValueKey('save-service')));
      await settle(tester);
      expect(find.text('1,500 – 1,800 EGP / m²'), findsOneWidget);
      final saved = (await tester.runAsync(vendor.services))!.firstWhere((x) => x.id == 'srv_3');
      expect((saved.fromPrice, saved.features.last, saved.pricingModel), (1500, 'Rain cover', PricingModel.perUnit));
      await tester.runAsync(() => vendor.updateService('srv_3', fromPrice: 1200, features: saved.features.take(4).toList()));
    });

    testWidgets('reviews: the four bars and Reply', (tester) async {
      await openApp(tester, at: '/v/reviews');
      expect(find.byKey(const ValueKey('reviews-breakdown')), findsOneWidget);
      expect(find.text('4.9 / 5.0'), findsOneWidget); // punctuality
      expect(find.text('4.8 / 5.0'), findsOneWidget); // value
      expect(find.text('Based on 38 reviews'), findsOneWidget);
      await tapKey(tester, 'reply-rev_3');
      await tester.enterText(find.byKey(const ValueKey('reply-text')), 'Thank you, Nile Sports Federation.');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('reply-post')));
      await settle(tester);
      expect(find.byKey(const ValueKey('reply-rev_3')), findsNothing);
    });

    testWidgets('orders: progress and advance on the card, and search', (tester) async {
      await openApp(tester, at: '/v/orders');
      expect(find.text('60%'), findsOneWidget);
      expect(find.text('3 / 5 milestones'), findsOneWidget);
      expect(find.textContaining('Advance deposit received'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('orders-search')), 'zzz');
      await settle(tester);
      expect(find.text('60%'), findsNothing);
    });
  });

  group('onboarding gate', () {
    late AppUser fresh;
    setUpAll(() async {
      store.currentUser = null;
      final session = await MockAuthRepository().register(
        name: 'Salma Nour',
        email: 'salma@newvendor.eg',
        password: 'Demo12345!',
        role: UserRole.vendor,
        organizationName: 'Nile AV Rentals',
      );
      fresh = session!.user;
    });

    testWidgets('an unverified company sees the gate on every screen but verification and the account', (tester) async {
      await openApp(tester, at: '/v/home', as: fresh);
      expect(find.byKey(const ValueKey('vendor-gate')), findsOneWidget);
      expect(find.text('Mandatory onboarding & KYC gate'), findsOneWidget);
      expect(find.byKey(const ValueKey('kyc-number-commercialRegister')), findsOneWidget);
      expect(find.byKey(const ValueKey('kyc-number-taxCard')), findsOneWidget);
      // The bottom bar is still there.
      expect(find.byKey(const ValueKey('nav-rfqs')), findsOneWidget);
      for (final route in ['/v/rfqs', '/v/services', '/v/profile', '/v/quotes', '/v/orders', '/v/reviews', '/v/settings']) {
        final container = ProviderScope.containerOf(tester.element(find.byType(EviqApp)));
        container.read(routerProvider).go(route);
        await settle(tester);
        expect(find.byKey(const ValueKey('vendor-gate')), findsOneWidget, reason: route);
      }
      final container = ProviderScope.containerOf(tester.element(find.byType(EviqApp)));
      container.read(routerProvider).go('/v/kyc');
      await settle(tester);
      expect(find.byKey(const ValueKey('vendor-gate')), findsNothing);
      expect(find.byKey(const ValueKey('kyc-number-taxCard')), findsOneWidget);
      container.read(routerProvider).go('/v/account');
      await settle(tester);
      expect(find.byKey(const ValueKey('vendor-gate')), findsNothing);
    });

    testWidgets('after sending the documents the gate says they are under review, with the numbers; approval opens the app', (tester) async {
      store.currentUser = fresh;
      final repo = MockVendorRepository();
      await tester.runAsync(() => repo.uploadKycDocument(KycDocType.commercialRegister, filePath: '/tmp/cr.pdf', fileName: 'cr.pdf', sizeBytes: 2048));
      await tester.runAsync(() => repo.uploadKycDocument(KycDocType.taxCard, filePath: '/tmp/tax.pdf', fileName: 'tax.pdf', sizeBytes: 1024));
      await tester.runAsync(() => repo.submitKyc(crNumber: 'CR-778899', taxNumber: '777-888-999'));
      expect((await tester.runAsync(() => repo.profile()))!.crNumber, 'CR-778899');

      await openApp(tester, at: '/v/home', as: fresh);
      expect(find.byKey(const ValueKey('gate-under-review')), findsOneWidget);
      expect(find.text('KYC under review by the Super Admin'), findsOneWidget);
      expect(find.text('CR-778899'), findsOneWidget);
      expect(find.text('777-888-999'), findsOneWidget);

      // The Super Admin approves: the same route now shows the overview.
      store.currentUser = MockStore.demoUsers.firstWhere((u) => u.role == UserRole.superAdmin);
      await tester.runAsync(() => MockAdminRepository().decideKyc(fresh.id, status: KycStatus.verified));
      store.currentUser = fresh;
      final container = ProviderScope.containerOf(tester.element(find.byType(EviqApp)));
      container.invalidate(vendorKycProvider);
      await settle(tester);
      expect(find.byKey(const ValueKey('vendor-gate')), findsNothing);
      expect(find.byKey(const ValueKey('vendor-banner')), findsOneWidget);
    });
  });
}
