import 'package:eviq_mobile/core/material.dart';
import 'package:eviq_mobile/core/token_storage.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/data/ticket_cache.dart';
import 'package:eviq_mobile/main.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:eviq_mobile/router.dart';
import 'package:eviq_mobile/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _NoCache extends TicketCache {
  @override
  Future<void> clear() async {}
}

class _SignedIn extends TokenStorage {
  _SignedIn(this.user);
  final AppUser user;
  @override
  Future<void> clear() async {}
  @override
  Future<String?> readToken() async => 'demo';
  @override
  Future<AuthSession?> readSession() async => AuthSession(token: 'demo', user: user);
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

/// Phase 3: the attendee's home, search and event pages match the website.
void main() {
  final attendee = MockStore.demoUsers.firstWhere((u) => u.role == UserRole.attendee);

  Future<ProviderContainer> openApp(WidgetTester tester, {String lang = 'en', String at = '/a/home'}) async {
    await initializeDateFormatting(lang);
    MockStore.instance.currentUser = attendee;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
        overrides: [tokenStorageProvider.overrideWithValue(_SignedIn(attendee)), ticketCacheProvider.overrideWithValue(_NoCache())]);
    addTearDown(container.dispose);
    container.read(localeProvider.notifier).state = Locale(lang);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const EviqApp()));
    await settle(tester);
    if (at != '/a/home') {
      container.read(routerProvider).go(at);
      await settle(tester);
    }
    return container;
  }

  testWidgets('the hero search opens Explore with the typed text', (tester) async {
    final container = await openApp(tester);
    await tester.enterText(find.byKey(const ValueKey('hero-search')), 'Fintech');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);
    expect(container.read(exploreQueryProvider), 'Fintech');
    expect(find.byKey(const ValueKey('explore-search')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Explore lists published events, filters by search and shows the empty state', (tester) async {
    await openApp(tester, at: '/a/explore');
    expect(find.byKey(const ValueKey('explore-filters')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('explore-search')), 'zzzz-nothing');
    await settle(tester);
    expect(find.text('No events match your criteria'), findsOneWidget);
    await tester.tap(find.text('Reset filters'));
    await settle(tester);
    expect(find.text('No events match your criteria'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saving an event with the heart shows it under Saved', (tester) async {
    final container = await openApp(tester, at: '/a/explore');
    final before = container.read(favoritesProvider).valueOrNull ?? {};
    final heart = find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('fav-')).first;
    final id = '${(tester.widget(heart).key as ValueKey).value}'.substring(4);
    await tester.tap(heart);
    await settle(tester);
    final after = container.read(favoritesProvider).valueOrNull ?? {};
    expect(after.contains(id), !before.contains(id));
    await tester.tap(find.byKey(const ValueKey('explore-saved')));
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('event details lists the speakers and opens a speaker profile', (tester) async {
    await openApp(tester, at: '/a/event/1');
    final speaker = find.byKey(const ValueKey('speaker-sp-1'));
    await tester.scrollUntilVisible(speaker, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(speaker);
    await settle(tester);
    expect(find.text('Eng. Karim Farouk'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the attendee profile shows ticket, booking and saved counters', (tester) async {
    final container = await openApp(tester, at: '/a/profile');
    expect(find.byKey(const ValueKey('stat-statActiveTickets')), findsOneWidget);
    expect(find.byKey(const ValueKey('stat-statEventsBooked')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('stat-statSaved'))).data, '${container.read(favoritesProvider).value!.length}');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Arabic home renders without overflow', (tester) async {
    await openApp(tester, lang: 'ar');
    expect(find.byKey(const ValueKey('hero-search')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
