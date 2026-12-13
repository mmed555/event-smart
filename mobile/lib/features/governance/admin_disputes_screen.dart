import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/governance.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

Tone toneForDispute(DisputeStatus s) => switch (s) {
      DisputeStatus.open => Tone.danger,
      DisputeStatus.inProgress => Tone.warning,
      DisputeStatus.resolved => Tone.success,
    };

Tone toneForPriority(DisputePriority p) => switch (p) {
      DisputePriority.critical || DisputePriority.high => Tone.danger,
      DisputePriority.medium => Tone.warning,
      DisputePriority.low => Tone.neutral,
    };

/// Super Admin: disputes between attendees, organizers and vendors, as on
/// the website ("Disputes & Complaints", AD09). Open, In Progress, Resolved.
class AdminDisputesScreen extends ConsumerWidget {
  const AdminDisputesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(adminDisputesProvider);
    return DefaultTabController(
      length: DisputeStatus.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t('disputes')),
          bottom: TabBar(tabs: [for (final st in DisputeStatus.values) Tab(text: s.t('ds_${st.name}'))]),
        ),
        body: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => MessageView.error(context, e, () => ref.invalidate(adminDisputesProvider)),
          data: (all) => TabBarView(children: [
            for (final status in DisputeStatus.values)
              RefreshIndicator(
                onRefresh: () => ref.refresh(adminDisputesProvider.future),
                child: () {
                  final items = all.where((d) => d.status == status).toList();
                  if (items.isEmpty) {
                    return ListView(children: [MessageView(icon: Icons.inbox_outlined, title: s.t('noDisputes'), body: '')]);
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(18),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => DisputeTile(dispute: items[i], onTap: () => context.push('/s/dispute/${items[i].id}')),
                  );
                }(),
              ),
          ]),
        ),
      ),
    );
  }
}

class DisputeTile extends StatelessWidget {
  const DisputeTile({super.key, required this.dispute, this.onTap});
  final Dispute dispute;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final d = dispute;
    final title = s.isArabic ? (d.titleAr ?? d.title) : d.title;
    return AppCard(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          StatusChip(s.t('ds_${d.status.name}'), tone: toneForDispute(d.status)),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          StatusChip(s.t('dt_${d.type.name}')),
          StatusChip(s.t('dp_${d.priority.name}'), tone: toneForPriority(d.priority)),
        ]),
        const SizedBox(height: 8),
        Text('${d.complainant.name} → ${d.respondent.name} · ${eventDate(d.createdAt, d.createdAt, s.locale.languageCode)}',
            style: TextStyle(fontSize: 12, color: c.muted)),
      ]),
    );
  }
}

/// One dispute: the case, both parties, the timeline, and the admin's
/// actions (mark in progress, resolve with a verdict).
class AdminDisputeScreen extends ConsumerStatefulWidget {
  const AdminDisputeScreen({super.key, required this.disputeId});
  final String disputeId;

  @override
  ConsumerState<AdminDisputeScreen> createState() => _AdminDisputeScreenState();
}

class _AdminDisputeScreenState extends ConsumerState<AdminDisputeScreen> {
  final _note = TextEditingController();
  bool _busy = false;
  bool _showError = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _move(DisputeStatus next) async {
    final s = context.s;
    if (next == DisputeStatus.resolved && _note.text.trim().isEmpty) return setState(() => _showError = true);
    setState(() {
      _busy = true;
      _showError = false;
    });
    try {
      await ref.read(adminRepositoryProvider).updateDispute(widget.disputeId, status: next, note: _note.text.trim());
      _note.clear();
      ref.invalidate(adminDisputesProvider);
      ref.invalidate(adminDisputeProvider(widget.disputeId));
      ref.invalidate(adminOverviewProvider);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('disputeUpdated'))));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _party(BuildContext context, String label, DisputeParty p) {
    final s = context.s;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 110, child: Text(label, style: TextStyle(fontSize: 12.5, color: context.colors.muted))),
        Expanded(
          child: Text('${p.name} (${s.t('role_${p.role.name}')})\n${p.email}', style: const TextStyle(fontSize: 13, height: 1.4)),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final async = ref.watch(adminDisputeProvider(widget.disputeId));
    return Scaffold(
      appBar: AppBar(title: Text(s.t('dispute'))),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(adminDisputeProvider(widget.disputeId))),
        data: (d) => ListView(
          padding: const EdgeInsets.all(18),
          children: [
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(s.isArabic ? (d.titleAr ?? d.title) : d.title,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  ),
                  StatusChip(s.t('ds_${d.status.name}'), tone: toneForDispute(d.status)),
                ]),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  StatusChip(d.id),
                  StatusChip(s.t('dt_${d.type.name}')),
                  StatusChip(s.t('dp_${d.priority.name}'), tone: toneForPriority(d.priority)),
                ]),
                _party(context, s.t('complainant'), d.complainant),
                _party(context, s.t('respondent'), d.respondent),
                const Divider(height: 22),
                Text(d.description, style: TextStyle(color: c.body, height: 1.5)),
              ]),
            ),
            const SizedBox(height: 16),
            Text(s.t('caseTimeline'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final e in d.timeline)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${e.author} · ${s.t('role_${e.role.name}')}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    Text(stamp(e.at, s.locale.languageCode), style: TextStyle(fontSize: 11.5, color: c.muted)),
                    const SizedBox(height: 6),
                    Text(e.message, style: TextStyle(color: c.body, height: 1.45)),
                  ]),
                ),
              ),
            if (d.resolutionNotes != null && !d.isOpen)
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('arbitrationNote'), style: TextStyle(fontWeight: FontWeight.w700, color: c.successText)),
                  const SizedBox(height: 6),
                  Text(d.resolutionNotes!, style: TextStyle(color: c.body, height: 1.5)),
                ]),
              ),
            if (d.isOpen) ...[
              const SizedBox(height: 8),
              Text(s.t('arbitrationNote'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('dispute-note'),
                controller: _note,
                minLines: 3,
                maxLines: 6,
                maxLength: 1000,
                decoration: InputDecoration(hintText: s.t('arbitrationHint'), errorText: _showError ? s.t('required') : null),
              ),
              if (d.status == DisputeStatus.open)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: OutlinedButton.icon(
                    key: const ValueKey('dispute-in-progress'),
                    onPressed: _busy ? null : () => _move(DisputeStatus.inProgress),
                    icon: const Icon(Icons.gavel_outlined),
                    label: Text(s.t('markInProgress')),
                  ),
                ),
              FilledButton.icon(
                key: const ValueKey('dispute-resolve'),
                onPressed: _busy ? null : () => _move(DisputeStatus.resolved),
                icon: const Icon(Icons.task_alt),
                label: Text(s.t('resolveDispute')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
