import '../core/material.dart';
import '../models/user.dart';

/// Where the app's navigation is defined, one list per role.
///
/// The website's dashboards have a sidebar of 9-13 tabs grouped in sections
/// (`features/<role>/<Role>Layout.tsx`). On a phone the main tabs become the
/// bottom bar (at most four, plus "More") and every other tab goes in the
/// "More" sheet under the same section headings. A tab whose screen does not
/// exist in the app yet is simply not listed: later phases add their entries
/// here (phases 3-6 in docs/TEAM_ALIGNMENT.md). The organizer's list is
/// complete since phase 4: every tab of `OrganizerLayout.tsx` has a screen.
/// The vendor's is complete since phase 5 (`VendorLayout.tsx`), and the Super
/// Admin's since phase 6 (`AdminLayout.tsx`).

/// The accent a role's navigation is drawn in, as on the website's sidebar:
/// admin blue, organizer indigo, vendor emerald (attendees use blue).
enum NavAccent { blue, indigo, emerald }

/// One place a user can go.
class NavDestination {
  const NavDestination({
    required this.id,
    required this.icon,
    required this.selectedIcon,
    required this.labelKey,
    required this.route,
    this.inBar = false,
    this.pushed = false,
    this.sectionKey,
  });

  final String id;
  final IconData icon;
  final IconData selectedIcon;

  /// l10n key of the label.
  final String labelKey;
  final String route;

  /// In the bottom bar (otherwise in the "More" sheet).
  final bool inBar;

  /// A full-screen route opened on top of the shell (with a back button),
  /// not one of the shell's tabs. Every other destination is a shell branch,
  /// in the order of [RoleNav.destinations], and must match `router.dart`.
  final bool pushed;

  /// l10n key of the section heading in the "More" sheet; null for none.
  final String? sectionKey;
}

class RoleNav {
  const RoleNav({required this.accent, required this.destinations, this.aiRoute});
  final NavAccent accent;
  final List<NavDestination> destinations;

  /// The floating AI assistant button (attendees have a tab for it instead).
  final String? aiRoute;

  List<NavDestination> get bar => [for (final d in destinations) if (d.inBar) d];
  List<NavDestination> get more => [for (final d in destinations) if (!d.inBar) d];

  /// The shell's tabs, in router order.
  List<NavDestination> get branches => [for (final d in destinations) if (!d.pushed) d];
}

/// Sections of the website's role sidebars (`sectionEn` / `sectionAr`).
const _secOperationsGate = 'sec_operationsGate';
const _secAiProcurement = 'sec_aiProcurement';
const _secFeedbackSettings = 'sec_feedbackSettings';
const _secCoreProfile = 'sec_coreProfile';
const _secRfqQuotations = 'sec_rfqQuotations';
const _secExecution = 'sec_executionReputation';
const _secGovernanceSettings = 'sec_governanceSettings';
const _secPlatformOps = 'sec_platformOperations';
const _secInfraConfig = 'sec_infraConfig';
const _secSupport = 'sec_support';

/// Help center and legal pages: public screens every role reaches from "More".
const _support = [
  NavDestination(
      id: 'help',
      icon: Icons.help_outline,
      selectedIcon: Icons.help,
      labelKey: 'helpCenter',
      route: '/help',
      pushed: true,
      sectionKey: _secSupport),
  NavDestination(
      id: 'terms',
      icon: Icons.gavel_outlined,
      selectedIcon: Icons.gavel,
      labelKey: 'termsPrivacy',
      route: '/terms',
      pushed: true,
      sectionKey: _secSupport),
];

const _attendee = RoleNav(
  accent: NavAccent.blue,
  destinations: [
    NavDestination(id: 'home', icon: Icons.home_outlined, selectedIcon: Icons.home, labelKey: 'home', route: '/a/home', inBar: true),
    NavDestination(id: 'explore', icon: Icons.search, selectedIcon: Icons.search, labelKey: 'explore', route: '/a/explore', inBar: true),
    NavDestination(
        id: 'tickets', icon: Icons.confirmation_number_outlined, selectedIcon: Icons.confirmation_number, labelKey: 'tickets', route: '/a/tickets', inBar: true),
    NavDestination(id: 'ai', icon: Icons.auto_awesome_outlined, selectedIcon: Icons.auto_awesome, labelKey: 'ai', route: '/a/ai', inBar: true),
    NavDestination(id: 'profile', icon: Icons.person_outline, selectedIcon: Icons.person, labelKey: 'profile', route: '/a/profile'),
    ..._support,
  ],
);

const _organizer = RoleNav(
  accent: NavAccent.indigo,
  aiRoute: '/o/ai',
  destinations: [
    NavDestination(id: 'home', icon: Icons.home_outlined, selectedIcon: Icons.home, labelKey: 'home', route: '/o/home', inBar: true),
    NavDestination(id: 'events', icon: Icons.event_note_outlined, selectedIcon: Icons.event_note, labelKey: 'events', route: '/o/events', inBar: true),
    NavDestination(
        id: 'create', icon: Icons.add_circle_outline, selectedIcon: Icons.add_circle, labelKey: 'create', route: '/o/create', inBar: true, pushed: true),
    NavDestination(
        id: 'vendors', icon: Icons.storefront_outlined, selectedIcon: Icons.storefront, labelKey: 'vendors', route: '/o/vendors', inBar: true),
    NavDestination(
        id: 'command',
        icon: Icons.tune_outlined,
        selectedIcon: Icons.tune,
        labelKey: 'commandCenter',
        route: '/o/command',
        pushed: true,
        sectionKey: _secOperationsGate),
    NavDestination(
        id: 'checkin',
        icon: Icons.qr_code_scanner_outlined,
        selectedIcon: Icons.qr_code_scanner,
        labelKey: 'liveGateScanner',
        route: '/o/checkin',
        pushed: true,
        sectionKey: _secOperationsGate),
    NavDestination(
        id: 'bookings',
        icon: Icons.groups_outlined,
        selectedIcon: Icons.groups,
        labelKey: 'attendeesBookings',
        route: '/o/bookings',
        pushed: true,
        sectionKey: _secOperationsGate),
    NavDestination(
        id: 'planner',
        icon: Icons.auto_awesome_outlined,
        selectedIcon: Icons.auto_awesome,
        labelKey: 'aiPlanner',
        route: '/o/planner',
        pushed: true,
        sectionKey: _secAiProcurement),
    NavDestination(
        id: 'rfqs',
        icon: Icons.business_center_outlined,
        selectedIcon: Icons.business_center,
        labelKey: 'rfqManagement',
        route: '/o/rfqs',
        pushed: true,
        sectionKey: _secAiProcurement),
    NavDestination(
        id: 'reviews',
        icon: Icons.star_outline,
        selectedIcon: Icons.star,
        labelKey: 'vendorReviewsTitle',
        route: '/o/reviews',
        pushed: true,
        sectionKey: _secFeedbackSettings),
    NavDestination(
        id: 'settings',
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings,
        labelKey: 'settingsSecurity',
        route: '/o/settings',
        pushed: true,
        sectionKey: _secFeedbackSettings),
    NavDestination(
        id: 'account',
        icon: Icons.person_outline,
        selectedIcon: Icons.person,
        labelKey: 'account',
        route: '/o/account',
        sectionKey: _secFeedbackSettings),
    ..._support,
  ],
);

const _vendor = RoleNav(
  accent: NavAccent.emerald,
  aiRoute: '/v/ai',
  destinations: [
    NavDestination(id: 'home', icon: Icons.home_outlined, selectedIcon: Icons.home, labelKey: 'home', route: '/v/home', inBar: true),
    NavDestination(id: 'rfqs', icon: Icons.inbox_outlined, selectedIcon: Icons.inbox, labelKey: 'rfqs', route: '/v/rfqs', inBar: true),
    NavDestination(
        id: 'services', icon: Icons.inventory_2_outlined, selectedIcon: Icons.inventory_2, labelKey: 'services', route: '/v/services', inBar: true),
    NavDestination(
        id: 'orders',
        icon: Icons.assignment_outlined,
        selectedIcon: Icons.assignment,
        labelKey: 'navOrders',
        route: '/v/orders',
        inBar: true,
        pushed: true),
    NavDestination(
        id: 'profile',
        icon: Icons.business_outlined,
        selectedIcon: Icons.business,
        labelKey: 'companyProfile',
        route: '/v/profile',
        pushed: true,
        sectionKey: _secCoreProfile),
    NavDestination(
        id: 'quotes',
        icon: Icons.description_outlined,
        selectedIcon: Icons.description,
        labelKey: 'myQuotations',
        route: '/v/quotes',
        pushed: true,
        sectionKey: _secRfqQuotations),
    NavDestination(
        id: 'reviews',
        icon: Icons.star_outline,
        selectedIcon: Icons.star,
        labelKey: 'reviewsReceived',
        route: '/v/reviews',
        pushed: true,
        sectionKey: _secExecution),
    NavDestination(
        id: 'kyc',
        icon: Icons.verified_user_outlined,
        selectedIcon: Icons.verified_user,
        labelKey: 'kyc',
        route: '/v/kyc',
        sectionKey: _secGovernanceSettings),
    NavDestination(
        id: 'settings',
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings,
        labelKey: 'accountPayout',
        route: '/v/settings',
        pushed: true,
        sectionKey: _secGovernanceSettings),
    NavDestination(
        id: 'account',
        icon: Icons.person_outline,
        selectedIcon: Icons.person,
        labelKey: 'account',
        route: '/v/account',
        sectionKey: _secGovernanceSettings),
    ..._support,
  ],
);

const _admin = RoleNav(
  accent: NavAccent.blue,
  aiRoute: '/s/ai',
  destinations: [
    NavDestination(id: 'overview', icon: Icons.speed_outlined, selectedIcon: Icons.speed, labelKey: 'overview', route: '/s/home', inBar: true),
    NavDestination(
        id: 'approvals',
        icon: Icons.event_available_outlined,
        selectedIcon: Icons.event_available,
        labelKey: 'approvals',
        route: '/s/approvals',
        inBar: true),
    NavDestination(id: 'kyc', icon: Icons.verified_user_outlined, selectedIcon: Icons.verified_user, labelKey: 'kyc', route: '/s/kyc', inBar: true),
    NavDestination(
        id: 'users', icon: Icons.group_outlined, selectedIcon: Icons.group, labelKey: 'users', route: '/s/users', inBar: true, pushed: true),
    NavDestination(
        id: 'disputes',
        icon: Icons.shield_outlined,
        selectedIcon: Icons.shield,
        labelKey: 'disputes',
        route: '/s/disputes',
        pushed: true,
        sectionKey: _secPlatformOps),
    NavDestination(
        id: 'categories',
        icon: Icons.sell_outlined,
        selectedIcon: Icons.sell,
        labelKey: 'navCategories',
        route: '/s/categories',
        pushed: true,
        sectionKey: _secPlatformOps),
    NavDestination(
        id: 'health',
        icon: Icons.monitor_heart_outlined,
        selectedIcon: Icons.monitor_heart,
        labelKey: 'navSystemHealth',
        route: '/s/health',
        pushed: true,
        sectionKey: _secInfraConfig),
    NavDestination(
        id: 'broadcast',
        icon: Icons.campaign_outlined,
        selectedIcon: Icons.campaign,
        labelKey: 'navBroadcast',
        route: '/s/broadcast',
        pushed: true,
        sectionKey: _secInfraConfig),
    NavDestination(
        id: 'settings',
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings,
        labelKey: 'navPlatformSettings',
        route: '/s/settings',
        pushed: true,
        sectionKey: _secInfraConfig),
    NavDestination(
        id: 'account',
        icon: Icons.person_outline,
        selectedIcon: Icons.person,
        labelKey: 'account',
        route: '/s/account',
        sectionKey: _secInfraConfig),
    ..._support,
  ],
);

RoleNav navFor(UserRole role) => switch (role) {
      UserRole.attendee => _attendee,
      UserRole.organizer => _organizer,
      UserRole.vendor => _vendor,
      UserRole.superAdmin => _admin,
    };
