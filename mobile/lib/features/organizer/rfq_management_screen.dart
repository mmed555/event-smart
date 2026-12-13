import '../../core/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../models/checkin.dart';
import '../../models/vendor.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

Tone _toneForState(RfqState s) => switch (s) {
      RfqState.open => Tone.info,
      RfqState.quoted => Tone.warning,
      RfqState.awarded => Tone.success,
      RfqState.closed || RfqState.expired || RfqState.cancelled => Tone.neutral,
    };

/// Organizer: the RFQ tenders sent to vendors, with their items, budget,
/// deadline and how many quotations came back (website `RfqManagementView`,
/// FR O17-O18). Comparing and awarding happens in the quotations tab of
/// Vendors.
class RfqManagementScreen extends ConsumerWidget {
  const RfqManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(organizerRfqsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('rfqManagement')),
        actions: [
          IconButton(
            key: const ValueKey('new-rfq'),
            tooltip: s.t('newRfq'),
            icon: const Icon(Icons.add),
            onPressed: () => showCreateRfqSheet(context),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(organizerRfqsProvider)),
        data: (rfqs) => RefreshIndicator(
          onRefresh: () => ref.refresh(organizerRfqsProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Text(s.t('rfqManagementBody'), style: TextStyle(color: context.colors.muted, fontSize: 12.5)),
              const SizedBox(height: 12),
              if (rfqs.isEmpty)
                MessageView(
                  icon: Icons.business_center_outlined,
                  title: s.t('noActiveRfqs'),
                  body: s.t('noActiveRfqsBody'),
                  actionLabel: s.t('newRfq'),
                  onAction: () => showCreateRfqSheet(context),
                )
              else
                for (final r in rfqs) Padding(padding: const EdgeInsets.only(bottom: 12), child: _RfqCard(rfq: r)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RfqCard extends StatelessWidget {
  const _RfqCard({required this.rfq});
  final Rfq rfq;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final lang = s.locale.languageCode;
    final r = rfq;
    Widget metric(String label, String value, {Color? color}) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 11, color: c.muted)),
            const SizedBox(height: 2),
            Text(value, style: AppTheme.mono(size: 12.5, color: color ?? c.ink)),
          ]),
        );
    return AppCard(
      key: ValueKey('rfq-${r.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          StatusChip(r.code, tone: Tone.neutral),
          StatusChip(s.t('rfqState_${r.state.name}'), tone: _toneForState(r.state)),
          if (r.createdAt != null) Text(DateFormat('MMM d', lang).format(r.createdAt!), style: TextStyle(fontSize: 11.5, color: c.muted)),
        ]),
        const SizedBox(height: 10),
        Text(r.eventTitle, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        Text('${s.t('serviceCategory')}: ${categoryLabel(r.service, lang)}', style: TextStyle(fontSize: 12.5, color: c.muted)),
        if (r.items.isNotEmpty || r.requirements.isNotEmpty) ...[
          const SizedBox(height: 10),
          DecoratedBox(
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(AppRadii.md), border: Border.all(color: c.border)),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('requestedItems'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.muted)),
                const SizedBox(height: 6),
                if (r.items.isEmpty)
                  Text(r.requirements, style: TextStyle(fontSize: 12.5, color: c.body))
                else
                  for (final i in r.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 6, right: 8, left: 8),
                          child: DecoratedBox(
                              decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle), child: const SizedBox.square(dimension: 6)),
                        ),
                        Expanded(child: Text('${i.name} (${i.quantity}${i.unit.isEmpty ? '' : ' ${i.unit}'})', style: TextStyle(fontSize: 12.5, color: c.body))),
                      ]),
                    ),
              ]),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(children: [
          metric(s.t('rfqMaxBudget'), money(r.budget)),
          metric(s.t('deadline'), r.deadline == null ? '—' : DateFormat('MMM d, y', lang).format(r.deadline!)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          metric(s.t('invitedVendors'), s.t('vendorsCount', {'n': r.invitedVendorIds.length})),
          metric(s.t('quotesReceived'), s.t('quotesReady', {'n': r.quotationsCount}), color: c.successText),
        ]),
        const SizedBox(height: 12),
        AppButton(
          key: ValueKey('compare-${r.id}'),
          label: s.t('compareQuotations'),
          icon: Icons.compare_arrows,
          variant: AppButtonVariant.dark,
          size: AppButtonSize.sm,
          expand: true,
          onPressed: () => context.go('/o/vendors?tab=quotes'),
        ),
      ]),
    );
  }
}

/// "Create new RFQ": event, category, budget, deadline and line items. The
/// RFQ goes to the best AI-matched verified vendors of the category; the
/// server checks the vendors' KYC.
Future<void> showCreateRfqSheet(BuildContext context, {List<RfqItem> initialItems = const [], String? category}) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => CreateRfqSheet(initialItems: initialItems, category: category),
    );

/// How many matched vendors receive a new RFQ (the website invites three).
const _invitedVendors = 3;

class _ItemRow {
  _ItemRow({String name = '', int qty = 1, String unit = '', String specs = ''})
      : name = TextEditingController(text: name),
        qty = TextEditingController(text: '$qty'),
        unit = TextEditingController(text: unit),
        specs = TextEditingController(text: specs);
  final TextEditingController name, qty, unit, specs;

  void dispose() {
    for (final c in [name, qty, unit, specs]) {
      c.dispose();
    }
  }
}

class CreateRfqSheet extends ConsumerStatefulWidget {
  const CreateRfqSheet({super.key, this.initialItems = const [], this.category});
  final List<RfqItem> initialItems;
  final String? category;

  @override
  ConsumerState<CreateRfqSheet> createState() => _CreateRfqSheetState();
}

class _CreateRfqSheetState extends ConsumerState<CreateRfqSheet> {
  String? _eventId;
  late String _category = widget.category != null && serviceCategories.contains(widget.category) ? widget.category! : serviceCategories.first;
  final _budget = TextEditingController(text: '50000');
  DateTime _deadline = DateTime.now().add(const Duration(days: 14));
  late final List<_ItemRow> _items = widget.initialItems.isEmpty
      ? [_ItemRow()]
      : [for (final i in widget.initialItems) _ItemRow(name: i.name, qty: i.quantity, unit: i.unit, specs: i.specs)];
  bool _busy = false;
  bool _submitted = false;

  @override
  void dispose() {
    _budget.dispose();
    for (final i in _items) {
      i.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: _deadline, firstDate: now, lastDate: now.add(const Duration(days: 365)));
    if (picked != null) setState(() => _deadline = picked);
  }

  Future<void> _send() async {
    final s = context.s;
    setState(() => _submitted = true);
    final budget = int.tryParse(_budget.text) ?? 0;
    final items = [
      for (final i in _items)
        if (i.name.text.trim().isNotEmpty)
          RfqItem(name: i.name.text.trim(), quantity: int.tryParse(i.qty.text) ?? 1, unit: i.unit.text.trim(), specs: i.specs.text.trim()),
    ];
    if (_eventId == null || budget <= 0 || items.isEmpty) {
      showError(context, s.t('fillRfq'));
      return;
    }
    setState(() => _busy = true);
    try {
      final repo = ref.read(organizerRepositoryProvider);
      final vendors = await repo.marketplace(category: _category, eventId: _eventId);
      if (vendors.isEmpty) throw s.t('noVendorsForCategory');
      final rfq = await repo.sendRfq(
        vendorIds: [for (final v in vendors.take(_invitedVendors)) v.id],
        eventId: _eventId!,
        service: _category,
        budget: budget,
        requirements: items.map((i) => '${i.name} × ${i.quantity}${i.unit.isEmpty ? '' : ' ${i.unit}'}${i.specs.isEmpty ? '' : ' — ${i.specs}'}').join('\n'),
        deadline: _deadline,
        items: items,
      );
      ref.invalidate(organizerRfqsProvider);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(SnackBar(content: Text(s.t('rfqPublished', {'code': rfq.code}))));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final lang = s.locale.languageCode;
    final events = ref.watch(organizerEventsProvider).valueOrNull ?? const <OrganizerEvent>[];
    final open = events.where((e) => e.status != 'COMPLETED' && e.status != 'CANCELLED').toList();
    if (_eventId == null && open.isNotEmpty) _eventId = open.first.id;
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 0, 22, 22 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.t('createRfqTitle'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(s.t('createRfqBody'), style: TextStyle(fontSize: 12.5, color: context.colors.muted)),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            key: const ValueKey('rfq-event'),
            initialValue: _eventId,
            isExpanded: true,
            decoration: InputDecoration(labelText: s.t('targetEvent')),
            items: [for (final e in open) DropdownMenuItem(value: e.id, child: Text(e.title, overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() => _eventId = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: const ValueKey('rfq-category'),
            initialValue: _category,
            isExpanded: true,
            decoration: InputDecoration(labelText: s.t('serviceCategory')),
            items: [for (final c in serviceCategories) DropdownMenuItem(value: c, child: Text(categoryLabel(c, lang), overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() => _category = v ?? _category),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('rfq-budget'),
            controller: _budget,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(labelText: s.t('maxBudgetEgp')),
          ),
          const SizedBox(height: 12),
          AppButton(
            label: '${s.t('quotationDeadline')}: ${DateFormat('MMM d, y', lang).format(_deadline)}',
            icon: Icons.calendar_today_outlined,
            variant: AppButtonVariant.outline,
            expand: true,
            onPressed: _pickDeadline,
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: Text(s.t('requiredItems'), style: const TextStyle(fontWeight: FontWeight.w700))),
            AppButton(
              key: const ValueKey('rfq-add-item'),
              label: s.t('addLineItem'),
              icon: Icons.add,
              variant: AppButtonVariant.outline,
              size: AppButtonSize.sm,
              onPressed: () => setState(() => _items.add(_ItemRow())),
            ),
          ]),
          const SizedBox(height: 8),
          for (var i = 0; i < _items.length; i++)
            Padding(
              key: ObjectKey(_items[i]),
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                child: Column(children: [
                  Row(children: [
                    Expanded(
                      child: TextField(
                        key: ValueKey('rfq-item-name-$i'),
                        controller: _items[i].name,
                        decoration: InputDecoration(
                            labelText: s.t('itemName'), errorText: _submitted && i == 0 && _items[i].name.text.trim().isEmpty ? s.t('required') : null),
                      ),
                    ),
                    if (_items.length > 1)
                      IconButton(
                        tooltip: s.t('delete'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => setState(() => _items.removeAt(i).dispose()),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    SizedBox(
                      width: 84,
                      child: TextField(
                        controller: _items[i].qty,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: InputDecoration(labelText: s.t('qty')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: _items[i].unit, decoration: InputDecoration(labelText: s.t('unit')))),
                  ]),
                  const SizedBox(height: 8),
                  TextField(controller: _items[i].specs, decoration: InputDecoration(labelText: s.t('techSpecs'))),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          AppButton(
            key: const ValueKey('rfq-publish'),
            label: s.t('publishRfq'),
            icon: Icons.send_outlined,
            expand: true,
            loading: _busy,
            onPressed: _send,
          ),
        ]),
      ),
    );
  }
}
