import 'package:eviq_mobile/core/material.dart';
import 'package:eviq_mobile/core/l10n.dart';
import 'package:eviq_mobile/core/token_storage.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/features/admin/broadcast_screen.dart';
import 'package:eviq_mobile/features/admin/categories_screen.dart';
import 'package:eviq_mobile/features/admin/platform_settings_screen.dart';
import 'package:eviq_mobile/features/admin/system_health_screen.dart';
import 'package:eviq_mobile/features/governance/admin_disputes_screen.dart';
import 'package:eviq_mobile/main.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:eviq_mobile/state/providers.dart';
import 'package:eviq_mobile/widgets/nav_config.dart';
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

/// The bottom bar and the "More" sheet (docs/DESIGN_SYSTEM.md): the main
/// tabs in the bar, the rest in the sheet, for every role.
void main() {
  final users = MockStore.demoUsers;

  group('navigation config', () {
    for (final role in UserRole.values) {
      test('${role.name}: at most four tabs and "More"; routes are unique and inside the role area', () {
        final nav = navFor(role);
        expect(nav.bar.length + (nav.more.isEmpty ? 0 : 1), lessThanOrEqualTo(5));
        expect(nav.bar.length, greaterThanOrEqualTo(3));
        final routes = nav.destinations.map((d) => d.route).toList();
        expect(routes.toSet().length, routes.length);
        final area = '/${areaOf(role)}/';
        // Help and legal pages are public: the same route for every role.
        expect(routes.every((r) => r.startsWith(area) || r == '/help' || r == '/terms'), isTrue);
        expect(nav.destinations.map((d) => d.id).toSet().length, nav.destinations.length);
        // Every destination that is not a tab of the shell is a pushed route.
        expect(nav.branches.length + nav.destinations.where((d) => d.pushed).length, nav.destinations.length);
        // The "More" sheet has something to show, under website section names.
        for (final d in nav.more.where((d) => d.sectionKey != null)) {
          expect(S(const Locale('en')).t(d.sectionKey!), isNot(d.sectionKey), reason: 'missing EN text for ${d.sectionKey}');
          expect(S(const Locale('ar')).t(d.sectionKey!), isNot(d.sectionKey), reason: 'missing AR text for ${d.sectionKey}');
        }
        for (final d in nav.destinations) {
          expect(S(const Locale('ar')).t(d.labelKey), isNot(d.labelKey), reason: 'missing AR label ${d.labelKey}');
        }
      });
    }

    test('roles keep the website accents: admin blue, organizer indigo, vendor emerald', () {
      expect(navFor(UserRole.superAdmin).accent, NavAccent.blue);
      expect(navFor(UserRole.organizer).accent, NavAccent.indigo);
      expect(navFor(UserRole.vendor).accent, NavAccent.emerald);
    });
  });

  Future<void> openApp(WidgetTester tester, AppUser user, {String lang = 'en'}) async {
    await initializeDateFormatting(lang);
    MockStore.instance.currentUser = user;
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(overrides: [tokenStorageProvider.overrideWithValue(_SignedIn(user))]);
    addTearDown(container.dispose);
    container.read(localeProvider.notifier).state = Locale(lang);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const EviqApp()));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  for (final lang in ['en', 'ar']) {
    for (final user in users) {
      testWidgets('${user.role.name} ($lang): the bar shows the main tabs and More lists the rest', (tester) async {
        await openApp(tester, user, lang: lang);
        final nav = navFor(user.role);
        final s = S(Locale(lang));
        for (final d in nav.bar) {
          expect(find.byKey(ValueKey('nav-${d.id}')), findsOneWidget, reason: d.id);
          expect(find.text(s.t(d.labelKey)), findsWidgets, reason: d.id);
        }
        expect(find.byKey(const ValueKey('nav-more')), findsOneWidget);
        for (final d in nav.more) {
          expect(find.byKey(ValueKey('nav-${d.id}')), findsNothing, reason: '${d.id} is in More, not in the bar');
        }

        await tester.tap(find.byKey(const ValueKey('nav-more')));
        await settle(tester);
        expect(find.byKey(const ValueKey('more-sheet')), findsOneWidget);
        for (final d in nav.more) {
          expect(find.byKey(ValueKey('more-${d.id}')), findsOneWidget, reason: d.id);
        }
        for (final d in nav.bar) {
          expect(find.byKey(ValueKey('more-${d.id}')), findsNothing, reason: '${d.id} is in the bar');
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('choosing a tab destination from More opens it and More stays selected', (tester) async {
    await openApp(tester, users[2]); // vendor: KYC is a tab of the shell, in More
    await tester.tap(find.byKey(const ValueKey('nav-more')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('more-kyc')));
    await settle(tester);
    expect(find.byKey(const ValueKey('more-sheet')), findsNothing);
    expect(find.text('KYC & Legal Documents'), findsNothing);
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.selectedIndex, navFor(UserRole.vendor).bar.length); // the More tab

    // The sheet marks where we are.
    await tester.tap(find.byKey(const ValueKey('nav-more')));
    await settle(tester);
    expect(find.byIcon(Icons.verified_user), findsOneWidget); // the selected icon of KYC
    await tester.tapAt(const Offset(10, 10)); // close
    await settle(tester);

    // Back to a bar tab.
    await tester.tap(find.byKey(const ValueKey('nav-rfqs')));
    await settle(tester);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 1);
  });

  testWidgets('a pushed destination in More opens full screen with a way back (admin: Disputes)', (tester) async {
    await openApp(tester, users[3]);
    await tester.tap(find.byKey(const ValueKey('nav-more')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('more-disputes')));
    await settle(tester);
    expect(find.byType(AdminDisputesScreen), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.byType(AdminDisputesScreen), findsNothing);
    expect(find.byKey(const ValueKey('nav-more')), findsOneWidget);
  });

  testWidgets('every Super Admin tab of the website has a "More" entry that opens its screen (phase 6)', (tester) async {
    final entries = <String, Type>{
      'categories': CategoriesScreen,
      'health': SystemHealthScreen,
      'broadcast': BroadcastScreen,
      'settings': PlatformSettingsScreen,
    };
    await openApp(tester, users[3]);
    for (final e in entries.entries) {
      await tester.tap(find.byKey(const ValueKey('nav-more')));
      await settle(tester);
      await tester.ensureVisible(find.byKey(ValueKey('more-${e.key}')));
      await tester.tap(find.byKey(ValueKey('more-${e.key}')));
      await settle(tester);
      expect(find.byType(e.value), findsOneWidget, reason: e.key);
      await tester.tap(find.byType(BackButton));
      await settle(tester);
    }
    // Overview, Users, KYC queue, Events queue, Categories, Disputes, Health, Broadcast, Settings: nine tabs, as AdminLayout.tsx.
    expect(navFor(UserRole.superAdmin).destinations.where((d) => !const {'account', 'help', 'terms'}.contains(d.id)).length, 9);
  });

  testWidgets('a pushed destination in the bar opens full screen (organizer: Create)', (tester) async {
    await openApp(tester, users[1]);
    await tester.tap(find.byKey(const ValueKey('nav-create')));
    await settle(tester);
    expect(find.byKey(const ValueKey('nav-create')), findsNothing); // the wizard covers the bar
    expect(find.byType(BackButton), findsOneWidget);
  });

  testWidgets('the attendee has an AI tab in the bar and no floating AI button', (tester) async {
    await openApp(tester, users[0]);
    expect(find.byKey(const ValueKey('nav-ai')), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    await tester.tap(find.byKey(const ValueKey('nav-ai')));
    await settle(tester);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 3);
  });

  for (final u in users.skip(1)) {
    testWidgets('${u.role.name} keeps the floating AI button above the bar', (tester) async {
      await openApp(tester, u);
      expect(find.byType(FloatingActionButton), findsOneWidget);
    });
  }

  testWidgets('the floating AI button hides while a bottom sheet is open', (tester) async {
    await openApp(tester, users[1]);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    final context = tester.element(find.byType(NavigationBar));
    showModalBottomSheet<void>(context: context, builder: (_) => const SizedBox(height: 200, child: Text('sheet')));
    await settle(tester);
    expect(find.text('sheet'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    Navigator.of(context).pop();
    await settle(tester);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });
}
