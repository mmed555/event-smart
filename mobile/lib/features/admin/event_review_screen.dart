import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/admin.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/review_widgets.dart';
import 'event_approvals_screen.dart';

class EventReviewScreen extends ConsumerStatefulWidget {
  const EventReviewScreen({super.key, required this.eventId});
  final String eventId;

  @override
  ConsumerState<EventReviewScreen> createState() => _EventReviewScreenState();
}

class _EventReviewScreenState extends ConsumerState<EventReviewScreen> {
  bool _busy = false;

  Future<void> _decide(EventReview review, {required bool approve}) async {
    final s = context.s;
    String? reason;
    if (!approve) {
      reason = await showRejectSheet(
        context,
        title: s.t('rejectTitle', {'title': review.title}),
        reasonKeys: const ['reasonDetails', 'reasonSpeakers', 'reasonPolicy', 'reasonOther'],
      );
      if (reason == null) return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(adminRepositoryProvider).decideEvent(review.id, approve: approve, reason: reason);
      ref.invalidate(eventReviewsProvider);
      ref.invalidate(adminOverviewProvider);
      ref.invalidate(eventReviewProvider(review.id));
      ref.invalidate(organizerEventsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t(approve ? 'approvedMsg' : 'rejectedMsg'))));
      context.pop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The website's "Emergency Suspend" of an approved event.
  Future<void> _suspend(EventReview review) async {
    final s = context.s;
    final reason = await showRejectSheet(
      context,
      title: s.t('erSuspendTitle', {'title': review.title}),
      reasonKeys: const ['reasonPolicy', 'reasonDetails', 'reasonOther'],
      confirmKey: 'erSuspend',
    );
    if (reason == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(adminRepositoryProvider).cancelEvent(review.id, reason: reason);
      ref.invalidate(eventReviewsProvider);
      ref.invalidate(eventReviewProvider(review.id));
      ref.invalidate(organizerEventsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('erSuspendedMsg'))));
      context.pop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final async = ref.watch(eventReviewProvider(widget.eventId));
    return async.when(
      loading: () => Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
      error: (e, _) =>
          Scaffold(appBar: AppBar(), body: MessageView.error(context, e, () => ref.invalidate(eventReviewProvider(widget.eventId)))),
      data: (r) {
        final days = r.endsAt.difference(DateTime(r.startsAt.year, r.startsAt.month, r.startsAt.day)).inDays + 1;
        return Scaffold(
          appBar: AppBar(
            title: Text(s.t('reviewEvent')),
            actions: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 14),
                child: Center(child: StatusChip(s.t('status_${r.status}'), tone: toneForEventStatus(r.status))),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  EventThumb(seed: r.id, size: double.infinity, height: 110),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      Text('${r.organizerName} · ${eventDate(r.startsAt, r.endsAt, s.locale.languageCode)} · ${r.city}',
                          style: TextStyle(fontSize: 13, color: context.colors.body)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
                    child: Text(s.t('checklist'),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: .5, color: context.colors.muted)),
                  ),
                  _Check(ok: r.organizerVerified, text: s.t('organizerVerified')),
                  _Check(ok: true, text: s.t('scheduleSet', {'n': days})),
                  _Check(ok: r.ticketTypes > 0, text: s.t('ticketsSet', {'n': r.ticketTypes, 'c': r.capacity})),
                  _Check(ok: r.speakers > 0, text: r.speakers > 0 ? s.t('speakersSet', {'n': r.speakers}) : s.t('noSpeakers')),
                ]),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('description'),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: .5, color: context.colors.muted)),
                  const SizedBox(height: 6),
                  Text(r.description, style: TextStyle(height: 1.5, color: context.colors.body)),
                ]),
              ),
              if (r.tiers.isNotEmpty) ...[
                const SizedBox(height: 12),
                AppCard(
                  key: const ValueKey('review-tiers'),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _Label(s.t('erTiers')),
                    for (final t in r.tiers)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(children: [
                          Expanded(child: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                          Text(s.t('erTierLine', {'price': t.price, 'cap': t.capacity}), style: AppTheme.mono(size: 12)),
                        ]),
                      ),
                  ]),
                ),
              ],
              if (r.agenda.isNotEmpty) ...[
                const SizedBox(height: 12),
                AppCard(
                  key: const ValueKey('review-agenda'),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _Label(s.t('erAgenda')),
                    for (final a in r.agenda)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          SizedBox(width: 74, child: Text(a.time, style: AppTheme.mono(size: 12, color: context.colors.muted))),
                          Expanded(child: Text(a.title)),
                        ]),
                      ),
                  ]),
                ),
              ],
              const SizedBox(height: 12),
              AppCard(
                key: const ValueKey('review-organizer'),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _Label(s.t('erOrganizer')),
                  const SizedBox(height: 8),
                  _Fact(s.t('erName'), r.organizerName),
                  if ((r.organizerEmail ?? '').isNotEmpty) _Fact(s.t('email'), r.organizerEmail!),
                  if (r.submittedAt != null) _Fact(s.t('krSubmitted'), stamp(r.submittedAt!, s.locale.languageCode)),
                ]),
              ),
              const SizedBox(height: 12),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                key: const ValueKey('review-scan'),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 4), child: _Label(s.t('erScan'))),
                  _Check(ok: r.contentClean, text: s.t('erContentSafe')),
                  _Check(ok: r.venueConfirmed, text: s.t('erVenueOk')),
                  _Check(ok: r.pricingValid, text: s.t('erPricingOk')),
                ]),
              ),
              if (r.rejectionReason != null) ...[
                const SizedBox(height: 12),
                Text(r.rejectionReason!, style: TextStyle(color: context.colors.dangerText)),
              ],
              if (r.isLive) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  key: const ValueKey('emergency-suspend'),
                  style: OutlinedButton.styleFrom(foregroundColor: context.colors.danger, side: BorderSide(color: context.colors.danger.withValues(alpha: 0.5))),
                  onPressed: _busy ? null : () => _suspend(r),
                  icon: const Icon(Icons.pause_circle_outline),
                  label: Text(s.t('erSuspend')),
                ),
              ],
            ],
          ),
          bottomNavigationBar: r.isPending
              ? DecisionBar(
                  busy: _busy,
                  approveLabel: s.t('approve'),
                  onApprove: () => _decide(r, approve: true),
                  onReject: () => _decide(r, approve: false),
                )
              : null,
        );
      },
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({required this.ok, required this.text});
  final bool ok;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        color: ok ? null : context.colors.warningBg,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          Icon(ok ? Icons.check : Icons.warning_amber_rounded, size: 18, color: ok ? context.colors.success : context.colors.warning),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(fontSize: 13.5, color: ok ? context.colors.ink : context.colors.warningText))),
        ]),
      );
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: .5, color: context.colors.muted));
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: context.colors.muted)),
          const SizedBox(width: 12),
          Expanded(child: Text(value, textAlign: TextAlign.end, style: AppTheme.mono(size: 12.5, weight: FontWeight.w500))),
        ]),
      );
}
