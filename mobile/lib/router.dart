import 'core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/account/change_password_screen.dart';
import 'features/account/edit_profile_screen.dart';
import 'features/admin/admin_home_screen.dart';
import 'features/admin/broadcast_screen.dart';
import 'features/admin/categories_screen.dart';
import 'features/admin/event_approvals_screen.dart';
import 'features/admin/event_review_screen.dart';
import 'features/admin/kyc_queue_screen.dart';
import 'features/admin/kyc_review_screen.dart';
import 'features/admin/platform_settings_screen.dart';
import 'features/admin/system_health_screen.dart';
import 'features/attendee/ai_assistant_screen.dart';
import 'widgets/sheet_observer.dart';
import 'features/attendee/attendee_shell.dart';
import 'features/attendee/booking_confirmed_screen.dart';
import 'features/attendee/checkout_screen.dart';
import 'features/attendee/event_details_screen.dart';
import 'features/attendee/explore_screen.dart';
import 'features/attendee/home_screen.dart';
import 'features/attendee/profile_screen.dart';
import 'features/attendee/speaker_profile_screen.dart';
import 'features/attendee/ticket_pass_screen.dart';
import 'features/attendee/tickets_screen.dart';
import 'features/auth/forgot_password_screen.dart';
import 'features/auth/reset_password_screen.dart';
import 'features/auth/verify_email_screen.dart';
import 'features/shared/error_screens.dart';
import 'features/shared/help_center_screen.dart';
import 'features/shared/terms_privacy_screen.dart';
import 'features/auth/sign_in_screen.dart';
import 'features/governance/admin_disputes_screen.dart';
import 'features/governance/admin_users_screen.dart';
import 'features/notifications/notifications_screen.dart';
import 'features/orders/service_order_screen.dart';
import 'features/orders/service_orders_screen.dart';
import 'features/organizer/ai_planner_screen.dart';
import 'features/organizer/bookings_screen.dart';
import 'features/organizer/command_center_screen.dart';
import 'features/organizer/create_event_screen.dart';
import 'features/organizer/gate_hub_screen.dart';
import 'features/organizer/organizer_reviews_screen.dart';
import 'features/organizer/organizer_settings_screen.dart';
import 'features/organizer/rfq_management_screen.dart';
import 'features/organizer/organizer_events_screen.dart';
import 'features/organizer/organizer_home_screen.dart';
import 'features/organizer/scanner_screen.dart';
import 'features/organizer/vendors_screen.dart';
import 'features/reviews/vendor_reviews_screen.dart';
import 'features/vendor/kyc_screen.dart';
import 'features/vendor/my_quotes_screen.dart';
import 'features/vendor/rfq_detail_screen.dart';
import 'features/vendor/rfq_inbox_screen.dart';
import 'features/vendor/services_screen.dart';
import 'features/vendor/vendor_home_screen.dart';
import 'features/vendor/vendor_profile_screen.dart';
import 'features/vendor/vendor_settings_screen.dart';
import 'features/vendor/vendor_widgets.dart';
import 'models/booking.dart';
import 'models/checkin.dart';
import 'models/user.dart';
import 'state/providers.dart';
import 'widgets/role_shell.dart';

/// Each role has its own URL prefix; the redirect below keeps every user
/// inside their own area (the server must still check the role on each call).
String homeFor(UserRole role) => switch (role) {
      UserRole.attendee => '/a/home',
      UserRole.organizer => '/o/home',
      UserRole.vendor => '/v/home',
      UserRole.superAdmin => '/s/home',
    };

/// The sign-in flow (signed-out users only; signed-in users are sent home).
const _authPaths = {'/sign-in', '/forgot-password', '/verify-email', '/reset-password'};

/// Pages every visitor may open.
const _publicPaths = {'/help', '/terms', '/privacy', '/forbidden', '/server-error'};

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authControllerProvider, (_, __) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/splash',
    observers: [SheetObserver()],
    refreshListenable: refresh,
    errorBuilder: (_, __) => const NotFoundScreen(),
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final loc = state.matchedLocation;
      if (auth.status == AuthStatus.unknown) return loc == '/splash' ? null : '/splash';

      final user = auth.user;
      // Open to everyone, signed in or not: help, legal text and the error pages.
      if (_publicPaths.contains(loc)) return null;
      final onAuthPage = _authPaths.contains(loc);
      if (user == null) return onAuthPage ? null : '/sign-in';

      final home = homeFor(user.role);
      if (onAuthPage || loc == '/splash') return home;
      final areaPrefix = home.substring(0, 3); // '/a/', '/o/', ...
      return loc.startsWith(areaPrefix) ? null : home;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const _Splash()),
      GoRoute(path: '/sign-in', builder: (_, __) => const SignInScreen()),
      GoRoute(path: '/forgot-password', builder: (_, __) => const ForgotPasswordScreen()),
      GoRoute(
        path: '/verify-email',
        builder: (_, s) => VerifyEmailScreen(email: s.uri.queryParameters['email'] ?? '', purpose: s.uri.queryParameters['purpose'] ?? 'verify'),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (_, s) => ResetPasswordScreen(email: s.uri.queryParameters['email'] ?? '', code: s.uri.queryParameters['code'] ?? ''),
      ),
      GoRoute(path: '/help', builder: (_, __) => const HelpCenterScreen()),
      GoRoute(path: '/terms', builder: (_, __) => const TermsPrivacyScreen()),
      GoRoute(path: '/privacy', builder: (_, __) => const TermsPrivacyScreen(privacy: true)),
      GoRoute(path: '/forbidden', builder: (_, __) => const ForbiddenScreen()),
      GoRoute(path: '/server-error', builder: (_, __) => const ServerErrorScreen()),
      for (final area in ['a', 'o', 'v', 's']) ...[
        GoRoute(path: '/$area/notifications', builder: (_, __) => const NotificationsScreen()),
        GoRoute(path: '/$area/profile/edit', builder: (_, __) => const EditProfileScreen()),
        GoRoute(path: '/$area/profile/password', builder: (_, __) => const ChangePasswordScreen()),
      ],

      // ── Attendee ──
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => AttendeeShell(shell: shell),
        branches: [
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/a/home', builder: (_, __) => const HomeScreen())]),
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/a/explore', builder: (_, __) => const ExploreScreen())]),
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/a/tickets', builder: (_, __) => const TicketsScreen())]),
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/a/ai', builder: (_, __) => const AiAssistantScreen())]),
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/a/profile', builder: (_, __) => const ProfileScreen())]),
        ],
      ),
      GoRoute(
        path: '/a/event/:id',
        builder: (_, s) => EventDetailsScreen(eventId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/a/event/:id/speaker/:speakerId',
        builder: (_, s) => SpeakerProfileScreen(eventId: s.pathParameters['id']!, speakerId: s.pathParameters['speakerId']!),
      ),
      GoRoute(
        path: '/a/checkout',
        builder: (_, s) => CheckoutScreen(args: s.extra as CheckoutArgs?),
      ),
      GoRoute(
        path: '/a/confirmed',
        builder: (_, s) => BookingConfirmedScreen(booking: s.extra as Booking?),
      ),
      GoRoute(
        path: '/a/ticket/:id',
        builder: (_, s) => TicketPassScreen(ticketId: s.pathParameters['id']!),
      ),

      // ── Organizer: creates and manages events, hires vendors, scans at the gate ──
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => RoleShell(shell: shell, role: UserRole.organizer),
        branches: [
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/o/home', builder: (_, __) => const OrganizerHomeScreen())]),
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/o/events', builder: (_, __) => const OrganizerEventsScreen())]),
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(
              path: '/o/vendors',
              builder: (_, st) => VendorsScreen(initialTab: switch (st.uri.queryParameters['tab']) { 'quotes' => 1, 'orders' => 2, _ => 0 }),
            )]),
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/o/account', builder: (_, __) => const ProfileScreen())]),
        ],
      ),
      GoRoute(path: '/o/create', builder: (_, __) => const CreateEventScreen()),
      GoRoute(path: '/o/command', builder: (_, st) => CommandCenterScreen(eventId: st.uri.queryParameters['event'])),
      GoRoute(path: '/o/checkin', builder: (_, __) => const GateHubScreen()),
      GoRoute(path: '/o/bookings', builder: (_, __) => const BookingsScreen()),
      GoRoute(path: '/o/planner', builder: (_, __) => const AiPlannerScreen()),
      GoRoute(path: '/o/rfqs', builder: (_, __) => const RfqManagementScreen()),
      GoRoute(path: '/o/reviews', builder: (_, __) => const OrganizerReviewsScreen()),
      GoRoute(path: '/o/settings', builder: (_, __) => const OrganizerSettingsScreen()),
      GoRoute(
        path: '/o/event/:id/edit',
        builder: (_, s) => _EditEventRoute(eventId: s.pathParameters['id']!, event: s.extra as OrganizerEvent?),
      ),
      GoRoute(path: '/o/ai', builder: (_, __) => const AiAssistantScreen()),
      GoRoute(
        path: '/o/order/:id',
        builder: (_, s) => ServiceOrderScreen(orderId: s.pathParameters['id']!, asVendor: false),
      ),

      GoRoute(
        path: '/o/scan/:eventId',
        builder: (_, s) => ScannerScreen(eventId: s.pathParameters['eventId']!),
      ),

      // ── Vendor (execution company) ──
      // Every screen but verification, the account and the AI assistant sits
      // behind [VendorGate]: an unverified company sees the onboarding gate.
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => RoleShell(shell: shell, role: UserRole.vendor),
        branches: [
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/v/home', builder: (_, __) => const VendorGate(child: VendorHomeScreen()))]),
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/v/rfqs', builder: (_, __) => const VendorGate(child: RfqInboxScreen()))]),
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/v/services', builder: (_, __) => const VendorGate(child: ServicesScreen()))]),
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/v/kyc', builder: (_, __) => const KycScreen())]),
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/v/account', builder: (_, __) => const ProfileScreen())]),
        ],
      ),
      GoRoute(path: '/v/rfq/:id', builder: (_, s) => VendorGate(child: RfqDetailScreen(rfqId: s.pathParameters['id']!))),
      GoRoute(path: '/v/ai', builder: (_, __) => const AiAssistantScreen()),
      GoRoute(path: '/v/profile', builder: (_, __) => const VendorGate(child: VendorProfileScreen())),
      GoRoute(path: '/v/quotes', builder: (_, __) => const VendorGate(child: MyQuotesScreen())),
      GoRoute(path: '/v/orders', builder: (_, __) => const VendorGate(child: ServiceOrdersScreen())),
      GoRoute(path: '/v/reviews', builder: (_, __) => const VendorGate(child: VendorReviewsScreen())),
      GoRoute(path: '/v/settings', builder: (_, __) => const VendorGate(child: VendorSettingsScreen())),
      GoRoute(
        path: '/v/order/:id',
        builder: (_, s) => VendorGate(child: ServiceOrderScreen(orderId: s.pathParameters['id']!, asVendor: true)),
      ),

      // ── Super Admin ──
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => RoleShell(shell: shell, role: UserRole.superAdmin),
        branches: [
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/s/home', builder: (_, __) => const AdminHomeScreen())]),
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/s/approvals', builder: (_, __) => const EventApprovalsScreen())]),
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/s/kyc', builder: (_, __) => const KycQueueScreen())]),
          StatefulShellBranch(observers: [SheetObserver()], routes: [GoRoute(path: '/s/account', builder: (_, __) => const ProfileScreen())]),
        ],
      ),
      GoRoute(path: '/s/event/:id', builder: (_, s) => EventReviewScreen(eventId: s.pathParameters['id']!)),
      GoRoute(path: '/s/vendor/:id', builder: (_, s) => KycReviewScreen(vendorId: s.pathParameters['id']!)),
      GoRoute(path: '/s/ai', builder: (_, __) => const AiAssistantScreen()),
      GoRoute(path: '/s/users', builder: (_, __) => const AdminUsersScreen()),
      GoRoute(path: '/s/disputes', builder: (_, __) => const AdminDisputesScreen()),
      GoRoute(path: '/s/categories', builder: (_, __) => const CategoriesScreen()),
      GoRoute(path: '/s/health', builder: (_, __) => const SystemHealthScreen()),
      GoRoute(path: '/s/broadcast', builder: (_, __) => const BroadcastScreen()),
      GoRoute(path: '/s/settings', builder: (_, __) => const PlatformSettingsScreen()),
      GoRoute(path: '/s/dispute/:id', builder: (_, s) => AdminDisputeScreen(disputeId: s.pathParameters['id']!)),
    ],
  );
});

/// Opens the wizard in edit mode. The event normally comes as `extra` from
/// My Events; otherwise it is looked up in the organizer's list.
class _EditEventRoute extends ConsumerWidget {
  const _EditEventRoute({required this.eventId, this.event});
  final String eventId;
  final OrganizerEvent? event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = event ?? ref.watch(organizerEventsProvider).valueOrNull?.where((x) => x.id == eventId).firstOrNull;
    if (e == null) return const _Splash();
    return CreateEventScreen(key: ValueKey('edit-$eventId'), editing: e);
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}
