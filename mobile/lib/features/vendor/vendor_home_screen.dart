import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/vendor.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../notifications/notifications_screen.dart';
import '../orders/service_order_widgets.dart';
import 'rfq_inbox_screen.dart';

class VendorHomeScreen extends ConsumerWidget {
  const VendorHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final c = context.colors;
    final lang = s.locale.languageCode;
    final user = ref.watch(authControllerProvider).user;
    final profile = ref.watch(vendorProfileProvider).valueOrNull;
    final stats = ref.watch(vendorStatsProvider);
    final rfqs = ref.watch(rfqsProvider);
    final orders = ref.watch(vendorOrdersProvider);
    final name = profile == null ? (user?.organizationName ?? user?.name ?? '') : VendorProfile.localized(lang, profile.name, profile.nameAr);

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.t('vendorPortal'), style: TextStyle(fontSize: 12, color: c.muted)),
          Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        actions: const [NotificationBell()],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(vendorProfileProvider);
          ref.invalidate(vendorStatsProvider);
          ref.invalidate(rfqsProvider);
          ref.invalidate(vendorOrdersProvider);
          await ref.read(rfqsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            _Banner(name: name, tagline: profile == null ? '' : VendorProfile.localized(lang, profile.tagline, profile.taglineAr)),
            const SizedBox(height: 14),
            stats.when(
              data: (st) => _Kpis(stats: st),
              loading: () => const SizedBox(height: 120, child: Center(child: CircularProgressIndicator())),
              error: (e, _) => MessageView.error(context, e, () => ref.invalidate(vendorStatsProvider)),
            ),
            const SizedBox(height: 20),
            Row(children: [
              Icon(Icons.auto_awesome, size: 20, color: c.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(s.t('topAiMatchedRfqs'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              TextButton(onPressed: () => context.go('/v/rfqs'), child: Text(s.t('viewAll'))),
            ]),
            Text(s.t('rankedByMatching'), style: TextStyle(fontSize: 12, color: c.muted)),
            const SizedBox(height: 10),
            ...rfqs.when<List<Widget>>(
              data: (items) {
                final top = [...items.where((r) => r.status != RfqStatus.expired && r.status != RfqStatus.lost)]
                  ..sort((a, b) => (b.matchScore ?? 0).compareTo(a.matchScore ?? 0));
                return [for (final r in top.take(2)) Padding(padding: const EdgeInsets.only(bottom: 10), child: RfqTile(rfq: r, compact: true))];
              },
              loading: () => [const SizedBox(height: 60, child: Center(child: CircularProgressIndicator()))],
              error: (e, _) => [MessageView.error(context, e, () => ref.invalidate(rfqsProvider))],
            ),
            const SizedBox(height: 10),
            Row(children: [
              Icon(Icons.trending_up, size: 20, color: c.warning),
              const SizedBox(width: 8),
              Expanded(child: Text(s.t('activeOrdersProgress'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              TextButton(onPressed: () => context.push('/v/orders'), child: Text(s.t('allOrders'))),
            ]),
            const SizedBox(height: 6),
            ...orders.when<List<Widget>>(
              data: (items) => [
                for (final o in items.take(4)) Padding(padding: const EdgeInsets.only(bottom: 10), child: ServiceOrderTile(order: o, asVendor: true)),
              ],
              loading: () => [const SizedBox(height: 60, child: Center(child: CircularProgressIndicator()))],
              error: (e, _) => [MessageView.error(context, e, () => ref.invalidate(vendorOrdersProvider))],
            ),
            const SizedBox(height: 10),
            stats.maybeWhen(data: (st) => _Reputation(stats: st), orElse: () => const SizedBox.shrink()),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.name, required this.tagline});
  final String name;
  final String tagline;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return DecoratedBox(
      key: const ValueKey('vendor-banner'),
      decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(AppRadii.lg)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            StatusChip(s.t('verifiedVendorActive'), tone: Tone.success, dot: true),
            Text(DateFormat.yMMMEd(s.locale.languageCode).format(DateTime.now()), style: AppTheme.mono(size: 11, color: c.onHeroMuted)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Flexible(child: Text(name, style: TextStyle(color: c.onHero, fontSize: 20, fontWeight: FontWeight.w800))),
            const SizedBox(width: 8),
            Icon(Icons.verified_user, size: 20, color: c.success),
          ]),
          if (tagline.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(tagline, style: TextStyle(color: c.onHeroMuted, fontSize: 12.5, height: 1.5)),
          ],
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            AppButton(
              key: const ValueKey('banner-rfqs'),
              label: s.t('browseMatchingRfqs'),
              icon: Icons.auto_awesome,
              size: AppButtonSize.sm,
              onPressed: () => context.go('/v/rfqs'),
            ),
            AppButton(
              key: const ValueKey('banner-services'),
              label: s.t('manageServices'),
              icon: Icons.add,
              variant: AppButtonVariant.outline,
              size: AppButtonSize.sm,
              onPressed: () => context.go('/v/services'),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// The overview's five KPI cards: new RFQs, active quotes, ongoing orders,
/// rating and total pipeline, each with the website's badge and caption.
class _Kpis extends StatelessWidget {
  const _Kpis({required this.stats});
  final VendorStats stats;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final st = stats;
    final kilo = NumberFormat.decimalPattern('en').format(st.totalEarnings ~/ 1000);
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - 10) / 2;
      return Wrap(spacing: 10, runSpacing: 10, children: [
        SizedBox(
          width: w,
          child: _Kpi(
            key: const ValueKey('kpi-new-rfqs'),
            icon: Icons.work_outline,
            color: c.primary,
            label: s.t('newRfqs'),
            value: '${st.newRfqs}',
            chip: s.t('kpiActive'),
            chipTone: Tone.success,
            caption: s.t('kpiAwaitingProposal'),
            onTap: () => context.go('/v/rfqs'),
          ),
        ),
        SizedBox(
          width: w,
          child: _Kpi(
            key: const ValueKey('kpi-active-quotes'),
            icon: Icons.description_outlined,
            color: c.ai,
            label: s.t('activeQuotes'),
            value: '${st.pendingQuotes}',
            chip: s.t('kpiPending'),
            chipTone: Tone.warning,
            caption: s.t('winRate', {'n': st.winRatePercent}),
            onTap: () => context.push('/v/quotes'),
          ),
        ),
        SizedBox(
          width: w,
          child: _Kpi(
            key: const ValueKey('kpi-orders'),
            icon: Icons.trending_up,
            color: c.warning,
            label: s.t('ongoingOrders'),
            value: '${st.activeOrders}',
            chip: s.t('inProgressChip'),
            chipTone: Tone.info,
            caption: s.t('milestonesOnSchedule'),
            onTap: () => context.push('/v/orders'),
          ),
        ),
        SizedBox(
          width: w,
          child: _Kpi(
            key: const ValueKey('kpi-rating'),
            icon: Icons.star,
            color: c.warning,
            label: s.t('organizerRating'),
            value: st.rating.toStringAsFixed(1),
            chip: '/ 5.0',
            chipTone: Tone.neutral,
            caption: s.t('fromReviews', {'n': st.reviewsCount}),
            onTap: () => context.push('/v/reviews'),
          ),
        ),
        SizedBox(
          width: box.maxWidth,
          child: _Kpi(
            key: const ValueKey('kpi-pipeline'),
            icon: Icons.payments_outlined,
            color: c.success,
            label: s.t('totalPipeline'),
            value: '${kilo}k EGP',
            caption: s.t('deliveredProjects', {'n': st.deliveredProjects}),
            captionColor: c.successText,
          ),
        ),
      ]);
    });
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.caption,
    this.chip,
    this.chipTone = Tone.neutral,
    this.captionColor,
    this.onTap,
  });
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String caption;
  final String? chip;
  final Tone chipTone;
  final Color? captionColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: c.muted, fontWeight: FontWeight.w600))),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(value, style: AppTheme.mono(size: 20)),
          if (chip != null) StatusChip(chip!, tone: chipTone),
        ]),
        const SizedBox(height: 4),
        Text(caption, style: TextStyle(fontSize: 11.5, color: captionColor ?? c.muted)),
      ]),
    );
  }
}

class _Reputation extends StatelessWidget {
  const _Reputation({required this.stats});
  final VendorStats stats;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return AppCard(
      key: const ValueKey('vendor-reputation'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.star, size: 18, color: c.warning),
          const SizedBox(width: 6),
          Expanded(child: Text(s.t('reputationScore'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
          Text(s.t('onTimePct', {'n': stats.onTimeRate}), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: c.successText)),
        ]),
        const SizedBox(height: 8),
        Text(s.t('reputationBody', {'rating': stats.rating.toStringAsFixed(1), 'n': stats.onTimeRate}),
            style: TextStyle(fontSize: 12.5, color: c.body, height: 1.5)),
        const SizedBox(height: 10),
        AppButton(
          label: s.t('viewAllReviews'),
          variant: AppButtonVariant.outline,
          size: AppButtonSize.sm,
          expand: true,
          onPressed: () => context.push('/v/reviews'),
        ),
      ]),
    );
  }
}

/// Yellow / red / blue banner telling the vendor where their KYC stands.
class KycBanner extends StatelessWidget {
  const KycBanner({super.key, required this.kyc, this.onTap});
  final VendorKyc kyc;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final (bg, border, fg, icon, title, body) = switch (kyc.status) {
      KycStatus.pending => (c.primarySoft, c.primary.withValues(alpha: 0.35), c.primaryDark, Icons.hourglass_top,
          s.t('kyc_pending'), s.t('kycPendingBody')),
      KycStatus.rejected || KycStatus.revisionRequested => (c.dangerBg, c.danger.withValues(alpha: 0.35), c.dangerText, Icons.error_outline,
          s.t('kycRejected'), kyc.rejectionReason ?? s.t('kycRejectedBody')),
      _ => (c.warningBg, c.warning.withValues(alpha: 0.4), c.warningText, Icons.warning_amber_rounded,
          s.t('kycRequired'), s.t('kycBody')),
    };
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: border)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: fg),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: fg)),
                Text(body, style: TextStyle(fontSize: 12.5, color: fg)),
              ]),
            ),
            if (onTap != null) Icon(Icons.chevron_right, color: fg),
          ]),
        ),
      ),
    );
  }
}
