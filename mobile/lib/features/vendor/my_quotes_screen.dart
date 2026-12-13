import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/vendor.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/review_widgets.dart';
import 'vendor_widgets.dart';

/// Vendor: every quotation this company sent (website `MyQuotationsView`):
/// four totals, search, a status filter, and for each quotation its price,
/// advance, the organizer's note, the full proposal and "Withdraw".
class MyQuotesScreen extends ConsumerStatefulWidget {
  const MyQuotesScreen({super.key});

  @override
  ConsumerState<MyQuotesScreen> createState() => _MyQuotesScreenState();
}

class _MyQuotesScreenState extends ConsumerState<MyQuotesScreen> {
  QuotationStatus? _filter;
  String _query = '';

  Tone _tone(QuotationStatus st) => switch (st) {
        QuotationStatus.accepted => Tone.success,
        QuotationStatus.pending => Tone.warning,
        QuotationStatus.rejected => Tone.danger,
        QuotationStatus.expired => Tone.neutral,
      };

  Future<void> _withdraw(Rfq rfq) async {
    final s = context.s;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(s.t('withdrawConfirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('cancel'))),
          TextButton(key: const ValueKey('confirm-withdraw'), onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('withdraw'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(vendorRepositoryProvider).withdrawQuote(rfq.id);
      ref.invalidate(rfqsProvider);
      ref.invalidate(vendorStatsProvider);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('quoteWithdrawn'))));
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final async = ref.watch(rfqsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('myQuotations'))),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(rfqsProvider)),
        data: (all) {
          final mine = [for (final r in all) if (r.quote != null) r];
          final pending = mine.where((r) => r.quote!.status == QuotationStatus.pending).length;
          final awarded = mine.where((r) => r.quote!.status == QuotationStatus.accepted).length;
          final value = mine.fold<int>(0, (sum, r) => sum + r.quote!.total);
          final q = _query.trim().toLowerCase();
          final shown = [
            for (final r in mine)
              if ((_filter == null || r.quote!.status == _filter) &&
                  (q.isEmpty || r.eventTitle.toLowerCase().contains(q) || r.code.toLowerCase().contains(q) || r.organizerName.toLowerCase().contains(q)))
                r,
          ];
          return RefreshIndicator(
            onRefresh: () => ref.refresh(rfqsProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                KpiGrid(children: [
                  KpiTile(icon: Icons.description_outlined, label: s.t('totalProposals'), value: '${mine.length}'),
                  KpiTile(icon: Icons.schedule, label: s.t('pendingReview'), value: '$pending', color: c.warning),
                  KpiTile(icon: Icons.workspace_premium_outlined, label: s.t('awardedQuotes'), value: '$awarded', color: c.success),
                  KpiTile(icon: Icons.payments_outlined, label: s.t('pipelineValue'), value: money(value), color: c.ai),
                ]),
                const SizedBox(height: 14),
                SearchBox(fieldKey: const ValueKey('quotes-search'), hint: s.t('searchProposals'), onChanged: (v) => setState(() => _query = v)),
                const SizedBox(height: 10),
                SizedBox(
                  height: 40,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final (st, key) in <(QuotationStatus?, String)>[
                      (null, 'allQuotes'),
                      (QuotationStatus.pending, 'quoteFilterPending'),
                      (QuotationStatus.accepted, 'quoteFilterAwarded'),
                      (QuotationStatus.rejected, 'quoteFilterDeclined'),
                    ])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(label: Text(s.t(key)), selected: _filter == st, onSelected: (_) => setState(() => _filter = st)),
                      ),
                  ]),
                ),
                const SizedBox(height: 10),
                if (shown.isEmpty)
                  MessageView(icon: Icons.description_outlined, title: s.t('noQuotationsFound'), body: s.t('tryAdjusting'))
                else
                  for (final r in shown)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _QuoteCard(
                        key: ValueKey('quote-card-${r.id}'),
                        rfq: r,
                        tone: _tone(r.quote!.status),
                        onWithdraw: r.quote!.status == QuotationStatus.pending ? () => _withdraw(r) : null,
                      ),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _QuoteCard extends ConsumerWidget {
  const _QuoteCard({super.key, required this.rfq, required this.tone, this.onWithdraw});
  final Rfq rfq;
  final Tone tone;
  final VoidCallback? onWithdraw;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final c = context.colors;
    final q = rfq.quote!;
    final lang = s.locale.languageCode;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          StatusChip(rfq.code, tone: Tone.neutral),
          StatusChip(s.t('quote_${q.status.name}'), tone: tone, dot: true),
          if (q.submittedAt != null)
            Text(s.t('submittedOn', {'date': DateFormat.MMMd(lang).format(q.submittedAt!)}), style: TextStyle(fontSize: 11.5, color: c.muted)),
        ]),
        const SizedBox(height: 10),
        Text(rfq.eventTitle, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 2),
        Text('${s.t('organizer')}: ${rfq.organizerName}', style: TextStyle(fontSize: 12, color: c.muted)),
        if (q.scope.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(q.scope, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.body)),
        ],
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Text(s.t('proposedPrice'), style: TextStyle(fontSize: 11.5, color: c.muted))),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(money(q.total), style: AppTheme.mono(size: 17)),
            if (q.depositPercent != null) Text(s.t('advancePct', {'n': q.depositPercent!}), style: TextStyle(fontSize: 11.5, color: c.muted)),
          ]),
        ]),
        if (q.organizerNote != null && q.organizerNote!.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: c.successBg, borderRadius: BorderRadius.circular(AppRadii.md)),
            child: Text('${s.t('organizerNoteLabel')} ${q.organizerNote}', style: TextStyle(fontSize: 12.5, color: c.successText)),
          ),
        ],
        const Divider(height: 22),
        if (q.status == QuotationStatus.accepted)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(onPressed: () => context.push('/v/orders'), child: Text(s.t('goToOrder'))),
          ),
        Wrap(spacing: 8, runSpacing: 4, alignment: WrapAlignment.end, children: [
          AppButton(
            key: ValueKey('view-proposal-${rfq.id}'),
            label: s.t('viewProposal'),
            icon: Icons.visibility_outlined,
            variant: AppButtonVariant.outline,
            size: AppButtonSize.sm,
            onPressed: () => _showProposal(context, rfq),
          ),
          if (onWithdraw != null)
            AppButton(
              key: ValueKey('withdraw-${rfq.id}'),
              label: s.t('withdraw'),
              icon: Icons.delete_outline,
              variant: AppButtonVariant.ghost,
              size: AppButtonSize.sm,
              onPressed: onWithdraw,
            ),
        ]),
      ]),
    );
  }
}

/// The proposal as the organizer sees it: scope, line items, total and terms.
void _showProposal(BuildContext context, Rfq rfq) {
  final q = rfq.quote!;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final s = ctx.s;
      final c = ctx.colors;
      return SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text(rfq.code, style: AppTheme.mono(size: 12, color: c.link)),
            const SizedBox(height: 4),
            Text(rfq.eventTitle, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            if (q.scope.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(s.t('scopeSummaryLabel'), style: TextStyle(fontSize: 11.5, color: c.muted)),
              Text(q.scope, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.5)),
            ],
            const SizedBox(height: 14),
            Text(s.t('itemizedDeliverables'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            for (final i in q.items)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(AppRadii.md)),
                child: Row(children: [
                  Expanded(child: Text('${i.name} (x${i.quantity})', style: TextStyle(color: c.body, fontSize: 13))),
                  Text(money(i.lineTotal), style: AppTheme.mono(size: 13)),
                ]),
              ),
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(AppRadii.md)),
              child: Row(children: [
                Expanded(child: Text(s.t('totalValue'), style: TextStyle(color: c.onHero, fontWeight: FontWeight.w700))),
                Text(money(q.total), style: AppTheme.mono(size: 15, color: c.onHero)),
              ]),
            ),
            if (q.terms.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('${s.t('paymentTerms')}: ${q.terms}', style: TextStyle(fontSize: 12.5, color: c.body, height: 1.5)),
            ],
            const SizedBox(height: 14),
            AppButton(label: s.t('close'), variant: AppButtonVariant.outline, expand: true, onPressed: () => Navigator.pop(ctx)),
          ],
        ),
      );
    },
  );
}
