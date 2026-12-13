import 'dart:ui' as ui;

import '../../core/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/links.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../models/service_order.dart';
import '../../models/vendor.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../orders/service_order_widgets.dart';
import 'rfq_inbox_screen.dart';
import 'vendor_home_screen.dart';

class RfqDetailScreen extends ConsumerWidget {
  const RfqDetailScreen({super.key, required this.rfqId});
  final String rfqId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(rfqProvider(rfqId));
    final kyc = ref.watch(vendorKycProvider).valueOrNull;

    return async.when(
      loading: () => Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(appBar: AppBar(), body: MessageView.error(context, e, () => ref.invalidate(rfqProvider(rfqId)))),
      data: (rfq) {
        final verified = kyc?.status == KycStatus.verified;
        return Scaffold(
          appBar: AppBar(
            title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('RFQ', style: TextStyle(fontSize: 11, color: context.colors.muted)),
              Text(rfq.code, style: AppTheme.mono(size: 15)),
            ]),
            actions: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 14),
                child: Center(child: StatusChip(s.t('rfq_${rfq.status.name}'), tone: toneForRfq(rfq.status))),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (rfq.matchScore != null) ...[
                    StatusChip(s.t('match', {'n': (rfq.matchScore! * 100).round()}), tone: Tone.ai),
                    const SizedBox(height: 8),
                  ],
                  Text(rfq.eventTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _Field(s.t('organizer'), rfq.organizerName)),
                    Expanded(child: _Field(s.t('service'), categoryLabel(rfq.service, s.locale.languageCode))),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: _Field(s.t('eventDate'), eventDate(rfq.eventDate, rfq.eventDate, s.locale.languageCode))),
                    Expanded(child: _Field(s.t('estBudget'), money(rfq.budget), mono: true)),
                  ]),
                  if ((rfq.city ?? '').isNotEmpty || rfq.expectedAttendees != null) ...[
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: _Field(s.t('venueAndCity'), rfq.city ?? '—')),
                      Expanded(
                        child: _Field(s.t('expectedAttendance'),
                            rfq.expectedAttendees == null ? '—' : s.t('peopleCount', {'n': NumberFormat.decimalPattern('en').format(rfq.expectedAttendees)}),
                            mono: true),
                      ),
                    ]),
                  ],
                  if (rfq.deadline != null) ...[
                    const SizedBox(height: 10),
                    _Field(s.t('deadlineOpen'), DateFormat.yMMMd(s.locale.languageCode).format(rfq.deadline!)),
                  ],
                ]),
              ),
              if (rfq.matchReasons.isNotEmpty) ...[
                const SizedBox(height: 12),
                AppCard(
                  key: const ValueKey('rfq-ai-factors'),
                  borderColor: context.colors.ai.withValues(alpha: 0.3),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(Icons.auto_awesome, size: 17, color: context.colors.ai),
                      const SizedBox(width: 6),
                      Expanded(child: Text(s.t('aiMatchFactors'), style: TextStyle(fontWeight: FontWeight.w700, color: context.colors.aiText))),
                    ]),
                    const SizedBox(height: 8),
                    for (final reason in rfq.matchReasons)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Icon(Icons.check_circle, size: 15, color: context.colors.success),
                          const SizedBox(width: 6),
                          Expanded(child: Text(reason, style: TextStyle(fontSize: 12.5, color: context.colors.body, height: 1.4))),
                        ]),
                      ),
                  ]),
                ),
              ],
              const SizedBox(height: 12),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('requiredScope'),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: .5, color: context.colors.muted)),
                  const SizedBox(height: 6),
                  Text(rfq.requirements, style: const TextStyle(height: 1.5)),
                  if (rfq.items.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(s.t('techRequirements'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    for (final i in rfq.items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Icon(Icons.check_circle_outline, size: 15, color: context.colors.primary),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text('${i.name} × ${i.quantity}${i.unit.isEmpty ? '' : ' ${i.unit}'}${i.specs.isEmpty ? '' : ' — ${i.specs}'}',
                                style: TextStyle(fontSize: 12.5, color: context.colors.body, height: 1.4)),
                          ),
                        ]),
                      ),
                  ],
                ]),
              ),
              const SizedBox(height: 12),
              AppCard(
                key: const ValueKey('rfq-organizer-contact'),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('organizerContact'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(rfq.organizerName, style: const TextStyle(fontWeight: FontWeight.w600)),
                  if ((rfq.organizerEmail ?? '').isNotEmpty) _ContactLink(icon: Icons.mail_outline, text: rfq.organizerEmail!),
                  if ((rfq.organizerPhone ?? '').isNotEmpty) _ContactLink(icon: Icons.phone_outlined, text: rfq.organizerPhone!, ltr: true),
                ]),
              ),
              const SizedBox(height: 12),
              if (rfq.status == RfqStatus.accepted)
                for (final o in (ref.watch(vendorOrdersProvider).valueOrNull ?? const <ServiceOrder>[]).where((o) => o.rfqId == rfq.id))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ServiceOrderTile(order: o, asVendor: true),
                  ),
              if (rfq.quote != null)
                _QuoteSummary(quote: rfq.quote!)
              else if (rfq.status == RfqStatus.newRequest && !verified && kyc != null)
                KycBanner(kyc: kyc, onTap: () => context.go('/v/kyc'))
              else if (rfq.status == RfqStatus.newRequest && verified)
                _QuoteForm(rfq: rfq),
            ],
          ),
        );
      },
    );
  }
}

/// An e-mail or phone number that opens the mail or phone app. The row can
/// shrink, so a long address cannot overflow a narrow phone.
class _ContactLink extends StatelessWidget {
  const _ContactLink({required this.icon, required this.text, this.ltr = false});
  final IconData icon;
  final String text;
  final bool ltr;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => openLink(context, text),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Icon(icon, size: 16, color: context.colors.link),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text,
                  overflow: TextOverflow.ellipsis,
                  textAlign: ltr ? TextAlign.left : null,
                  textDirection: ltr ? ui.TextDirection.ltr : null,
                  style: TextStyle(color: context.colors.link, fontWeight: FontWeight.w600, fontSize: 13)),
            ),
          ]),
        ),
      );
}

class _Field extends StatelessWidget {
  const _Field(this.label, this.value, {this.mono = false});
  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 11.5, color: context.colors.muted)),
        Text(value, style: mono ? AppTheme.mono(size: 13.5) : const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
      ]);
}

class _QuoteSummary extends StatelessWidget {
  const _QuoteSummary({required this.quote});
  final Quotation quote;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.t('yourQuote'), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        for (final i in quote.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Expanded(child: Text('${i.name} × ${i.quantity}')),
              Text(money(i.lineTotal), style: AppTheme.mono(size: 13)),
            ]),
          ),
        const Divider(height: 18),
        Row(children: [
          Expanded(child: Text(s.t('quoteTotal'), style: const TextStyle(fontWeight: FontWeight.w600))),
          Text(money(quote.total), style: AppTheme.mono(size: 15)),
        ]),
        const SizedBox(height: 6),
        Text('${s.t('validUntil')}: ${DateFormat.yMMMd(s.locale.languageCode).format(quote.validUntil)}',
            style: TextStyle(fontSize: 12, color: context.colors.muted)),
        if (quote.depositPercent != null || quote.durationDays != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              [
                if (quote.depositPercent != null) s.t('advancePct', {'n': quote.depositPercent!}),
                if (quote.durationDays != null) s.t('setupDays', {'n': quote.durationDays!}),
              ].join(' · '),
              style: TextStyle(fontSize: 12, color: context.colors.muted),
            ),
          ),
        if (quote.scope.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(quote.scope, style: TextStyle(fontSize: 13, color: context.colors.body)),
        ],
        if (quote.terms.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(quote.terms, style: TextStyle(fontSize: 13, color: context.colors.body)),
        ],
      ]),
    );
  }
}

class _ItemRow {
  _ItemRow([String name = '', String qty = '1', String price = ''])
      : name = TextEditingController(text: name),
        qty = TextEditingController(text: qty),
        price = TextEditingController(text: price);
  final TextEditingController name;
  final TextEditingController qty;
  final TextEditingController price;

  int get priceValue => int.tryParse(price.text.replaceAll(',', '')) ?? 0;
  int get qtyValue => int.tryParse(qty.text) ?? 0;

  void dispose() {
    name.dispose();
    qty.dispose();
    price.dispose();
  }
}

class _QuoteForm extends ConsumerStatefulWidget {
  const _QuoteForm({required this.rfq});
  final Rfq rfq;

  @override
  ConsumerState<_QuoteForm> createState() => _QuoteFormState();
}

class _QuoteFormState extends ConsumerState<_QuoteForm> {
  final List<_ItemRow> _items = [_ItemRow()];
  final _notes = TextEditingController();
  final _scope = TextEditingController();
  final _days = TextEditingController(text: '3');
  int _deposit = 40;
  bool _termsReady = false;
  DateTime _validUntil = DateTime.now().add(const Duration(days: 14));
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The website pre-fills the payment terms.
    if (!_termsReady) {
      _termsReady = true;
      _notes.text = context.s.t('defaultQuoteTerms');
    }
  }

  int get _total => _items.fold(0, (sum, i) => sum + i.priceValue * i.qtyValue);

  @override
  void dispose() {
    for (final i in _items) {
      i.dispose();
    }
    _notes.dispose();
    _scope.dispose();
    _days.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _validUntil,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 180)),
    );
    if (picked != null) setState(() => _validUntil = picked);
  }

  Future<void> _submit() async {
    final s = context.s;
    if (_scope.text.trim().isEmpty) {
      showError(context, s.t('required'));
      return;
    }
    final items = <QuoteItem>[];
    for (final row in _items) {
      final name = row.name.text.trim();
      if (name.isEmpty || row.priceValue <= 0 || row.qtyValue <= 0) {
        showError(context, s.t('fillItems'));
        return;
      }
      items.add(QuoteItem(name: name, quantity: row.qtyValue, unitPrice: row.priceValue));
    }
    setState(() => _busy = true);
    try {
      await ref.read(vendorRepositoryProvider).submitQuote(
            widget.rfq.id,
            items: items,
            validUntil: _validUntil,
            terms: _notes.text.trim(),
            scope: _scope.text.trim(),
            durationDays: int.tryParse(_days.text),
            depositPercent: _deposit,
          );
      ref.invalidate(rfqProvider(widget.rfq.id));
      ref.invalidate(rfqsProvider);
      ref.invalidate(vendorStatsProvider);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('quoteSent'))));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        key: const ValueKey('quote-scope'),
        controller: _scope,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(labelText: '${s.t('scopeSummary')} *', alignLabelWithHint: true),
      ),
      const SizedBox(height: 12),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(s.t('lineItems'), style: const TextStyle(fontWeight: FontWeight.w700))),
            StatusChip(s.t('kycVerifiedChip'), tone: Tone.success),
          ]),
          const SizedBox(height: 10),
          for (var i = 0; i < _items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Expanded(
                  flex: 5,
                  child: TextField(controller: _items[i].name, decoration: InputDecoration(labelText: s.t('item'), isDense: true)),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 56,
                  child: TextField(
                    controller: _items[i].qty,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(labelText: s.t('qty'), isDense: true),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _items[i].price,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(labelText: s.t('unitPriceEgp'), isDense: true),
                  ),
                ),
                if (_items.length > 1)
                  IconButton(
                    tooltip: s.t('cancel'),
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      final row = _items.removeAt(i);
                      setState(() {});
                      // Dispose after the row's text fields have left the tree.
                      WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
                    },
                  ),
              ]),
            ),
          TextButton(onPressed: () => setState(() => _items.add(_ItemRow())), child: Text(s.t('addItem'))),
          const Divider(),
          Row(children: [
            Expanded(child: Text(s.t('quoteTotal'), style: const TextStyle(fontWeight: FontWeight.w600))),
            Text(money(_total), style: AppTheme.mono(size: 15)),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      AppCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          leading: const Icon(Icons.event_available_outlined),
          title: Text(s.t('validUntil')),
          trailing: Text(DateFormat.yMMMd(s.locale.languageCode).format(_validUntil)),
          onTap: _pickDate,
        ),
      ),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<int>(
            key: const ValueKey('quote-deposit'),
            initialValue: _deposit,
            isExpanded: true,
            decoration: InputDecoration(labelText: s.t('depositRequired')),
            items: [for (final n in const [30, 40, 50]) DropdownMenuItem(value: n, child: Text(s.t('depositOption', {'n': n})))],
            onChanged: (v) => setState(() => _deposit = v ?? _deposit),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: TextField(
            key: const ValueKey('quote-days'),
            controller: _days,
            keyboardType: TextInputType.number,
            inputFormatters: digits,
            decoration: InputDecoration(labelText: s.t('setupTimeline')),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      TextField(
        key: const ValueKey('quote-terms'),
        controller: _notes,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(labelText: s.t('contractTerms'), alignLabelWithHint: true),
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: _busy
            ? SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: context.colors.onPrimary))
            : Text(s.t('submitQuote')),
      ),
    ]);
  }
}
