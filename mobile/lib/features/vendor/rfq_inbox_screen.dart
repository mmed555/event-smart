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
import 'vendor_widgets.dart';

Tone toneForRfq(RfqStatus s) => switch (s) {
      RfqStatus.newRequest => Tone.info,
      RfqStatus.quoted => Tone.warning,
      RfqStatus.accepted => Tone.success,
      RfqStatus.lost || RfqStatus.expired => Tone.neutral,
    };

/// One RFQ card (website `RfqInboxView` / the overview's "Top AI-matched"):
/// code, AI match, whether this company already quoted, the deadline, the
/// scope in a line, date, place and budget, and the way into the full
/// specification. [compact] is the overview's version, with the AI reason.
class RfqTile extends StatelessWidget {
  const RfqTile({super.key, required this.rfq, this.compact = false});
  final Rfq rfq;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final lang = s.locale.languageCode;
    final r = rfq;
    final match = r.matchScore == null ? null : (r.matchScore! * 100).round();
    final firstLine = r.requirements.split('\n').firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
    final canQuote = r.status == RfqStatus.newRequest;
    return AppCard(
      key: ValueKey('rfq-tile-${r.id}'),
      onTap: () => context.push('/v/rfq/${r.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          StatusChip(r.code, tone: Tone.neutral),
          if (match != null) StatusChip(s.t('match', {'n': match}), tone: Tone.ai),
          if (r.quote != null) StatusChip(s.t('quoteSubmitted'), tone: Tone.success) else StatusChip(s.t('rfq_${r.status.name}'), tone: toneForRfq(r.status)),
        ]),
        if (r.deadline != null) ...[
          const SizedBox(height: 8),
          Row(children: [
            Icon(Icons.schedule, size: 15, color: c.warning),
            const SizedBox(width: 5),
            Expanded(child: Text(s.t('deadlineLabel', {'date': DateFormat.MMMd(lang).format(r.deadline!)}), style: TextStyle(fontSize: 12, color: c.muted))),
          ]),
        ],
        const SizedBox(height: 8),
        Text(r.eventTitle, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        if (firstLine.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(firstLine, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.body, height: 1.4)),
        ],
        const SizedBox(height: 8),
        Wrap(spacing: 14, runSpacing: 4, children: [
          _Meta(Icons.calendar_today_outlined, eventDate(r.eventDate, r.eventDate, lang)),
          if (r.city != null && r.city!.isNotEmpty) _Meta(Icons.place_outlined, r.city!),
          _Meta(Icons.payments_outlined, s.t('vendorMaxBudget', {'amount': money(r.budget)}), strong: true),
        ]),
        if (compact && r.matchReasons.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(AppRadii.md), border: Border.all(color: c.border)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('💡 ${s.t('aiFactors')}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.body)),
              const SizedBox(height: 3),
              Text(r.matchReasons.first, style: TextStyle(fontSize: 12, color: c.body)),
            ]),
          ),
        ],
        const SizedBox(height: 10),
        if (compact)
          Row(children: [
            Expanded(child: Text('${s.t('organizer')}: ${r.organizerName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.muted))),
            AppButton(
              label: s.t(canQuote ? 'reviewSubmitQuote' : 'viewQuotation'),
              variant: AppButtonVariant.dark,
              size: AppButtonSize.sm,
              onPressed: () => context.push('/v/rfq/${r.id}'),
            ),
          ])
        else
          Wrap(spacing: 8, runSpacing: 6, children: [
            AppButton(
              label: s.t(canQuote ? 'submitQuotation' : 'viewQuotation'),
              icon: Icons.description_outlined,
              variant: canQuote ? AppButtonVariant.primary : AppButtonVariant.dark,
              size: AppButtonSize.sm,
              onPressed: () => context.push('/v/rfq/${r.id}'),
            ),
            AppButton(
              label: s.t('viewSpecs'),
              variant: AppButtonVariant.outline,
              size: AppButtonSize.sm,
              onPressed: () => context.push('/v/rfq/${r.id}'),
            ),
          ]),
      ]),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.text, {this.strong = false});
  final IconData icon;
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: context.colors.muted),
        const SizedBox(width: 4),
        Flexible(child: Text(text, style: TextStyle(fontSize: 12, color: context.colors.body, fontWeight: strong ? FontWeight.w700 : FontWeight.w500))),
      ]);
}

class RfqInboxScreen extends ConsumerStatefulWidget {
  const RfqInboxScreen({super.key});

  @override
  ConsumerState<RfqInboxScreen> createState() => _RfqInboxScreenState();
}

class _RfqInboxScreenState extends ConsumerState<RfqInboxScreen> {
  RfqStatus? _filter;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final async = ref.watch(rfqsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('rfqs'))),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(rfqsProvider)),
        data: (all) {
          int count(RfqStatus? st) => st == null ? all.length : all.where((r) => r.status == st).length;
          final q = _query.trim().toLowerCase();
          final items = [
            for (final r in all)
              if ((_filter == null || r.status == _filter) &&
                  (q.isEmpty ||
                      r.eventTitle.toLowerCase().contains(q) ||
                      r.code.toLowerCase().contains(q) ||
                      r.organizerName.toLowerCase().contains(q) ||
                      (r.city ?? '').toLowerCase().contains(q)))
                r,
          ];
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
              child: SearchBox(fieldKey: const ValueKey('rfq-search'), hint: s.t('searchRfqs'), onChanged: (v) => setState(() => _query = v)),
            ),
            SizedBox(
              height: 54,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                children: [
                  for (final st in [null, RfqStatus.newRequest, RfqStatus.quoted, RfqStatus.accepted])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text('${st == null ? s.t('allOpportunities') : s.t('rfq_${st.name}')} · ${count(st)}'),
                        selected: _filter == st,
                        onSelected: (_) => setState(() => _filter = st),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => ref.refresh(rfqsProvider.future),
                child: items.isEmpty
                    ? ListView(children: [MessageView(icon: Icons.inbox_outlined, title: s.t('noMatchingRfqs'), body: s.t('tryAdjusting'))])
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => RfqTile(rfq: items[i]),
                      ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}
