import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../core/material.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import 'legal_content.dart';

/// S10 on the website: Terms of Service and Privacy Policy with a table of
/// contents. Open to everyone, signed in or not. [privacy] picks the tab.
class TermsPrivacyScreen extends ConsumerStatefulWidget {
  const TermsPrivacyScreen({super.key, this.privacy = false});
  final bool privacy;

  @override
  ConsumerState<TermsPrivacyScreen> createState() => _TermsPrivacyScreenState();
}

class _TermsPrivacyScreenState extends ConsumerState<TermsPrivacyScreen> {
  late bool _privacy = widget.privacy;
  final _keys = <String, GlobalKey>{};

  void _jump(String id) {
    final ctx = _keys[id]?.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 250), alignment: 0.05);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final ar = s.isArabic;
    final sections = _privacy ? privacySections : termsSections;
    return Scaffold(
      backgroundColor: c.surface,
      appBar: AppBar(title: Text(s.t('termsPrivacy'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Center(child: StatusChip(s.t('termsPrivacy'), tone: Tone.info)),
          const SizedBox(height: 10),
          Text(s.t('legalTitle'), textAlign: TextAlign.center, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w900, color: c.ink)),
          const SizedBox(height: 6),
          Text(s.t('legalUpdatedLine', {'date': ar ? legalUpdatedAr : legalUpdated}),
              textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: c.muted, height: 1.5)),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            key: const Key('legal-tabs'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, label: Text(s.t('termsTab'), style: text.labelLarge)),
              ButtonSegment(value: true, label: Text(s.t('privacyTab'), style: text.labelLarge)),
            ],
            selected: {_privacy},
            onSelectionChanged: (v) => setState(() => _privacy = v.first),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('legalToc'), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              for (final sec in sections)
                InkWell(
                  key: Key('toc-${sec.id}'),
                  onTap: () => _jump(sec.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text('${sec.number}. ${ar ? sec.tocTitleAr : sec.tocTitle}',
                        style: text.bodyMedium?.copyWith(color: c.link, fontWeight: FontWeight.w600)),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(AppRadii.lg)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.balance, size: 18, color: c.primary),
                const SizedBox(width: 6),
                Text(s.t('legalCompliance'), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800, color: c.primary)),
              ]),
              const SizedBox(height: 4),
              Text(s.t('legalNote'), style: text.bodySmall?.copyWith(color: c.body, height: 1.5)),
            ]),
          ),
          const SizedBox(height: 16),
          for (final sec in sections)
            Padding(
              key: _keys.putIfAbsent(sec.id, GlobalKey.new),
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${sec.number}. ${ar ? sec.titleAr : sec.title}', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: c.ink)),
                const SizedBox(height: 8),
                Text(ar ? sec.bodyAr : sec.body, style: text.bodyMedium?.copyWith(color: c.body, height: 1.7)),
              ]),
            ),
        ],
      ),
    );
  }
}
