import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/review.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'rating_widgets.dart';

/// Vendor: the reviews organizers left after completed service orders — the
/// vendor's performance history (`/v/reviews`).
class VendorReviewsScreen extends ConsumerWidget {
  const VendorReviewsScreen({super.key});

  Future<void> _reply(BuildContext context, WidgetRef ref, Review review) async {
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _ReplySheet(),
    );
    if (text == null || !context.mounted) return;
    try {
      await ref.read(reviewRepositoryProvider).replyToReview(review.id, text);
      ref.invalidate(myVendorReviewsProvider);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(myVendorReviewsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('reviewsReceived'))),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(myVendorReviewsProvider)),
        data: (summary) => RefreshIndicator(
          onRefresh: () => ref.refresh(myVendorReviewsProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Text(s.t('vendorReviewsBody'), style: TextStyle(color: context.colors.muted, fontSize: 12.5)),
              const SizedBox(height: 12),
              _Breakdown(summary: summary),
              const SizedBox(height: 12),
              AppCard(
                child: ReviewList(
                  summary: summary,
                  showEvent: true,
                  onReply: (r) => _reply(context, ref, r),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The website's rating breakdown: the overall score with its stars and the
/// four dimension bars (quality, punctuality, communication, value).
class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.summary});
  final ReviewSummary summary;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final d = summary.dimensions;
    Widget bar(String key, double value, Color color) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t(key), style: TextStyle(fontSize: 11.5, color: c.muted, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text('${value.toStringAsFixed(1)} / 5.0', style: AppTheme.mono(size: 14)),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              child: LinearProgressIndicator(value: (value / 5).clamp(0.0, 1.0), minHeight: 6, color: color, backgroundColor: c.neutralBg),
            ),
          ]),
        );
    return AppCard(
      key: const ValueKey('reviews-breakdown'),
      child: Column(children: [
        Text(summary.average.toStringAsFixed(1), style: AppTheme.mono(size: 34)),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < 5; i++) Icon(Icons.star, size: 16, color: i < summary.average.round() ? c.warning : c.border),
        ]),
        const SizedBox(height: 4),
        Text(s.t('basedOnReviews', {'n': summary.count}), style: TextStyle(fontSize: 11.5, color: c.muted)),
        if (d != null) ...[
          const Divider(height: 24),
          Row(children: [bar('scoreQuality', d.quality, c.success), const SizedBox(width: 12), bar('scorePunctuality', d.punctuality, c.primary)]),
          const SizedBox(height: 12),
          Row(children: [bar('scoreCommunication', d.communication, c.ai), const SizedBox(width: 12), bar('scoreValue', d.value, c.warning)]),
        ],
      ]),
    );
  }
}

/// Organizer: a vendor's rating and recent reviews (opened from the
/// marketplace card).
class VendorReviewsBody extends ConsumerWidget {
  const VendorReviewsBody({super.key, required this.vendorId});
  final String vendorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(vendorReviewsProvider(vendorId)).when(
        loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(vendorReviewsProvider(vendorId))),
        data: (summary) => ReviewList(summary: summary, showEvent: true),
      );
}

class _ReplySheet extends StatefulWidget {
  const _ReplySheet();

  @override
  State<_ReplySheet> createState() => _ReplySheetState();
}

class _ReplySheetState extends State<_ReplySheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('replyToReview'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('reply-text'),
          controller: _text,
          autofocus: true,
          minLines: 3,
          maxLines: 5,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: s.t('replyHint')),
        ),
        const SizedBox(height: 12),
        AppButton(
          key: const ValueKey('reply-post'),
          label: s.t('postReply'),
          expand: true,
          onPressed: _text.text.trim().isEmpty ? null : () => Navigator.pop(context, _text.text.trim()),
        ),
      ]),
    );
  }
}
