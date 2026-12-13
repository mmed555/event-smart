import 'package:eviq_mobile/core/l10n.dart';
import 'package:eviq_mobile/core/material.dart';
import 'package:eviq_mobile/core/theme.dart';
import 'package:eviq_mobile/core/token_storage.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/features/admin/admin_home_screen.dart';
import 'package:eviq_mobile/features/admin/event_approvals_screen.dart';
import 'package:eviq_mobile/features/admin/event_review_screen.dart';
import 'package:eviq_mobile/features/admin/kyc_queue_screen.dart';
import 'package:eviq_mobile/features/admin/kyc_review_screen.dart';
import 'package:eviq_mobile/features/attendee/event_details_screen.dart';
import 'package:eviq_mobile/features/attendee/explore_screen.dart';
import 'package:eviq_mobile/features/attendee/home_screen.dart';
import 'package:eviq_mobile/features/attendee/ticket_pass_screen.dart';
import 'package:eviq_mobile/features/attendee/tickets_screen.dart';
import 'package:eviq_mobile/features/governance/admin_disputes_screen.dart';
import 'package:eviq_mobile/features/governance/admin_users_screen.dart';
import 'package:eviq_mobile/features/orders/service_order_screen.dart';
import 'package:eviq_mobile/features/orders/service_orders_screen.dart';
import 'package:eviq_mobile/features/organizer/organizer_events_screen.dart';
import 'package:eviq_mobile/features/organizer/organizer_home_screen.dart';
import 'package:eviq_mobile/features/organizer/vendors_screen.dart';
import 'package:eviq_mobile/features/reviews/vendor_reviews_screen.dart';
import 'package:eviq_mobile/features/vendor/kyc_screen.dart';
import 'package:eviq_mobile/features/vendor/my_quotes_screen.dart';
import 'package:eviq_mobile/features/vendor/rfq_detail_screen.dart';
import 'package:eviq_mobile/features/vendor/rfq_inbox_screen.dart';
import 'package:eviq_mobile/features/vendor/services_screen.dart';
import 'package:eviq_mobile/features/vendor/vendor_home_screen.dart';
import 'package:eviq_mobile/features/vendor/vendor_profile_screen.dart';
import 'package:eviq_mobile/features/vendor/vendor_settings_screen.dart';
import 'package:eviq_mobile/features/vendor/vendor_widgets.dart';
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

/// Every role's main screens open on the website's demo data, in English
/// and Arabic, without errors.
void main() {
  final store = MockStore.instance;
  final users = MockStore.demoUsers;

  final screens = <(AppUser, String, Widget)>[
    (users[0], 'attendee home', const HomeScreen()),
    (users[0], 'explore', const ExploreScreen()),
    (users[0], 'tickets', const TicketsScreen()),
    (users[0], 'ticket pass', const TicketPassScreen(ticketId: 'TKT-00742')),
    (users[0], 'event details', const EventDetailsScreen(eventId: '1')),
    (users[1], 'organizer home', const OrganizerHomeScreen()),
    (users[1], 'organizer events', const OrganizerEventsScreen()),
    (users[1], 'vendors', const VendorsScreen()),
    (users[1], 'organizer orders', const ServiceOrdersScreen()),
    (users[1], 'organizer order', const ServiceOrderScreen(orderId: 'ord-101', asVendor: false)),
    (users[2], 'vendor home', const VendorHomeScreen()),
    (users[2], 'rfq inbox', const RfqInboxScreen()),
    (users[2], 'rfq detail (open)', const RfqDetailScreen(rfqId: 'rfq_103')),
    (users[2], 'rfq detail (awarded)', const RfqDetailScreen(rfqId: 'rfq_102')),
    (users[2], 'services', const ServicesScreen()),
    (users[2], 'kyc', const KycScreen()),
    (users[2], 'company profile', const VendorProfileScreen()),
    (users[2], 'my quotations', const MyQuotesScreen()),
    (users[2], 'account and payout', const VendorSettingsScreen()),
    (users[2], 'onboarding gate', const VendorOnboardingGate(kyc: VendorKyc(status: KycStatus.unverified, documents: {}))),
    (users[2], 'onboarding gate (under review)', const VendorOnboardingGate(kyc: VendorKyc(status: KycStatus.pending, documents: {}))),
    (users[2], 'vendor order', const ServiceOrderScreen(orderId: 'ord_201', asVendor: true)),
    (users[2], 'vendor reviews', const VendorReviewsScreen()),
    (users[3], 'admin home', const AdminHomeScreen()),
    (users[3], 'approvals', const EventApprovalsScreen()),
    (users[3], 'event review', const EventReviewScreen(eventId: '901')),
    (users[3], 'kyc queue', const KycQueueScreen()),
    (users[3], 'kyc review', const KycReviewScreen(vendorId: 'KYC-2026-003')),
    (users[3], 'users', const AdminUsersScreen()),
    (users[3], 'disputes', const AdminDisputesScreen()),
    (users[3], 'dispute', const AdminDisputeScreen(disputeId: 'DISP-2026-08')),
  ];

  for (final lang in ['en', 'ar']) {
    for (final (user, name, screen) in screens) {
      testWidgets('$name ($lang)', (tester) async {
        await initializeDateFormatting(lang);
        store.currentUser = user;
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.75;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(ProviderScope(
          overrides: [tokenStorageProvider.overrideWithValue(_SignedIn(user))],
          child: MaterialApp(
            locale: Locale(lang),
            theme: ThemeData(extensions: const [AppPalette.light]),
            localizationsDelegates: const [
              S.delegate,
              // As in main.dart (see core/material.dart).
              // ignore: deprecated_member_use
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              // ignore: deprecated_member_use
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: S.supportedLocales,
            home: screen,
          ),
        ));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        expect(tester.takeException(), isNull);
        expect(find.byType(ErrorWidget), findsNothing);
        expect(find.textContaining('Exception:'), findsNothing);
        expect(find.textContaining('Null check'), findsNothing);
      });
    }
  }
}
