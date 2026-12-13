import '../../core/material.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/review.dart';
import '../../widgets/common.dart';

/// Read-only stars; [rating] may be fractional (averages).
class Stars extends StatelessWidget {
  const Stars(this.rating, {super.key, this.size = 16});
  final double rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.warning;
    return Semantics(
      label: '${rating.toStringAsFixed(1)} / $maxRating',
      child: ExcludeSemantics(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 1; i <= maxRating; i++)
            Icon(
              rating >= i ? Icons.star_rounded : (rating >= i - 0.5 ? Icons.star_half_rounded : Icons.star_outline_rounded),
              size: size,
              color: color,
            ),
        ]),
      ),
    );
  }
}

/// Big average, stars and count.
class RatingSummaryHeader extends StatelessWidget {
  const RatingSummaryHeader({super.key, required this.summary});
  final ReviewSummary summary;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    if (summary.count == 0) {
      return Text(s.t('noReviewsYet'), style: TextStyle(color: context.colors.muted));
    }
    return Row(children: [
      Text(summary.average.toStringAsFixed(1), style: AppTheme.mono(size: 30, weight: FontWeight.w700)),
      const SizedBox(width: 12),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stars(summary.average, size: 18),
        Text(s.t('reviewsCount', {'n': summary.count}), style: TextStyle(fontSize: 12, color: context.colors.muted)),
      ]),
    ]);
  }
}

class ReviewTile extends StatelessWidget {
  const ReviewTile({super.key, required this.review, this.showEvent = false});
  final Review review;

  /// Vendor reviews show which event they were for.
  final bool showEvent;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final r = review;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(r.reviewerName, style: const TextStyle(fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          Stars(r.rating.toDouble(), size: 14),
        ]),
        Text(
          [if (showEvent && (r.eventTitle ?? '').isNotEmpty) r.eventTitle!, eventDate(r.createdAt, r.createdAt, s.locale.languageCode)]
              .join(' · '),
          style: TextStyle(fontSize: 11.5, color: context.colors.muted),
        ),
        if (r.comment.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(r.comment, style: TextStyle(color: context.colors.body, height: 1.4)),
        ],
      ]),
    );
  }
}

/// Summary, then the reviews (newest first), each separated by a divider.
class ReviewList extends StatelessWidget {
  const ReviewList({super.key, required this.summary, this.showEvent = false, this.limit, this.excludeId, this.onReply});
  final ReviewSummary summary;
  final bool showEvent;
  final int? limit;

  /// Vendor side: shows "Reply" under a review that has no answer yet.
  final void Function(Review review)? onReply;

  /// Left out of the list (e.g. the user's own review, shown on its own).
  final String? excludeId;

  @override
  Widget build(BuildContext context) {
    final all = summary.items.where((r) => r.id != excludeId);
    final items = (limit == null ? all : all.take(limit!)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      RatingSummaryHeader(summary: summary),
      for (final r in items) ...[
        const Divider(height: 18),
        ReviewTile(review: r, showEvent: showEvent),
        if (onReply != null && r.reply == null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: ValueKey('reply-${r.id}'),
              onPressed: () => onReply!(r),
              icon: const Icon(Icons.reply, size: 16),
              label: Text(context.s.t('replyToReview')),
            ),
          ),
      ],
    ]);
  }
}

/// Asks for 1..5 stars and an optional comment, then calls [onSubmit].
/// Errors from the server are shown inside the sheet. Returns true when the
/// review was posted.
Future<bool> showReviewSheet(
  BuildContext context, {
  required String title,
  required String hint,
  required Future<void> Function(int rating, String comment) onSubmit,
}) async {
  final posted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ReviewSheet(title: title, hint: hint, onSubmit: onSubmit),
  );
  return posted == true;
}

class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({required this.title, required this.hint, required this.onSubmit});
  final String title;
  final String hint;
  final Future<void> Function(int rating, String comment) onSubmit;

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  int _rating = 0;
  final _comment = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(_rating, _comment.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 0, 22, 22 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(widget.hint, style: TextStyle(color: c.body)),
          const SizedBox(height: 14),
          Center(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = minRating; i <= maxRating; i++)
                IconButton(
                  key: ValueKey('star-$i'),
                  tooltip: s.t('star_$i'),
                  iconSize: 38,
                  onPressed: _busy ? null : () => setState(() => _rating = i),
                  icon: Icon(i <= _rating ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: i <= _rating ? c.warning : c.muted),
                ),
            ]),
          ),
          Center(
            child: Text(_rating == 0 ? s.t('pickStars') : s.t('star_$_rating'),
                style: TextStyle(fontWeight: FontWeight.w600, color: _rating == 0 ? c.muted : c.ink)),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _comment,
            minLines: 3,
            maxLines: 5,
            maxLength: maxReviewComment,
            enabled: !_busy,
            decoration: InputDecoration(labelText: s.t('commentOptional'), alignLabelWithHint: true),
          ),
          Text(s.t('reviewFinal'), style: TextStyle(fontSize: 12, color: c.muted)),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: c.danger, fontSize: 13)),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _rating == 0 || _busy ? null : _submit,
            child: _busy
                ? SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: c.onPrimary))
                : Text(s.t('submitReview')),
          ),
        ]),
      ),
    );
  }
}

/// Organizer: a vendor's rating and recent reviews, from the marketplace.
Future<void> showVendorReviewsSheet(BuildContext context, {required String vendorName, required Widget body}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
          children: [
            Text(vendorName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            body,
          ],
        ),
      ),
    );

/// Loading / error / data for a review summary inside a card.
class ReviewSummaryCard extends StatelessWidget {
  const ReviewSummaryCard({super.key, required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
            if (trailing != null) trailing!,
          ]),
          const SizedBox(height: 10),
          child,
        ]),
      );
}
