import 'package:eviq_mobile/core/links.dart';
import 'package:eviq_mobile/core/material.dart';
import 'package:eviq_mobile/core/token_storage.dart';
import 'package:eviq_mobile/data/ticket_cache.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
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

class _Storage extends TokenStorage {
  _Storage([this.user]);
  final AppUser? user;
  @override
  Future<void> clear() async {}
  @override
  Future<String?> readToken() async => user == null ? null : 'demo';
  @override
  Future<AuthSession?> readSession() async => user == null ? null : AuthSession(token: 'demo', user: user!);
}

/// Phase 3: the screens every visitor can reach (auth recovery, help center,
/// terms, error pages), signed out and signed in.
void main() {
  Future<ProviderContainer> openApp(WidgetTester tester, {AppUser? user, String lang = 'en', required String at}) async {
    await initializeDateFormatting(lang);
    MockStore.instance.currentUser = user;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container =
        ProviderContainer(overrides: [tokenStorageProvider.overrideWithValue(_Storage(user)), ticketCacheProvider.overrideWithValue(_NoCache())]);
    addTearDown(container.dispose);
    container.read(localeProvider.notifier).state = Locale(lang);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const EviqApp()));
    await settle(tester);
    container.read(routerProvider).go(at);
    await settle(tester);
    return container;
  }

  final attendee = MockStore.demoUsers.firstWhere((u) => u.role == UserRole.attendee);

  group('recovery flow', () {
    testWidgets('forgot password -> code -> new password -> sign in', (tester) async {
      await openApp(tester, at: '/forgot-password');
      // A bad address is refused before anything is sent.
      await tester.enterText(find.byKey(const Key('forgot-email')), 'nope');
      await tester.tap(find.byKey(const Key('send-code')));
      await settle(tester);
      expect(find.byKey(const Key('enter-code')), findsNothing);

      await tester.enterText(find.byKey(const Key('forgot-email')), 'ahmed@example.com');
      await tester.tap(find.byKey(const Key('send-code')));
      await settle(tester);
      expect(find.text('Verification code sent!'), findsOneWidget);
      await tester.tap(find.byKey(const Key('enter-code')));
      await settle(tester);

      // The verify screen: the continue button waits for all six digits.
      expect(find.text('ahmed@example.com'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('otp-0')), '1');
      await tester.pump();
      expect(tester.widget<TextButton>(find.descendant(of: find.byKey(const Key('verify-continue')), matching: find.byType(TextButton))).onPressed,
          isNull);
      // A pasted code fills every box.
      await tester.enterText(find.byKey(const Key('otp-0')), '123456');
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        expect(tester.widget<TextField>(find.byKey(Key('otp-$i'))).controller!.text, '${i + 1}');
      }
      await tester.tap(find.byKey(const Key('verify-continue')));
      await settle(tester);

      // New password: weak ones are refused, a strong matching one is saved.
      await tester.enterText(find.byKey(const Key('new-password')), 'abc');
      await tester.enterText(find.byKey(const Key('confirm-password')), 'abc');
      await tester.pump();
      expect(find.text('Weak'), findsOneWidget);
      expect(tester.widget<TextButton>(find.descendant(of: find.byKey(const Key('save-password')), matching: find.byType(TextButton))).onPressed,
          isNull);
      await tester.enterText(find.byKey(const Key('new-password')), 'Str0ng!pass');
      await tester.enterText(find.byKey(const Key('confirm-password')), 'Str0ng!pass');
      await tester.pump();
      expect(find.text('Strong'), findsOneWidget);
      await tester.tap(find.byKey(const Key('save-password')));
      await settle(tester);
      expect(find.text('Password reset. You can sign in now.'), findsOneWidget);
      expect(find.byKey(const Key('forgot-email')), findsNothing);
      expect(find.text('Sign In'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a wrong code is refused by the server; the right one activates the account', (tester) async {
      await openApp(tester, at: '/verify-email?email=a%40b.eg&purpose=verify');
      await tester.enterText(find.byKey(const Key('otp-0')), '000000');
      await tester.pump();
      await tester.tap(find.byKey(const Key('verify-continue')));
      await settle(tester);
      expect(find.byKey(const Key('otp-error')), findsOneWidget);
      expect(find.text('That code is wrong or has expired.'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('otp-0')), '123456');
      await tester.pump();
      await tester.tap(find.byKey(const Key('verify-continue')));
      await settle(tester);
      expect(find.text('Verified successfully!'), findsOneWidget);
      await tester.tap(find.byKey(const Key('verified-continue')));
      await settle(tester);
      expect(find.byKey(const Key('verified-continue')), findsNothing);
    });

    testWidgets('resend opens after the 60 second countdown', (tester) async {
      await openApp(tester, at: '/verify-email?email=a%40b.eg&purpose=reset');
      expect(find.text('Resend code available in 00:60'), findsNothing);
      expect(find.textContaining('Resend code available in'), findsOneWidget);
      expect(find.byKey(const Key('resend-code')), findsNothing);
      await tester.pump(const Duration(seconds: 61));
      expect(find.byKey(const Key('resend-code')), findsOneWidget);
      await tester.tap(find.byKey(const Key('resend-code')));
      await settle(tester);
      expect(find.text('A new code was sent to your email'), findsOneWidget);
      expect(find.byKey(const Key('resend-code')), findsNothing);
      await tester.pump(const Duration(seconds: 61));
    });

    testWidgets('the recovery screens read right to left in Arabic', (tester) async {
      await openApp(tester, at: '/forgot-password', lang: 'ar');
      expect(find.text('نسيت كلمة المرور؟'), findsOneWidget);
      expect(Directionality.of(tester.element(find.byKey(const Key('forgot-email')))), TextDirection.rtl);
      expect(tester.takeException(), isNull);
    });
  });

  group('help center and legal pages', () {
    testWidgets('help is open to signed-out visitors: search, categories, contacts', (tester) async {
      await openApp(tester, at: '/help');
      expect(find.text('How can we help you today?'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('help-search')), 'zzzz-no-such-thing');
      await tester.pump();
      expect(find.text('No matching questions found'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('help-search')), '');
      await tester.ensureVisible(find.byKey(const Key('faq-cat-vendor')));
      await tester.tap(find.byKey(const Key('faq-cat-vendor')));
      await tester.pump();
      expect(find.text('No matching questions found'), findsNothing);
      expect(find.text('How does the digital QR ticket anti-replay security work?'), findsNothing);
      for (final k in ['contact-email', 'contact-whatsapp', 'contact-hotline']) {
        await tester.scrollUntilVisible(find.byKey(Key(k)), 200, scrollable: find.byType(Scrollable).last);
        expect(find.byKey(Key(k)), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('terms and privacy: tabs and table of contents', (tester) async {
      await openApp(tester, at: '/terms');
      expect(find.text('Terms of Service and Privacy Policy'), findsOneWidget);
      expect(find.byKey(const Key('toc-t1')), findsOneWidget);
      expect(find.byKey(const Key('toc-p1')), findsNothing);
      await tester.tap(find.text('Privacy Policy'));
      await settle(tester);
      expect(find.byKey(const Key('toc-p1')), findsOneWidget);
      expect(find.byKey(const Key('toc-t1')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('/privacy opens on the privacy tab', (tester) async {
      await openApp(tester, at: '/privacy');
      expect(find.byKey(const Key('toc-p1')), findsOneWidget);
    });

    testWidgets('signed-in users reach help from More and come back', (tester) async {
      await openApp(tester, user: attendee, at: '/a/home');
      await tester.tap(find.byKey(const ValueKey('nav-more')));
      await settle(tester);
      expect(find.byKey(const ValueKey('more-help')), findsOneWidget);
      expect(find.byKey(const ValueKey('more-terms')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('more-help')));
      await settle(tester);
      expect(find.text('How can we help you today?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('error pages', () {
    testWidgets('an unknown address signed out goes to sign in', (tester) async {
      await openApp(tester, at: '/nowhere/at/all');
      expect(find.text('Oops, we could not find that page!'), findsNothing);
      expect(find.byKey(const Key('read-terms')), findsNothing);
      expect(find.text('Sign In'), findsWidgets);
    });

    testWidgets('404 for an attendee offers Explore', (tester) async {
      await openApp(tester, user: attendee, at: '/a/nowhere');
      expect(find.text('Oops, we could not find that page!'), findsOneWidget);
      await tester.tap(find.byKey(const Key('err-explore')));
      await settle(tester);
      expect(find.byKey(const ValueKey('explore-search')), findsOneWidget);
    });

    testWidgets('403 names the account and its role', (tester) async {
      await openApp(tester, user: attendee, at: '/forbidden');
      expect(find.text('Access restricted by security policy'), findsOneWidget);
      expect(find.text(attendee.name), findsOneWidget);
      expect(find.text('Attendee'), findsOneWidget);
      await tester.tap(find.byKey(const Key('err-switch')));
      await settle(tester);
      expect(find.text('Access restricted by security policy'), findsNothing);
    });

    testWidgets('500 offers retry and a way home', (tester) async {
      await openApp(tester, user: attendee, at: '/server-error');
      expect(find.text('An unexpected server error occurred'), findsOneWidget);
      expect(find.byKey(const Key('err-retry')), findsOneWidget);
      await tester.tap(find.byKey(const Key('err-home')));
      await settle(tester);
      expect(find.text('An unexpected server error occurred'), findsNothing);
    });

    testWidgets('the error pages exist in Arabic', (tester) async {
      await openApp(tester, user: attendee, at: '/forbidden', lang: 'ar');
      expect(find.text('عفواً، لا تملك الصلاحية للوصول!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  test('links open in the right app: e-mail, phone, web', () {
    expect(linkUri('support@smart-event.eg').scheme, 'mailto');
    expect(linkUri('+20 100 234 5678').toString(), 'tel:+201002345678');
    expect(linkUri('19876').scheme, 'tel');
    expect(linkUri('https://x.com/a').toString(), 'https://x.com/a');
    expect(linkUri('example.com/me').toString(), 'https://example.com/me');
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}
