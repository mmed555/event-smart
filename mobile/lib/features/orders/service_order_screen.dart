import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/service_order.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/review_widgets.dart';
import '../reviews/rating_widgets.dart';
import 'service_order_widgets.dart';

/// One service order. The vendor moves it forward (accept, start,
/// complete); the organizer follows it and may cancel before work starts.
class ServiceOrderScreen extends ConsumerStatefulWidget {
  const ServiceOrderScreen({super.key, required this.orderId, required this.asVendor});
  final String orderId;
  final bool asVendor;

  @override
  ConsumerState<ServiceOrderScreen> createState() => _ServiceOrderScreenState();
}

class _ServiceOrderScreenState extends ConsumerState<ServiceOrderScreen> {
  bool _busy = false;

  ({String id, bool asVendor}) get _key => (id: widget.orderId, asVendor: widget.asVendor);

  Future<void> _run(Future<ServiceOrder> Function() action) async {
    final s = context.s;
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(serviceOrderProvider(_key));
      ref.invalidate(widget.asVendor ? vendorOrdersProvider : organizerOrdersProvider);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('orderUpdated'))));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final reason = await showRejectSheet(context,
        title: context.tr('cancelOrderTitle'),
        reasonKeys: const ['reasonPlansChanged', 'reasonOtherVendor', 'reasonOther'],
        bodyKey: 'orderReasonBody',
        confirmKey: 'confirmReason');
    if (reason == null) return;
    await _run(() => ref.read(organizerRepositoryProvider).cancelServiceOrder(widget.orderId, reason: reason));
  }

  Future<void> _rateVendor(ServiceOrder o) async {
    final s = context.s;
    final posted = await showReviewSheet(
      context,
      title: s.t('rateVendorTitle', {'vendor': o.vendorName}),
      hint: s.t('rateVendorHint'),
      onSubmit: (rating, comment) =>
          ref.read(reviewRepositoryProvider).reviewServiceOrder(o.id, vendorId: o.vendorId, rating: rating, comment: comment),
    );
    if (!posted) return;
    ref.invalidate(serviceOrderProvider(_key));
    ref.invalidate(organizerOrdersProvider);
    ref.invalidate(vendorReviewsProvider(o.vendorId));
    ref.invalidate(marketplaceProvider);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('reviewThanks'))));
  }

  Future<void> _complete() async {
    final s = context.s;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('confirmComplete')),
        content: Text(s.t('confirmCompleteBody')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('back'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('markCompleted'))),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => ref.read(vendorRepositoryProvider).completeServiceOrder(widget.orderId));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final async = ref.watch(serviceOrderProvider(_key));
    return Scaffold(
      appBar: AppBar(
        title: async.maybeWhen(
          data: (o) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('serviceOrder'), style: TextStyle(fontSize: 12, color: context.colors.muted)),
            Text(o.code, style: AppTheme.mono(size: 16, weight: FontWeight.w700)),
          ]),
          orElse: () => Text(s.t('serviceOrder')),
        ),
        actions: [
          if (async.valueOrNull != null)
            Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: OrderStatusChip(async.value!.status)),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(serviceOrderProvider(_key))),
        data: (o) => RefreshIndicator(
          onRefresh: () => ref.refresh(serviceOrderProvider(_key).future),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o.eventTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _Field(label: s.t(widget.asVendor ? 'organizer' : 'vendorLabel'),
                        value: widget.asVendor ? o.organizerName : o.vendorName)),
                    Expanded(child: _Field(label: s.t('service'), value: o.service)),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: _Field(label: s.t('eventDate'), value: eventDate(o.eventDate, o.eventDate, s.locale.languageCode))),
                    Expanded(child: _Field(label: 'RFQ', value: o.rfqCode, mono: true)),
                  ]),
                ]),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _SectionLabel(s.t('orderProgress')),
                  const SizedBox(height: 10),
                  OrderTimeline(order: o),
                ]),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _SectionLabel(s.t('agreedItems')),
                  const SizedBox(height: 6),
                  for (final i in o.items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(children: [
                        Expanded(child: Text('${i.name} × ${i.quantity}', style: const TextStyle(fontSize: 13.5))),
                        Text(money(i.lineTotal), style: AppTheme.mono(size: 12.5, weight: FontWeight.w500)),
                      ]),
                    ),
                  const Divider(height: 18),
                  Row(children: [
                    Expanded(child: Text(s.t('orderTotal'), style: const TextStyle(fontWeight: FontWeight.w600))),
                    Text(money(o.total), style: AppTheme.mono(size: 15)),
                  ]),
                  Text(s.t('serverCalculated'), style: TextStyle(fontSize: 11.5, color: context.colors.muted)),
                  if (o.terms.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(o.terms, style: TextStyle(fontSize: 12.5, color: context.colors.body)),
                  ],
                ]),
              ),
              if (o.review != null) ...[
                const SizedBox(height: 12),
                ReviewSummaryCard(
                  title: s.t(widget.asVendor ? 'organizerReview' : 'yourReview'),
                  child: ReviewTile(review: o.review!),
                ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: async.valueOrNull == null ? null : _actions(async.value!),
    );
  }

  Widget? _actions(ServiceOrder o) {
    final s = context.s;
    final c = context.colors;
    final vendor = ref.read(vendorRepositoryProvider);
    final buttons = <Widget>[];
    final danger = OutlinedButton.styleFrom(foregroundColor: c.danger, side: BorderSide(color: c.danger.withValues(alpha: 0.5)));

    if (widget.asVendor) {
      if (o.status.vendorCanAccept) {
        buttons.add(Expanded(
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: c.successFill),
            onPressed: _busy ? null : () => _run(() => vendor.acceptServiceOrder(o.id)),
            child: Text(s.t('acceptOrder')),
          ),
        ));
      }
      if (o.status.vendorCanStart) {
        buttons.add(Expanded(
          child: FilledButton.icon(
            onPressed: _busy ? null : () => _run(() => vendor.startServiceOrder(o.id)),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(s.t('startWork')),
          ),
        ));
      }
      if (o.status.vendorCanComplete) {
        buttons.add(Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: c.successFill),
            onPressed: _busy ? null : _complete,
            icon: const Icon(Icons.task_alt),
            label: Text(s.t('markCompleted')),
          ),
        ));
      }
    } else if (o.status.organizerCanCancel) {
      buttons.add(Expanded(child: OutlinedButton(style: danger, onPressed: _busy ? null : _cancel, child: Text(s.t('cancelOrder')))));
    } else if (o.canReviewVendor) {
      buttons.add(Expanded(
        child: FilledButton.icon(
          key: const ValueKey('rate-vendor'),
          onPressed: _busy ? null : () => _rateVendor(o),
          icon: const Icon(Icons.star_rounded),
          label: Text(s.t('rateVendor')),
        ),
      ));
    }

    if (buttons.isEmpty) return null;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
        decoration: BoxDecoration(color: c.card, border: Border(top: BorderSide(color: c.border))),
        child: Row(children: [
          for (var i = 0; i < buttons.length; i++) ...[if (i > 0) const SizedBox(width: 10), buttons[i]],
        ]),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value, this.mono = false});
  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 11.5, color: context.colors.muted)),
        Text(value, style: mono ? AppTheme.mono(size: 13, weight: FontWeight.w500) : const TextStyle(fontWeight: FontWeight.w600)),
      ]);
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(),
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: context.colors.muted));
}
