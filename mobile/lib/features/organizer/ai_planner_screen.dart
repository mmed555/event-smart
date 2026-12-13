import '../../core/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../models/organizer.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'rfq_management_screen.dart';

const _eventTypes = ['Tech Conference', 'Workshop', 'Music Festival', 'Corporate Gala'];

/// Organizer: the AI logistics planner (website `AiPlannerView`, FR O13-O14).
/// The organizer gives the event type, expected attendees, budget and city;
/// the AI service suggests the equipment and services with estimated costs;
/// the organizer ticks the lines to keep and turns them into an RFQ.
class AiPlannerScreen extends ConsumerStatefulWidget {
  const AiPlannerScreen({super.key});

  @override
  ConsumerState<AiPlannerScreen> createState() => _AiPlannerScreenState();
}

class _AiPlannerScreenState extends ConsumerState<AiPlannerScreen> {
  String _type = _eventTypes.first;
  final _attendees = TextEditingController(text: '500');
  final _budget = TextEditingController(text: '120000');
  String _city = 'Cairo';
  List<LogisticsItem> _items = const [];
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    // The website opens with a plan for its default parameters.
    WidgetsBinding.instance.addPostFrameCallback((_) => _generate());
  }

  @override
  void dispose() {
    _attendees.dispose();
    _budget.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final s = context.s;
    final attendees = int.tryParse(_attendees.text) ?? 0;
    if (attendees < 1) {
      showError(context, s.t('enterAttendees'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final plan = await ref.read(organizerRepositoryProvider).logisticsPlan(LogisticsRequest(
            eventType: _type,
            attendees: attendees,
            budget: int.tryParse(_budget.text) ?? 0,
            city: _city,
            language: s.locale.languageCode,
          ));
      if (mounted) setState(() => _items = plan);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final lang = s.locale.languageCode;
    final chosen = _items.where((i) => i.selected).toList();
    final min = chosen.fold<int>(0, (a, i) => a + i.costMin);
    final max = chosen.fold<int>(0, (a, i) => a + i.costMax);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('aiPlanner'))),
      bottomNavigationBar: chosen.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                child: AppButton(
                  key: const ValueKey('planner-to-rfq'),
                  label: s.t('convertToRfq', {'n': chosen.length}),
                  icon: Icons.send_outlined,
                  expand: true,
                  onPressed: () => showCreateRfqSheet(
                    context,
                    initialItems: [for (final i in chosen) i.toRfqItem()],
                    category: chosen.first.category,
                  ),
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          DecoratedBox(
            decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(AppRadii.lg)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                StatusChip(s.t('aiPlannerBadge'), tone: Tone.ai),
                const SizedBox(height: 10),
                Text(s.t('aiPlannerHeadline'), style: TextStyle(color: c.onHero, fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(s.t('aiPlannerIntro'), style: TextStyle(color: c.onHeroMuted, fontSize: 12.5, height: 1.5)),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('plannerParameters').toUpperCase(),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: c.muted)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const ValueKey('planner-type'),
                initialValue: _type,
                isExpanded: true,
                decoration: InputDecoration(labelText: s.t('eventType')),
                items: [for (final t in _eventTypes) DropdownMenuItem(value: t, child: Text(s.t('eventType_$t')))],
                onChanged: (v) => setState(() => _type = v ?? _type),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('planner-attendees'),
                controller: _attendees,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(labelText: s.t('expectedAttendees'), prefixIcon: const Icon(Icons.groups_outlined)),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('planner-budget'),
                controller: _budget,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(labelText: s.t('targetBudget'), prefixIcon: const Icon(Icons.payments_outlined)),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _city,
                isExpanded: true,
                decoration: InputDecoration(labelText: s.t('locationCity'), prefixIcon: const Icon(Icons.place_outlined)),
                items: [for (final x in cities) DropdownMenuItem(value: x, child: Text(cityLabel(x, lang)))],
                onChanged: (v) => setState(() => _city = v ?? _city),
              ),
              const SizedBox(height: 14),
              AppButton(
                key: const ValueKey('planner-generate'),
                label: s.t(_busy ? 'analyzing' : 'generatePlan'),
                icon: Icons.auto_awesome,
                variant: AppButtonVariant.ai,
                expand: true,
                loading: _busy,
                onPressed: _generate,
              ),
            ]),
          ),
          const SizedBox(height: 18),
          if (_error != null)
            MessageView.error(context, _error!, _generate)
          else if (_items.isNotEmpty) ...[
            Text(s.t('aiPackageTitle'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(s.t('aiPackageBody'), style: TextStyle(fontSize: 12.5, color: c.muted)),
            const SizedBox(height: 10),
            DecoratedBox(
              decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(AppRadii.md)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(children: [
                  Text(s.t('estTotal'), style: TextStyle(color: c.onHeroMuted, fontSize: 12.5)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('${money(min)} – ${money(max)}',
                        key: const ValueKey('planner-total'), style: AppTheme.mono(size: 13, color: c.onHeroSuccess), textAlign: TextAlign.end),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            for (final i in _items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _ItemCard(
                  item: i,
                  onToggle: () => setState(() => _items = [for (final x in _items) x.id == i.id ? x.copyWith(selected: !x.selected) : x]),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item, required this.onToggle});
  final LogisticsItem item;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return Opacity(
      opacity: item.selected ? 1 : 0.6,
      child: AppCard(
        key: ValueKey('plan-${item.id}'),
        onTap: onToggle,
        borderColor: item.selected ? c.primary : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                StatusChip(categoryLabel(item.category, s.locale.languageCode), tone: Tone.info),
                const SizedBox(height: 6),
                Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
            Checkbox(value: item.selected, onChanged: (_) => onToggle()),
          ]),
          if (item.specs.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(item.specs, style: TextStyle(fontSize: 12.5, color: c.body, height: 1.5)),
          ],
          const Divider(height: 20),
          Row(children: [
            Expanded(
              child: Text('${s.t('suggestedQty')}: ${item.quantity} ${item.unit}', style: TextStyle(fontSize: 12.5, color: c.muted)),
            ),
            Text('${money(item.costMin)} – ${money(item.costMax)}', style: AppTheme.mono(size: 12, color: c.successText)),
          ]),
        ]),
      ),
    );
  }
}
