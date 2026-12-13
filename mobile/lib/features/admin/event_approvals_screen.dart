import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/admin.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../vendor/vendor_widgets.dart' show SearchBox;

Tone toneForEventStatus(String status) => switch (status) {
      'APPROVED' || 'PUBLISHED' => Tone.success,
      'REJECTED' => Tone.danger,
      _ => Tone.warning,
    };

/// The website's filter pills: Pending / Approved / Rejected / All.
enum EventFilter { pending, approved, rejected, all }

bool _matches(EventFilter f, EventReview e) => switch (f) {
      EventFilter.pending => e.isPending,
      EventFilter.approved => e.isLive,
      EventFilter.rejected => e.status == 'REJECTED' || e.status == 'CANCELLED',
      EventFilter.all => true,
    };

String _filterKey(EventFilter f) => switch (f) {
      EventFilter.pending => 'eqPending',
      EventFilter.approved => 'eqApproved',
      EventFilter.rejected => 'eqRejected',
      EventFilter.all => 'all',
    };

class EventApprovalsScreen extends ConsumerStatefulWidget {
  const EventApprovalsScreen({super.key});

  @override
  ConsumerState<EventApprovalsScreen> createState() => _EventApprovalsScreenState();
}

class _EventApprovalsScreenState extends ConsumerState<EventApprovalsScreen> {
  EventFilter _filter = EventFilter.pending;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final async = ref.watch(eventReviewsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('eventApprovals'))),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(eventReviewsProvider)),
        data: (all) {
          int count(EventFilter f) => all.where((e) => _matches(f, e)).length;
          final q = _query.trim().toLowerCase();
          final shown = [
            for (final e in all)
              if (_matches(_filter, e) && (q.isEmpty || '${e.title} ${e.organizerName} ${e.city} ${e.venue}'.toLowerCase().contains(q))) e,
          ]..sort((a, b) => (b.submittedAt ?? DateTime(0)).compareTo(a.submittedAt ?? DateTime(0)));
          return RefreshIndicator(
            onRefresh: () => ref.refresh(eventReviewsProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                SearchBox(fieldKey: const ValueKey('events-search'), hint: s.t('eqSearch'), onChanged: (v) => setState(() => _query = v)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final f in EventFilter.values)
                    ChoiceChip(
                      key: ValueKey('events-filter-${f.name}'),
                      label: Text('${s.t(_filterKey(f))} · ${count(f)}'),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                ]),
                const SizedBox(height: 10),
                if (shown.isEmpty)
                  MessageView(icon: Icons.task_alt, title: s.t(_filter == EventFilter.pending && q.isEmpty ? 'noPending' : 'eqEmpty'), body: '')
                else
                  for (final r in shown) Padding(padding: const EdgeInsets.only(bottom: 10), child: _ReviewTile(review: r)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review});
  final EventReview review;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return AppCard(
      onTap: () => context.push('/s/event/${review.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(review.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15))),
          StatusChip(s.t('status_${review.status}'), tone: toneForEventStatus(review.status)),
        ]),
        Text('${review.organizerName} · ${review.venue.isEmpty ? review.city : '${review.venue}, ${review.city}'}',
            style: TextStyle(fontSize: 12, color: context.colors.muted)),
        if (review.submittedAt != null)
          Text(s.t('kqSubmitted', {'date': stamp(review.submittedAt!, s.locale.languageCode)}),
              style: AppTheme.mono(size: 11, color: context.colors.muted, weight: FontWeight.w500)),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: Text(eventDate(review.startsAt, review.endsAt, s.locale.languageCode),
                style: TextStyle(fontSize: 12, color: context.colors.muted)),
          ),
          Text('${s.t('inspect')} ›', style: TextStyle(color: context.colors.link, fontWeight: FontWeight.w600, fontSize: 13)),
        ]),
        if (review.rejectionReason != null) ...[
          const SizedBox(height: 6),
          Text(review.rejectionReason!, style: TextStyle(fontSize: 12, color: context.colors.dangerText)),
        ],
      ]),
    );
  }
}
