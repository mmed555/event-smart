import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/ai.dart';
import '../../models/user.dart';
import '../../state/providers.dart';
import '../organizer/vendors_screen.dart';
import 'event_tile.dart';

/// One assistant for every role. The screen is the same; what changes is the
/// greeting, the suggested questions and what the server answers with
/// (the server reads the role from the JWT):
///   attendee   -> finds events by filling five search slots
///   organizer  -> suggests vendors, ticket prices, descriptions, gate help
///   vendor     -> RFQ summary, price guidance, KYC status
///   super admin-> approval and KYC queues
/// The AI only suggests — every action still goes through the normal,
/// server-validated flow.
class AiAssistantScreen extends ConsumerStatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  ConsumerState<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends ConsumerState<AiAssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  static const _suggestions = <UserRole, (List<String>, List<String>)>{
    UserRole.attendee: (
      ['Find AI workshops in Giza', 'Tech conferences in Cairo under 500', 'Startup events in Alexandria'],
      ['ورش ذكاء اصطناعي في الجيزة', 'مؤتمرات تقنية في القاهرة تحت 500', 'فعاليات ريادة أعمال في الإسكندرية'],
    ),
    UserRole.organizer: (
      ['Suggest sound vendors for my event', 'What ticket prices should I set?', 'Write an event description'],
      ['اقترح مورّدي صوت لفعاليتي', 'ما أسعار التذاكر المناسبة؟', 'اكتب وصفًا للفعالية'],
    ),
    UserRole.vendor: (
      ['Summarize my new RFQs', 'Suggest a price for my quote', 'What is my KYC status?'],
      ['لخّص طلباتي الجديدة', 'اقترح سعرًا لعرضي', 'ما حالة توثيق شركتي؟'],
    ),
    UserRole.superAdmin: (
      ['What needs my attention today?', 'Which events are waiting for approval?', 'Which vendors are waiting for KYC?'],
      ['ما الذي يحتاج انتباهي اليوم؟', 'أي الفعاليات تنتظر الموافقة؟', 'أي المورّدين ينتظرون التوثيق؟'],
    ),
  };

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    _input.clear();
    await ref.read(aiChatProvider.notifier).send(text);
    if (_scroll.hasClients) {
      _scroll.animateTo(_scroll.position.maxScrollExtent + 600, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final chat = ref.watch(aiChatProvider);
    final user = ref.watch(authControllerProvider).user;
    final role = user?.role ?? UserRole.attendee;
    final (en, ar) = _suggestions[role]!;

    return Scaffold(
      appBar: AppBar(title: Text(s.t('aiTitle'))),
      body: Column(children: [
        _Header(
          role: role,
          onClear: () {
            ref.invalidate(aiRepositoryProvider);
            ref.read(aiChatProvider.notifier).reset();
          },
        ),
        // The search slots belong to event discovery only.
        if (role == UserRole.attendee && chat.slots.isNotEmpty)
          _SlotsPanel(slots: chat.slots, onRemove: ref.read(aiChatProvider.notifier).removeSlot),
        _QuickPrompts(prompts: s.isArabic ? ar : en, onPick: _send),
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.all(16),
            children: [
              _Bubble(message: ChatMessage(fromUser: false, text: s.t('aiWelcome_${role.name}', {'name': user?.firstName ?? ''}))),
              for (final m in chat.messages) _Bubble(message: m),
              if (chat.sending)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(key: const ValueKey('ai-thinking'), children: [
                    SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: context.colors.ai)),
                    const SizedBox(width: 10),
                    Flexible(child: Text(s.t('aiThinking'), style: TextStyle(fontSize: 12.5, color: context.colors.muted))),
                  ]),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _send,
                  decoration: InputDecoration(hintText: s.t('aiInput')),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: s.t('send'),
                onPressed: chat.sending ? null : () => _send(_input.text),
                icon: const Icon(Icons.send),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// The website's "Active filters": one removable chip per extracted slot.
class _SlotsPanel extends StatelessWidget {
  const _SlotsPanel({required this.slots, required this.onRemove});
  final Map<String, String> slots;
  final void Function(String key) onRemove;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return Container(
      key: const ValueKey('ai-slots'),
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.aiSoft, borderRadius: BorderRadius.circular(AppRadii.lg), border: Border.all(color: c.aiBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.t('activeFilters'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.aiText)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final key in aiSlotKeys)
            if (slots.containsKey(key))
              InputChip(
                key: ValueKey('slot-$key'),
                visualDensity: VisualDensity.compact,
                backgroundColor: c.card,
                side: BorderSide(color: c.ai),
                deleteIconColor: c.ai,
                deleteButtonTooltipMessage: s.t('removeFilter'),
                label: Text('${s.t('slot_$key')}: ${slots[key]}', style: TextStyle(fontSize: 12, color: c.ink)),
                onDeleted: () => onRemove(key),
              ),
        ]),
      ]),
    );
  }
}

/// The website's indigo header card with the clear-chat button.
class _Header extends StatelessWidget {
  const _Header({required this.role, required this.onClear});
  final UserRole role;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final attendee = role == UserRole.attendee;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.aiFill, borderRadius: BorderRadius.circular(AppRadii.xl)),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: c.onPrimary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadii.md)),
          child: Icon(Icons.auto_awesome, color: c.onHeroWarning),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(attendee ? s.t('aiEventAssistant') : s.t('aiTitle'), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w900, color: c.onPrimary)),
            const SizedBox(height: 2),
            Text(s.t(attendee ? 'aiSubAttendee' : 'aiSubOther'), maxLines: 3, overflow: TextOverflow.ellipsis, style: text.bodySmall?.copyWith(color: c.onPrimary.withValues(alpha: 0.8), height: 1.4)),
          ]),
        ),
        const SizedBox(width: 6),
        IconButton(
          key: const ValueKey('ai-clear'),
          tooltip: s.t('clearChat'),
          icon: Icon(Icons.delete_sweep_outlined, color: c.onPrimary),
          onPressed: onClear,
        ),
      ]),
    );
  }
}

/// "Quick suggested prompts": one tap sends the question.
class _QuickPrompts extends StatelessWidget {
  const _QuickPrompts({required this.prompts, required this.onPick});
  final List<String> prompts;
  final void Function(String text) onPick;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(s.t('quickPrompts'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.muted)),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: prompts.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => ActionChip(
              key: ValueKey('prompt-$i'),
              avatar: Icon(Icons.auto_awesome, size: 14, color: c.ai),
              label: Text(prompts[i]),
              onPressed: () => onPick(prompts[i]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Bubble extends ConsumerWidget {
  const _Bubble({required this.message});
  final ChatMessage message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = message.fromUser;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 300),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: mine ? context.colors.aiFill : context.colors.card,
              borderRadius: BorderRadius.circular(16),
              border: mine ? null : Border.all(color: context.colors.border),
            ),
            child: Text(message.text, style: TextStyle(color: mine ? context.colors.onPrimary : context.colors.ink, height: 1.45)),
          ),
          if (message.events.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 2),
              child: Text(context.tr('suggestedEvents'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: context.colors.aiText)),
            ),
          for (final e in message.events) Padding(padding: const EdgeInsets.only(top: 8), child: EventTile(event: e)),
          for (final v in message.vendors)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: VendorListingCard(vendor: v, onSendRfq: () => showSendRfqSheet(context, ref, v)),
            ),
        ],
      ),
    );
  }
}
