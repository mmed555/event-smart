import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/admin.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../notifications/notifications_screen.dart';

/// Super Admin: Platform Overview (website AD01). Welcome banner with live
/// ribbon, the action-required queues, six metric cards, the four sector
/// telemetry boxes, the growth chart, events by category and the module
/// directory: every figure the website prints.
class AdminHomeScreen extends ConsumerWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(adminOverviewProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Super Admin · Governance', style: TextStyle(fontSize: 12, color: context.colors.muted)),
          Text(s.t('adminOverview'), style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        actions: const [NotificationBell()],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(adminOverviewProvider)),
        data: (o) => RefreshIndicator(
          onRefresh: () => ref.refresh(adminOverviewProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              _Banner(o: o),
              const SizedBox(height: 14),
              _ActionRequired(o: o),
              const SizedBox(height: 14),
              _MetricCards(o: o),
              const SizedBox(height: 14),
              _Sectors(o: o),
              const SizedBox(height: 14),
              _GrowthChart(o: o),
              const SizedBox(height: 14),
              _CategoryBars(o: o),
              const SizedBox(height: 14),
              const _Modules(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shell tabs are opened with `go`, every other screen on top of the shell.
void _open(BuildContext context, String route) {
  const tabs = {'/s/home', '/s/approvals', '/s/kyc', '/s/account'};
  tabs.contains(route) ? context.go(route) : context.push(route);
}

final _n = NumberFormat.decimalPattern('en');
String _d(double v) => NumberFormat('0.0#', 'en').format(v);

class _Banner extends StatelessWidget {
  const _Banner({required this.o});
  final AdminOverview o;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final today = DateFormat.yMMMEd(s.locale.languageCode).format(DateTime.now());
    Widget stat(String label, String value, Color color, {Key? key}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 11, color: c.onHeroMuted)),
          const SizedBox(height: 2),
          Text(value, key: key, style: AppTheme.mono(size: 17, color: color)),
        ]);
    return Container(
      key: const ValueKey('admin-banner'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(AppRadii.xl)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: c.onHeroSuccess.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(AppRadii.pill)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.circle, size: 8, color: c.onHeroSuccess),
              const SizedBox(width: 6),
              Flexible(child: Text(s.t('ovLive'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.onHeroSuccess))),
            ]),
          ),
          Text(today, style: AppTheme.mono(size: 11, color: c.onHeroMuted, weight: FontWeight.w500)),
        ]),
        const SizedBox(height: 12),
        Text(s.t('ovWelcome'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: c.onHero)),
        const SizedBox(height: 6),
        Text(s.t('ovBannerBody'), style: TextStyle(fontSize: 12.5, height: 1.5, color: c.onHeroMuted)),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          AppButton(
              key: const ValueKey('banner-users'),
              label: s.t('ovManageUsers'),
              icon: Icons.person_add_alt_1_outlined,
              size: AppButtonSize.sm,
              onPressed: () => context.push('/s/users')),
          AppButton(
              key: const ValueKey('banner-health'),
              label: s.t('ovHealthMonitor'),
              icon: Icons.monitor_heart_outlined,
              size: AppButtonSize.sm,
              variant: AppButtonVariant.outline,
              onPressed: () => context.push('/s/health')),
        ]),
        const SizedBox(height: 14),
        Divider(color: c.onHeroMuted.withValues(alpha: 0.25)),
        const SizedBox(height: 8),
        Wrap(spacing: 24, runSpacing: 12, children: [
          stat(s.t('ovActiveUsers'), _n.format(o.totalUsers), c.onHero, key: const ValueKey('ribbon-users')),
          stat(s.t('ovPendingVerification'), s.t('ovVendorsN', {'n': o.pendingKyc}), c.onHeroWarning, key: const ValueKey('ribbon-kyc')),
          stat(s.t('ovPendingEvents'), s.t('ovEventsN', {'n': o.pendingEvents}), c.onHeroAccent, key: const ValueKey('ribbon-events')),
          stat(s.t('ovGateSpeed'), s.t('ovGateSpeedValue', {'n': o.gateVerifySeconds.toStringAsFixed(2)}), c.onHeroSuccess,
              key: const ValueKey('ribbon-gate')),
        ]),
      ]),
    );
  }
}

class _ActionRequired extends StatelessWidget {
  const _ActionRequired({required this.o});
  final AdminOverview o;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    if (o.actionNeeded == 0) {
      return Container(
        key: const ValueKey('all-clear'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: c.successBg, borderRadius: BorderRadius.circular(AppRadii.lg)),
        child: Row(children: [
          Icon(Icons.check_circle_outline, color: c.successText),
          const SizedBox(width: 10),
          Expanded(child: Text(s.t('ovAllClear'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.successText))),
        ]),
      );
    }
    Widget count(Key key, int value, String label, String? latest, String fallback, Color color, String route) => AppCard(
          key: key,
          onTap: () => _open(context, route),
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$value', style: AppTheme.mono(size: 22, color: color)),
                Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(latest == null ? fallback : s.t('ovLatest', {'title': latest}),
                    style: AppTheme.mono(size: 10.5, color: c.muted, weight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            Icon(Icons.chevron_right, color: c.muted),
          ]),
        );
    return Container(
      key: const ValueKey('action-required'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.warningBg,
        border: Border.all(color: c.warning.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.warning_amber_rounded, color: c.danger, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('ovActionTitle'), style: const TextStyle(fontWeight: FontWeight.w800)),
              Text(s.t('ovActionBody', {'n': o.actionNeeded}), style: TextStyle(fontSize: 12, color: c.dangerText)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        count(const ValueKey('pending-events'), o.pendingEvents, s.t('ovPendingEventReviews'), o.latestPendingEvent, s.t('ovQueueReady'),
            c.dangerText, '/s/approvals'),
        const SizedBox(height: 8),
        count(const ValueKey('pending-kyc'), o.pendingKyc, s.t('ovVendorKycReviews'), o.latestPendingKyc, s.t('ovQueueReady'), c.warningText, '/s/kyc'),
        const SizedBox(height: 8),
        count(const ValueKey('open-disputes'), o.openDisputes, s.t('ovOpenDisputesSla'), o.latestOpenDispute, s.t('ovArbitrationClear'), c.ink,
            '/s/disputes'),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({super.key, required this.icon, required this.label, required this.value, required this.sub, required this.tone, this.onTap});
  final IconData icon;
  final String label;
  final String value;
  final String sub;
  final Color tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.muted))),
          Icon(icon, size: 18, color: tone),
        ]),
        const SizedBox(height: 8),
        Text(value, style: AppTheme.mono(size: 20)),
        const SizedBox(height: 4),
        Text(sub, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: tone), maxLines: 2),
      ]),
    );
  }
}

class _MetricCards extends StatelessWidget {
  const _MetricCards({required this.o});
  final AdminOverview o;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    String compact(int v) => v >= 1000000 ? '${(v / 1000000).toStringAsFixed(2)}M' : _n.format(v);
    final tiles = <Widget>[
      _Stat(
          key: const ValueKey('stat-users'),
          icon: Icons.group_outlined,
          label: s.t('ovUsers'),
          value: _n.format(o.totalUsers),
          sub: s.t('ovGrowthMonth', {'n': _d(o.usersGrowth)}),
          tone: c.success,
          onTap: () => context.push('/s/users')),
      _Stat(
          key: const ValueKey('stat-events'),
          icon: Icons.event_outlined,
          label: s.t('ovEvents'),
          value: _n.format(o.totalEvents),
          sub: s.t('ovGrowthActive', {'n': _d(o.eventsGrowth)}),
          tone: c.success),
      _Stat(
          key: const ValueKey('stat-bookings'),
          icon: Icons.confirmation_number_outlined,
          label: s.t('ovBookings'),
          value: _n.format(o.totalBookings),
          sub: '+${_d(o.bookingsGrowth)}%',
          tone: c.success),
      _Stat(
          key: const ValueKey('stat-vendors'),
          icon: Icons.business_outlined,
          label: s.t('ovVendors'),
          value: _n.format(o.verifiedVendors),
          sub: s.t('ovKycCoverage', {'n': o.kycCoverage}),
          tone: c.success),
      _Stat(
          key: const ValueKey('stat-revenue'),
          icon: Icons.payments_outlined,
          label: s.t('ovRevenue'),
          value: compact(o.revenue),
          sub: s.t('ovEgpVolume'),
          tone: c.muted),
      _Stat(
          key: const ValueKey('stat-disputes'),
          icon: Icons.shield_outlined,
          label: s.t('ovDisputes'),
          value: _n.format(o.openDisputes),
          sub: s.t(o.openDisputes > 0 ? 'ovNeedsAction' : 'ovClear'),
          tone: o.openDisputes > 0 ? c.dangerText : c.success,
          onTap: () => context.push('/s/disputes')),
    ];
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - 10) / 2;
      return Wrap(spacing: 10, runSpacing: 10, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
    });
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 12.5, color: context.colors.body))),
          const SizedBox(width: 8),
          Text(value, style: AppTheme.mono(size: 13, color: color ?? context.colors.ink)),
        ]),
      );
}

class _Sector extends StatelessWidget {
  const _Sector({super.key, required this.icon, required this.title, required this.badge, required this.rows, required this.percent, required this.color});
  final IconData icon;
  final String title;
  final String badge;
  final List<_Row> rows;
  final int percent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.neutralBg, borderRadius: BorderRadius.circular(AppRadii.md)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
        ]),
        const SizedBox(height: 6),
        Align(alignment: AlignmentDirectional.centerStart, child: StatusChip(badge, tone: Tone.info)),
        ...rows,
        const SizedBox(height: 10),
        ProgressLine(percent: percent),
      ]),
    );
  }
}

class _Sectors extends StatelessWidget {
  const _Sectors({required this.o});
  final AdminOverview o;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return AppCard(
      key: const ValueKey('sectors'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.layers_outlined, size: 18, color: c.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(s.t('ovSectorsTitle'), style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 4),
        Text(s.t('ovSectorsSub'), style: TextStyle(fontSize: 12, color: c.muted)),
        const SizedBox(height: 8),
        Align(alignment: AlignmentDirectional.centerStart, child: StatusChip(s.t('ovLiveSync'), tone: Tone.neutral)),
        const SizedBox(height: 12),
        _Sector(
          key: const ValueKey('sector-ticketing'),
          icon: Icons.confirmation_number_outlined,
          title: s.t('ovSecTicketing'),
          badge: s.t('ovUsersBadge', {'n': _n.format(o.audienceUsers)}),
          color: c.primary,
          percent: o.attendanceRate.round(),
          rows: [
            _Row(s.t('ovIssuedTickets'), _n.format(o.issuedTickets)),
            _Row(s.t('ovAttendanceRate'), '${_d(o.attendanceRate)}%', color: c.successText),
            _Row(s.t('ovAvgTicketPrice'), '${_n.format(o.avgTicketPrice)} EGP'),
            _Row(s.t('ovRefundedTickets'), '${_n.format(o.refundedTickets)} (${_d(o.refundedPercent)}%)', color: c.muted),
          ],
        ),
        const SizedBox(height: 10),
        _Sector(
          key: const ValueKey('sector-organizers'),
          icon: Icons.event_note_outlined,
          title: s.t('ovSecOrganizers'),
          badge: s.t('ovEventsN', {'n': _n.format(o.totalEvents)}),
          color: c.ai,
          percent: 74,
          rows: [
            _Row(s.t('ovVerifiedOrganizers'), _n.format(o.verifiedOrganizers)),
            _Row(s.t('ovActivePublished'), _n.format(o.publishedEvents), color: c.successText),
            _Row(s.t('ovCompletedEvents'), _n.format(o.completedEvents)),
            _Row(s.t('ovUnderReview'), _n.format(o.pendingEvents), color: c.warningText),
          ],
        ),
        const SizedBox(height: 10),
        _Sector(
          key: const ValueKey('sector-vendors'),
          icon: Icons.business_center_outlined,
          title: s.t('ovSecVendors'),
          badge: s.t('ovVendorsN', {'n': _n.format(o.verifiedVendors)}),
          color: c.aiText,
          percent: 92,
          rows: [
            _Row(s.t('ovActiveRfqs'), _n.format(o.activeRfqs)),
            _Row(s.t('ovQuotesSubmitted'), _n.format(o.quotesSubmitted), color: c.aiText),
            _Row(s.t('ovContractsAwarded'), _n.format(o.contractsAwarded), color: c.successText),
            _Row(s.t('ovAvgResponse'), '${_d(o.avgResponseHours)}h'),
          ],
        ),
        const SizedBox(height: 10),
        _Sector(
          key: const ValueKey('sector-ai'),
          icon: Icons.auto_awesome_outlined,
          title: s.t('ovSecAi'),
          badge: 'FastAPI + Socket.IO',
          color: c.success,
          percent: 99,
          rows: [
            _Row(s.t('ovAiSuggestions'), _n.format(o.aiSuggestions), color: c.aiText),
            _Row(s.t('ovSlotExtraction'), '${_d(o.slotExtractionRate)}%', color: c.successText),
            _Row(s.t('ovScansToday'), _n.format(o.scansToday)),
            _Row(s.t('ovReplaysBlocked'), s.t('ovAntiReplay', {'n': o.replaysBlocked})),
          ],
        ),
      ]),
    );
  }
}

class _GrowthChart extends StatelessWidget {
  const _GrowthChart({required this.o});
  final AdminOverview o;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final peak = o.growth.fold<int>(1, (m, g) => [m, g.users, g.bookings].reduce((a, b) => a > b ? a : b));
    const height = 110.0;
    Widget bar(int v, Color color) => Container(
          width: 8,
          height: height * v / peak,
          decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.vertical(top: Radius.circular(3))),
        );
    return AppCard(
      key: const ValueKey('growth-chart'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('ovGrowthTitle'), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        SizedBox(
          height: height + 20,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            for (final g in o.growth)
              Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [bar(g.users, c.primary), const SizedBox(width: 2), bar(g.bookings, c.ai)]),
                const SizedBox(height: 4),
                Text(g.month, style: AppTheme.mono(size: 10, color: c.muted)),
              ]),
          ]),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 14, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.circle, size: 9, color: c.primary), const SizedBox(width: 4), Text(s.t('ovUsers'), style: const TextStyle(fontSize: 11))]),
          Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.circle, size: 9, color: c.ai), const SizedBox(width: 4), Text(s.t('ovBookings'), style: const TextStyle(fontSize: 11))]),
        ]),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(onPressed: () => context.push('/s/health'), child: Text(s.t('ovDetailedTelemetry'))),
        ),
      ]),
    );
  }
}

class _CategoryBars extends StatelessWidget {
  const _CategoryBars({required this.o});
  final AdminOverview o;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final tones = [c.primary, c.ink, c.ai, c.danger, c.success];
    return AppCard(
      key: const ValueKey('category-bars'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(s.t('ovByCategory'), style: const TextStyle(fontWeight: FontWeight.w700))),
          TextButton(onPressed: () => context.push('/s/categories'), child: Text(s.t('ovTaxonomy'))),
        ]),
        for (var i = 0; i < o.categories.length; i++)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(o.categories[i].label(s.isArabic), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
                Text(s.t('ovEventsCount', {'n': o.categories[i].count}), style: AppTheme.mono(size: 12)),
              ]),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.pill),
                child: LinearProgressIndicator(
                  value: o.categories[i].percent.clamp(0, 100) / 100,
                  minHeight: 8,
                  color: tones[i % tones.length],
                  backgroundColor: c.neutralBg,
                ),
              ),
            ]),
          ),
      ]),
    );
  }
}

class _Modules extends StatelessWidget {
  const _Modules();

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final items = <(String, String, IconData, String)>[
      ('overview', 'overview', Icons.speed_outlined, '/s/home'),
      ('users', 'users', Icons.group_outlined, '/s/users'),
      ('kyc', 'kyc', Icons.verified_user_outlined, '/s/kyc'),
      ('approvals', 'approvals', Icons.event_available_outlined, '/s/approvals'),
      ('categories', 'navCategories', Icons.sell_outlined, '/s/categories'),
      ('disputes', 'disputes', Icons.shield_outlined, '/s/disputes'),
      ('health', 'navSystemHealth', Icons.monitor_heart_outlined, '/s/health'),
      ('broadcast', 'navBroadcast', Icons.campaign_outlined, '/s/broadcast'),
      ('settings', 'navPlatformSettings', Icons.settings_outlined, '/s/settings'),
    ];
    return AppCard(
      key: const ValueKey('modules'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('ovModules'), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (context, box) {
          final w = (box.maxWidth - 8) / 2;
          return Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (id, label, icon, route) in items)
              SizedBox(
                width: w,
                child: InkWell(
                  key: ValueKey('module-$id'),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  onTap: () => _open(context, route),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: c.neutralBg, borderRadius: BorderRadius.circular(AppRadii.md)),
                    child: Row(children: [
                      Icon(icon, size: 18, color: c.primary),
                      const SizedBox(width: 8),
                      Expanded(child: Text(s.t(label), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis)),
                    ]),
                  ),
                ),
              ),
          ]);
        }),
      ]),
    );
  }
}
