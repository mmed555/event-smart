import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../core/links.dart';
import '../../core/material.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import 'help_content.dart';

const supportEmail = 'support@smart-event.eg';
const supportWhatsapp = '+20 100 234 5678';
const supportHotline = '19876';

/// S06 on the website: searchable FAQ by category, then the support contacts.
/// Open to everyone, signed in or not.
class HelpCenterScreen extends ConsumerStatefulWidget {
  const HelpCenterScreen({super.key});

  @override
  ConsumerState<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends ConsumerState<HelpCenterScreen> {
  final _search = TextEditingController();
  FaqCategory? _category;
  String? _open = faqs.first.id;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _categoryLabel(FaqCategory? c, S s) => switch (c) {
        null => s.t('faqAll'),
        FaqCategory.attendee => s.t('faqAttendee'),
        FaqCategory.organizer => s.t('faqOrganizer'),
        FaqCategory.vendor => s.t('faqVendor'),
        FaqCategory.security => s.t('faqSecurity'),
      };

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final ar = s.isArabic;
    final q = _search.text.trim().toLowerCase();
    final shown = [
      for (final f in faqs)
        if ((_category == null || f.category == _category) &&
            (q.isEmpty || '${f.question} ${f.questionAr} ${f.answer} ${f.answerAr}'.toLowerCase().contains(q)))
          f
    ];
    return Scaffold(
      backgroundColor: c.surface,
      appBar: AppBar(title: Text(s.t('helpCenter'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Center(child: StatusChip(s.t('helpBadge'), tone: Tone.info)),
          const SizedBox(height: 10),
          Text(s.t('helpTitle'), textAlign: TextAlign.center, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w900, color: c.ink)),
          const SizedBox(height: 8),
          Text(s.t('helpBody'), textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: c.muted, height: 1.5)),
          const SizedBox(height: 16),
          TextField(
            key: const Key('help-search'),
            controller: _search,
            decoration: InputDecoration(hintText: s.t('helpSearch'), prefixIcon: const Icon(Icons.search)),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final cat in [null, ...FaqCategory.values])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    key: Key('faq-cat-${cat?.name ?? 'all'}'),
                    label: Text(_categoryLabel(cat, s)),
                    selected: _category == cat,
                    onSelected: (_) => setState(() => _category = cat),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(children: [
                Icon(Icons.search_off, size: 36, color: c.muted),
                const SizedBox(height: 8),
                Text(s.t('faqNone'), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(s.t('faqNoneBody'), textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: c.muted)),
              ]),
            ),
          for (final f in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                padding: EdgeInsets.zero,
                child: Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    key: PageStorageKey('${f.id}-${_open == f.id}'),
                    initiallyExpanded: _open == f.id,
                    onExpansionChanged: (v) => _open = v ? f.id : (_open == f.id ? null : _open),
                    title: Text(ar ? f.questionAr : f.question, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [Text(ar ? f.answerAr : f.answer, style: text.bodySmall?.copyWith(color: c.body, height: 1.6))],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(s.t('stillNeedHelp'), textAlign: TextAlign.center, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          _Contact(
              key: const Key('contact-email'),
              icon: Icons.mail_outline,
              title: s.t('emailSupport'),
              detail: supportEmail,
              action: s.t('sendEmail'),
              target: supportEmail),
          _Contact(
              key: const Key('contact-whatsapp'),
              icon: Icons.chat_outlined,
              title: s.t('whatsappDesk'),
              detail: supportWhatsapp,
              action: s.t('chatNow'),
              target: 'https://wa.me/201002345678'),
          _Contact(
              key: const Key('contact-hotline'),
              icon: Icons.phone_outlined,
              title: s.t('hotline'),
              detail: supportHotline,
              action: s.t('callNow'),
              target: supportHotline),
        ],
      ),
    );
  }
}

class _Contact extends StatelessWidget {
  const _Contact({super.key, required this.icon, required this.title, required this.detail, required this.action, required this.target});
  final IconData icon;
  final String title;
  final String detail;
  final String action;
  final String target;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(AppRadii.md)),
            child: Icon(icon, color: c.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text(detail, textDirection: TextDirection.ltr, style: text.bodySmall?.copyWith(color: c.muted)),
            ]),
          ),
          AppButton(label: action, size: AppButtonSize.sm, variant: AppButtonVariant.outline, onPressed: () => openLink(context, target)),
        ]),
      ),
    );
  }
}
