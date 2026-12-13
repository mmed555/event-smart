import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/checkin.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/review_widgets.dart';
import '../notifications/notifications_screen.dart';

class OrganizerHomeScreen extends ConsumerWidget {
  const OrganizerHomeScreen({super.key});

  static Tone toneFor(String status) => switch (status) {
        'PUBLISHED' || 'ACTIVE' || 'APPROVED' => Tone.success,
        'PENDING_APPROVAL' => Tone.warning,
        'REJECTED' || 'CANCELLED' => Tone.danger,
        _ => Tone.neutral,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final c = context.colors;
    final user = ref.watch(authControllerProvider).user;
    final events = ref.watch(organizerEventsProvider);
    final rfqs = ref.watch(organizerRfqsProvider).valueOrNull;
    final orders = ref.watch(organizerOrdersProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(user?.organizationName ?? '', style: TextStyle(fontSize: 12, color: c.muted)),
          Text(s.t('goodMorning', {'name': user?.firstName ?? ''}), style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        actions: const [NotificationBell()],
      ),
      body: events.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(organizerEventsProvider)),
        data: (items) {
          final live = items.where((e) => e.canScan).toList();
          final pending = items.where((e) => e.status == 'PENDING_APPROVAL').toList();
          final sold = items.fold<int>(0, (a, e) => a + e.sold);
          final capacity = items.fold<int>(0, (a, e) => a + e.capacity);
          final revenue = items.any((e) => e.revenue != null) ? items.fold<int>(0, (a, e) => a + (e.revenue ?? 0)) : null;
          final admitted = live.fold<int>(0, (a, e) => a + (ref.watch(attendanceProvider(e.id)).valueOrNull?.checkedIn ?? 0));
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(organizerRfqsProvider);
              ref.invalidate(organizerOrdersProvider);
              ref.invalidate(organizerEventsProvider);
              await ref.read(organizerEventsProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                _WelcomeBanner(name: user?.firstName ?? '', organization: user?.organizationName ?? ''),
                const SizedBox(height: 14),
                KpiGrid(children: [
                  KpiTile(icon: Icons.event_outlined, label: s.t('totalEvents'), value: '${items.length}', onTap: () => context.go('/o/events')),
                  KpiTile(
                    icon: Icons.confirmation_number_outlined,
                    label: s.t('ticketsSold'),
                    value: capacity == 0 ? '$sold' : '$sold · ${(sold * 100 / capacity).round()}%',
                    color: c.ai,
                  ),
                  KpiTile(icon: Icons.payments_outlined, label: s.t('totalRevenue'), value: revenue == null ? '—' : money(revenue), color: c.success),
                  KpiTile(
                    icon: Icons.how_to_reg_outlined,
                    label: s.t('liveCheckedIn'),
                    value: '$admitted',
                    color: c.success,
                    onTap: () => context.push('/o/checkin'),
                  ),
                  KpiTile(
                    icon: Icons.business_center_outlined,
                    label: s.t('activeRfqs'),
                    value: rfqs == null ? '—' : '${rfqs.length}',
                    color: c.warning,
                    onTap: () => context.push('/o/rfqs'),
                  ),
                  KpiTile(
                    icon: Icons.local_shipping_outlined,
                    label: s.t('serviceOrders'),
                    value: orders == null ? '—' : '${orders.length}',
                    color: c.ai,
                    onTap: () => context.go('/o/vendors?tab=orders'),
                  ),
                ]),
                if (pending.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  AppCard(
                    key: const ValueKey('pending-banner'),
                    borderColor: c.primary.withValues(alpha: 0.4),
                    onTap: () => context.go('/o/events'),
                    child: Row(children: [
                      Icon(Icons.schedule, color: c.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(s.t('underReviewBanner', {'n': pending.length}), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          Text('${pending.first.title} — ${s.t('notifiedOnDecision')}', style: TextStyle(fontSize: 12, color: c.muted)),
                        ]),
                      ),
                      Icon(Icons.chevron_right, color: c.muted),
                    ]),
                  ),
                ],
                for (final e in live) Padding(padding: const EdgeInsets.only(top: 14), child: LiveCheckInCard(event: e, scanRoute: '/o/scan/${e.id}')),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(
                    child: Text(s.t('currentEventsSales'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                  TextButton(onPressed: () => context.go('/o/events'), child: Text(s.t('viewAll'))),
                ]),
                const SizedBox(height: 6),
                if (items.isEmpty)
                  MessageView(
                    icon: Icons.event_note_outlined,
                    title: s.t('noEventsYet'),
                    body: s.t('noEventsYetBody'),
                    actionLabel: s.t('createEvent'),
                    onAction: () => context.push('/o/create'),
                  ),
                for (final e in items) Padding(padding: const EdgeInsets.only(bottom: 10), child: _EventOverviewCard(event: e)),
                const SizedBox(height: 8),
                _PlannerCard(),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The website's dark welcome banner with the two quick actions.
class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({required this.name, required this.organization});
  final String name;
  final String organization;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return DecoratedBox(
      key: const ValueKey('welcome-banner'),
      decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(AppRadii.lg)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            StatusChip(s.t('verifiedOrganizer'), tone: Tone.info),
            Text(organization, style: AppTheme.mono(size: 11, color: c.onHeroMuted)),
          ]),
          const SizedBox(height: 12),
          Text(s.t('welcomeBackName', {'name': name}), style: TextStyle(color: c.onHero, fontSize: 21, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(s.t('organizerWelcomeBody'), style: TextStyle(color: c.onHeroMuted, fontSize: 12.5, height: 1.5)),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            AppButton(
              key: const ValueKey('banner-create'),
              label: s.t('createEvent'),
              icon: Icons.add,
              size: AppButtonSize.sm,
              onPressed: () => context.push('/o/create'),
            ),
            AppButton(
              key: const ValueKey('banner-scanner'),
              label: s.t('liveGateScanner'),
              icon: Icons.qr_code_scanner,
              variant: AppButtonVariant.outline,
              size: AppButtonSize.sm,
              onPressed: () => context.push('/o/checkin'),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// One event of "Current Events & Sales Progress": status, date, tickets
/// sold, and the way into its command center.
class _EventOverviewCard extends ConsumerWidget {
  const _EventOverviewCard({required this.event});
  final OrganizerEvent event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final c = context.colors;
    final e = event;
    final occupancy = e.capacity == 0 ? 0 : (e.sold * 100 / e.capacity).round();
    return AppCard(
      key: ValueKey('overview-event-${e.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          StatusChip(s.t('status_${e.status}'), tone: OrganizerHomeScreen.toneFor(e.status)),
          const SizedBox(width: 8),
          Expanded(child: Text(eventDate(e.startsAt, e.startsAt, s.locale.languageCode), style: AppTheme.mono(size: 11, color: c.muted))),
        ]),
        const SizedBox(height: 8),
        Text(e.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        Text(e.city, style: TextStyle(fontSize: 12.5, color: c.muted)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '${s.t('ticketsSoldColon')} ', style: TextStyle(fontSize: 12.5, color: c.body)),
                TextSpan(text: '${e.sold} / ${e.capacity}', style: AppTheme.mono(size: 12.5)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text('$occupancy%', style: AppTheme.mono(size: 12.5, color: c.link)),
        ]),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: e.capacity == 0 ? 0 : (e.sold / e.capacity).clamp(0, 1).toDouble(),
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
          backgroundColor: c.border,
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          AppButton(
            key: ValueKey('open-command-${e.id}'),
            label: s.t('manageEvent'),
            icon: Icons.tune,
            variant: AppButtonVariant.dark,
            size: AppButtonSize.sm,
            onPressed: () => context.push('/o/command?event=${e.id}'),
          ),
          if (e.status == 'APPROVED')
            AppButton(
              label: s.t('publish'),
              variant: AppButtonVariant.success,
              size: AppButtonSize.sm,
              onPressed: () async {
                try {
                  await ref.read(organizerRepositoryProvider).publish(e.id);
                  ref.invalidate(organizerEventsProvider);
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('publishedMsg'))));
                } catch (err) {
                  if (context.mounted) showError(context, err);
                }
              },
            ),
        ]),
      ]),
    );
  }
}

/// "AI Logistics Planner" quick launch.
class _PlannerCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return AppCard(
      key: const ValueKey('planner-card'),
      borderColor: c.ai.withValues(alpha: 0.3),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.auto_awesome, color: c.ai, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(s.t('aiPlanner'), style: TextStyle(fontWeight: FontWeight.w700, color: c.aiText))),
        ]),
        const SizedBox(height: 8),
        Text(s.t('plannerCardBody'), style: TextStyle(fontSize: 12.5, color: c.body, height: 1.5)),
        const SizedBox(height: 12),
        AppButton(
          label: s.t('startAiPlanning'),
          icon: Icons.auto_awesome,
          variant: AppButtonVariant.ai,
          expand: true,
          onPressed: () => context.push('/o/planner'),
        ),
      ]),
    );
  }
}

/// Dark card with the live Socket.IO counter, like the prototype dashboard.
class LiveCheckInCard extends ConsumerWidget {
  const LiveCheckInCard({super.key, required this.event, this.scanRoute});
  final OrganizerEvent event;

  /// Where tapping the card goes (the gate scanner for this event).
  final String? scanRoute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final snap = ref.watch(attendanceProvider(event.id)).valueOrNull ??
        AttendanceSnapshot(eventId: event.id, checkedIn: 0, capacity: event.capacity);

    final c = context.colors;
    return Material(
      color: c.hero,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: scanRoute == null ? null : () => context.push(scanRoute!),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text('${event.title} · ${s.t('liveCheckin')}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.onHeroMuted, fontSize: 12)),
              ),
              const StatusChip('Socket.IO', tone: Tone.success),
            ]),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${snap.checkedIn}', style: AppTheme.mono(size: 26, color: c.onHero)),
              Text(' / ${snap.capacity}', style: AppTheme.mono(size: 14, color: c.onHeroMuted)),
              const Spacer(),
              Text('${(snap.ratio * 100).toStringAsFixed(1)}%', style: AppTheme.mono(size: 13, color: c.onHeroSuccess)),
            ]),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: snap.ratio,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              color: c.onHeroSuccess,
              backgroundColor: c.heroRaised,
            ),
            if (scanRoute != null) ...[
              const SizedBox(height: 12),
              Row(children: [
                Icon(Icons.qr_code_scanner, color: c.onHero, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(s.t('openScanner'), style: TextStyle(color: c.onHero, fontWeight: FontWeight.w600))),
                Icon(Icons.chevron_right, color: c.onHero.withValues(alpha: 0.54)),
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}
