import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/admin.dart';
import '../../models/vendor.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../vendor/vendor_widgets.dart' show SearchBox;

Tone toneForKyc(KycStatus s) => switch (s) {
      KycStatus.verified => Tone.success,
      KycStatus.pending => Tone.warning,
      KycStatus.rejected => Tone.danger,
      KycStatus.revisionRequested => Tone.warning,
      KycStatus.unverified => Tone.neutral,
    };

/// The website's filter pills: Pending / Revision Req. / Verified / All.
enum KycFilter { pending, revision, verified, all }

bool _matches(KycFilter f, KycStatus st) => switch (f) {
      KycFilter.pending => st == KycStatus.pending,
      KycFilter.revision => st == KycStatus.revisionRequested,
      KycFilter.verified => st == KycStatus.verified,
      KycFilter.all => true,
    };

String _filterKey(KycFilter f) => switch (f) {
      KycFilter.pending => 'kqPending',
      KycFilter.revision => 'kqRevision',
      KycFilter.verified => 'kqVerified',
      KycFilter.all => 'all',
    };

class KycQueueScreen extends ConsumerStatefulWidget {
  const KycQueueScreen({super.key});

  @override
  ConsumerState<KycQueueScreen> createState() => _KycQueueScreenState();
}

class _KycQueueScreenState extends ConsumerState<KycQueueScreen> {
  KycFilter _filter = KycFilter.pending;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final async = ref.watch(kycQueueProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('vendorKyc'))),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(kycQueueProvider)),
        data: (items) {
          int count(KycFilter f) => items.where((r) => _matches(f, r.kyc.status)).length;
          final q = _query.trim().toLowerCase();
          final shown = [
            for (final r in items)
              if (_matches(_filter, r.kyc.status) &&
                  (q.isEmpty || '${r.companyName} ${r.contactPerson ?? ''} ${r.email ?? ''} ${r.category}'.toLowerCase().contains(q)))
                r,
          ]..sort((a, b) => (b.submittedAt ?? DateTime(0)).compareTo(a.submittedAt ?? DateTime(0)));
          return RefreshIndicator(
            onRefresh: () => ref.refresh(kycQueueProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                SearchBox(fieldKey: const ValueKey('kyc-search'), hint: s.t('kqSearch'), onChanged: (v) => setState(() => _query = v)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final f in KycFilter.values)
                    ChoiceChip(
                      key: ValueKey('kyc-filter-${f.name}'),
                      label: Text('${s.t(_filterKey(f))} · ${count(f)}'),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                ]),
                const SizedBox(height: 10),
                if (shown.isEmpty)
                  MessageView(
                      icon: Icons.task_alt, title: s.t(_filter == KycFilter.pending && q.isEmpty ? 'noPending' : 'kqEmpty'), body: '')
                else
                  for (final r in shown) Padding(padding: const EdgeInsets.only(bottom: 10), child: _VendorTile(review: r)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _VendorTile extends StatelessWidget {
  const _VendorTile({required this.review});
  final KycReview review;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final pending = review.kyc.status == KycStatus.pending;
    return AppCard(
      key: ValueKey('kyc-${review.vendorId}'),
      onTap: () => context.push('/s/vendor/${review.vendorId}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(10)),
            child: Text(review.initials, style: TextStyle(color: c.onHero, fontWeight: FontWeight.w700, fontSize: 13)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(review.companyName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text('${review.category} · ${review.city}', style: TextStyle(fontSize: 12, color: c.muted)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 12, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          StatusChip(s.t('kyc_${review.kyc.status.name}'), tone: toneForKyc(review.kyc.status)),
          if ((review.contactPerson ?? '').isNotEmpty) Text(review.contactPerson!, style: TextStyle(fontSize: 12, color: c.body)),
          if (review.submittedAt != null)
            Text(s.t('kqSubmitted', {'date': stamp(review.submittedAt!, s.locale.languageCode)}),
                style: AppTheme.mono(size: 11, color: c.muted, weight: FontWeight.w500)),
        ]),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Text(s.t(pending ? 'kqReview' : 'kqView'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.link)),
        ),
      ]),
    );
  }
}
