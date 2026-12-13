import 'dart:async';

import '../../core/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../models/checkin.dart';
import '../../models/vendor.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../orders/service_orders_screen.dart';
import '../reviews/rating_widgets.dart';
import '../reviews/vendor_reviews_screen.dart';
import '../vendor/rfq_inbox_screen.dart';

/// The service categories organizers filter by on the website.
final vendorCategories = serviceCategories;

/// Organizer's "Vendors" tab: the marketplace of verified execution
/// companies, the quotations received for the RFQs they sent, and the service
/// orders created from accepted quotes.
class VendorsScreen extends StatelessWidget {
  const VendorsScreen({super.key, this.initialTab = 0});

  /// 0 marketplace, 1 quotations, 2 orders (`/o/vendors?tab=quotes`).
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return DefaultTabController(
      length: 3,
      initialIndex: initialTab.clamp(0, 2),
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t('vendors')),
          bottom: TabBar(tabs: [Tab(text: s.t('marketplace')), Tab(text: s.t('quotations')), Tab(text: s.t('ordersTab'))]),
        ),
        body: const TabBarView(children: [_MarketplaceTab(), _QuotationsTab(), ServiceOrdersList(asVendor: false)]),
      ),
    );
  }
}

class _MarketplaceTab extends ConsumerStatefulWidget {
  const _MarketplaceTab();

  @override
  ConsumerState<_MarketplaceTab> createState() => _MarketplaceTabState();
}

class _MarketplaceTabState extends ConsumerState<_MarketplaceTab> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final selected = ref.watch(marketCategoryProvider);
    final vendors = ref.watch(marketplaceProvider);
    final event = ref.watch(matchEventProvider).valueOrNull;

    return Column(children: [
      Container(
        color: context.colors.card,
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
        child: Column(children: [
          TextField(
            textInputAction: TextInputAction.search,
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), () => ref.read(marketQueryProvider.notifier).state = v);
            },
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: s.t('searchVendors')),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 38,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final c in <String?>[null, ...vendorCategories])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text(c == null ? s.t('all') : categoryLabel(c, s.locale.languageCode)),
                    selected: selected == c,
                    onSelected: (_) => ref.read(marketCategoryProvider.notifier).state = c,
                  ),
                ),
            ]),
          ),
        ]),
      ),
      Expanded(
        child: vendors.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => MessageView.error(context, e, () => ref.invalidate(marketplaceProvider)),
          data: (items) => RefreshIndicator(
            onRefresh: () => ref.refresh(marketplaceProvider.future),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 80),
              children: [
                if (event != null) _MatchBanner(event: event),
                if (items.isEmpty) MessageView(icon: Icons.storefront_outlined, title: s.t('noVendors'), body: ''),
                for (final v in items)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: VendorListingCard(vendor: v, onSendRfq: () => showSendRfqSheet(context, ref, v)),
                  ),
              ],
            ),
          ),
        ),
      ),
    ]);
  }
}

class _MatchBanner extends StatelessWidget {
  const _MatchBanner({required this.event});
  final OrganizerEvent event;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: context.colors.aiSoft, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Icon(Icons.auto_awesome, color: context.colors.ai, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.tr('aiMatching'), style: TextStyle(fontWeight: FontWeight.w700, color: context.colors.aiText)),
              Text('${event.title} · ${event.capacity} pax', style: TextStyle(fontSize: 12.5, color: context.colors.aiText)),
            ]),
          ),
        ]),
      );
}

/// A vendor in the marketplace (also shown inside AI answers).
class VendorListingCard extends StatelessWidget {
  const VendorListingCard({super.key, required this.vendor, this.onSendRfq});
  final VendorListing vendor;
  final VoidCallback? onSendRfq;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: context.colors.aiFill, borderRadius: BorderRadius.circular(12)),
            child: Text(vendor.initials, style: TextStyle(color: context.colors.onPrimary, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(vendor.companyName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              Text(vendor.category, style: TextStyle(fontSize: 12.5, color: context.colors.muted)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (vendor.verified) StatusChip(s.t('verified'), tone: Tone.success),
                // Tap the rating to read the vendor's reviews.
                InkWell(
                  key: ValueKey('rating-${vendor.id}'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => showVendorReviewsSheet(context,
                      vendorName: vendor.companyName, body: VendorReviewsBody(vendorId: vendor.id)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.star, size: 14, color: context.colors.warning),
                      Text(' ${vendor.rating.toStringAsFixed(1)}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                      Text(' · ${s.t('seeReviews')}', style: TextStyle(fontSize: 12, color: context.colors.link)),
                    ]),
                  ),
                ),
                if (vendor.matchScore != null) StatusChip(s.t('match', {'n': (vendor.matchScore! * 100).round()}), tone: Tone.info),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final svc in vendor.services.take(3)) StatusChip(svc.name),
        ]),
        const Divider(height: 22),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('from'), style: TextStyle(fontSize: 11.5, color: context.colors.muted)),
              Text(money(vendor.fromPrice), style: AppTheme.mono(size: 15)),
            ]),
          ),
          if (onSendRfq != null)
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
              onPressed: onSendRfq,
              icon: const Icon(Icons.send_outlined, size: 18),
              label: Text(s.t('sendRfq')),
            ),
        ]),
      ]),
    );
  }
}

Future<void> showSendRfqSheet(BuildContext context, WidgetRef ref, VendorListing vendor) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SendRfqSheet(vendor: vendor),
    );

class _SendRfqSheet extends ConsumerStatefulWidget {
  const _SendRfqSheet({required this.vendor});
  final VendorListing vendor;

  @override
  ConsumerState<_SendRfqSheet> createState() => _SendRfqSheetState();
}

class _SendRfqSheetState extends ConsumerState<_SendRfqSheet> {
  String? _eventId;
  late String? _service = vendorCategories.contains(widget.vendor.category) ? widget.vendor.category : vendorCategories.first;
  final _budget = TextEditingController();
  final _requirements = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _budget.dispose();
    _requirements.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final s = context.s;
    final budget = int.tryParse(_budget.text) ?? 0;
    if (_eventId == null || _service == null || budget <= 0 || _requirements.text.trim().isEmpty) {
      showError(context, s.t('fillRfq'));
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(organizerRepositoryProvider).sendRfq(
            vendorIds: [widget.vendor.id],
            eventId: _eventId!,
            service: _service!,
            budget: budget,
            requirements: _requirements.text.trim(),
          );
      ref.invalidate(organizerRfqsProvider);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(SnackBar(content: Text(s.t('rfqSent', {'vendor': widget.vendor.companyName}))));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final events = ref.watch(organizerEventsProvider).valueOrNull ?? const <OrganizerEvent>[];
    final open = events.where((e) => e.status != 'COMPLETED' && e.status != 'CANCELLED').toList();
    if (_eventId == null && open.isNotEmpty) _eventId = open.first.id;

    return Padding(
      padding: EdgeInsets.fromLTRB(22, 0, 22, 22 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.t('rfqTo', {'vendor': widget.vendor.companyName}), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _eventId,
            isExpanded: true,
            decoration: InputDecoration(labelText: s.t('event')),
            items: [for (final e in open) DropdownMenuItem(value: e.id, child: Text(e.title, overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() => _eventId = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _service,
            isExpanded: true,
            decoration: InputDecoration(labelText: s.t('service')),
            items: [
              for (final c in vendorCategories)
                DropdownMenuItem(value: c, child: Text(categoryLabel(c, s.locale.languageCode), overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _service = v),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _budget,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(labelText: s.t('budgetEgp')),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _requirements,
            minLines: 3,
            maxLines: 5,
            decoration: InputDecoration(labelText: s.t('requirementsLabel'), alignLabelWithHint: true),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _send,
            child: _busy
                ? SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: context.colors.onPrimary))
                : Text(s.t('sendRfq')),
          ),
        ]),
      ),
    );
  }
}

class _QuotationsTab extends ConsumerWidget {
  const _QuotationsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(organizerRfqsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => MessageView.error(context, e, () => ref.invalidate(organizerRfqsProvider)),
      data: (all) => RefreshIndicator(
        onRefresh: () => ref.refresh(organizerRfqsProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 80),
          children: [
            if (all.isEmpty) MessageView(icon: Icons.request_quote_outlined, title: s.t('noQuotations'), body: s.t('noQuotationsBody')),
            // One RFQ per group, its competing quotations next to each other.
            for (final r in all) ...[
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r.eventTitle} · ${categoryLabel(r.service, s.locale.languageCode)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('${r.code} · ${s.t('estBudget')} ${money(r.budget)}',
                      style: AppTheme.mono(size: 11.5, weight: FontWeight.w500, color: context.colors.muted)),
                ]),
              ),
              if (r.quotations.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(child: Text(s.t('waitingQuote'), style: TextStyle(fontSize: 12.5, color: context.colors.muted))),
                ),
              for (final q in [...r.quotations]..sort((a, b) => a.total.compareTo(b.total)))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _QuotationCard(rfq: r, quote: q, isLowest: _lowest(r) == q.id),
                ),
            ],
          ],
        ),
      ),
    );
  }

  /// Id of the cheapest pending quotation, when there is something to compare.
  static String? _lowest(Rfq r) {
    final pending = r.quotations.where((q) => q.status == QuotationStatus.pending).toList();
    if (pending.length < 2) return null;
    pending.sort((a, b) => a.total.compareTo(b.total));
    return pending.first.id;
  }
}

class _QuotationCard extends ConsumerStatefulWidget {
  const _QuotationCard({required this.rfq, required this.quote, required this.isLowest});
  final Rfq rfq;
  final Quotation quote;
  final bool isLowest;

  @override
  ConsumerState<_QuotationCard> createState() => _QuotationCardState();
}

class _QuotationCardState extends ConsumerState<_QuotationCard> {
  bool _busy = false;

  Future<void> _accept() async {
    final s = context.s;
    setState(() => _busy = true);
    try {
      final order = await ref.read(organizerRepositoryProvider).selectQuotation(widget.rfq.id, widget.quote.id);
      ref.invalidate(organizerRfqsProvider);
      ref.invalidate(organizerOrdersProvider);
      if (!mounted) return;
      final router = GoRouter.of(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(s.t('orderCreated', {'code': order.code})),
        action: SnackBarAction(label: s.t('viewOrder'), onPressed: () => router.push('/o/order/${order.id}')),
      ));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final q = widget.quote;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(q.vendorName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15))),
          if (widget.isLowest) ...[StatusChip(s.t('lowest'), tone: Tone.success), const SizedBox(width: 6)],
          StatusChip(s.t('rfq_${q.offerStatus.name}'), tone: toneForRfq(q.offerStatus)),
        ]),
        if (q.matchScore != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: StatusChip(s.t('match', {'n': (q.matchScore! * 100).round()}), tone: Tone.info),
          ),
        const Divider(height: 18),
        for (final i in q.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [
              Expanded(child: Text('${i.name} × ${i.quantity}', style: const TextStyle(fontSize: 13))),
              Text(money(i.lineTotal), style: AppTheme.mono(size: 12.5, weight: FontWeight.w500)),
            ]),
          ),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: Text(s.t('quoteTotal'), style: const TextStyle(fontWeight: FontWeight.w600))),
          Text(money(q.total), style: AppTheme.mono(size: 15)),
        ]),
        if (q.terms.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(q.terms, style: TextStyle(fontSize: 12.5, color: context.colors.body)),
          ),
        if (q.status == QuotationStatus.pending && widget.rfq.canAward) ...[
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 40), backgroundColor: context.colors.successFill),
              onPressed: _busy ? null : _accept,
              child: Text(s.t('acceptQuote')),
            ),
          ),
        ],
      ]),
    );
  }
}
