import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/material.dart';
import '../../core/theme.dart';
import '../../models/platform.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

String _audienceKey(BroadcastAudience a) => switch (a) {
      BroadcastAudience.all => 'bcAll',
      BroadcastAudience.organizer => 'bcOrganizer',
      BroadcastAudience.vendor => 'bcVendor',
      BroadcastAudience.attendee => 'bcAttendee',
    };

String _priorityKey(BroadcastPriority p) => switch (p) {
      BroadcastPriority.normal => 'bcNormal',
      BroadcastPriority.urgent => 'bcUrgent',
      BroadcastPriority.critical => 'bcCritical',
    };

String _channelKey(BroadcastChannel c) => switch (c) {
      BroadcastChannel.inApp => 'bcInApp',
      BroadcastChannel.email => 'bcEmail',
      BroadcastChannel.push => 'bcPush',
    };

Tone _priorityTone(BroadcastPriority p) => switch (p) {
      BroadcastPriority.normal => Tone.neutral,
      BroadcastPriority.urgent => Tone.warning,
      BroadcastPriority.critical => Tone.danger,
    };

/// Super Admin: Broadcast Center (website AD11): compose a system
/// announcement for everyone or for one role, and the history of what was sent.
class BroadcastScreen extends ConsumerStatefulWidget {
  const BroadcastScreen({super.key});

  @override
  ConsumerState<BroadcastScreen> createState() => _BroadcastScreenState();
}

class _BroadcastScreenState extends ConsumerState<BroadcastScreen> {
  final _title = TextEditingController();
  final _titleAr = TextEditingController();
  final _body = TextEditingController();
  final _bodyAr = TextEditingController();
  BroadcastAudience _audience = BroadcastAudience.all;
  BroadcastPriority _priority = BroadcastPriority.normal;
  final Set<BroadcastChannel> _channels = {BroadcastChannel.inApp, BroadcastChannel.email};
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_title, _titleAr, _body, _bodyAr]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    final s = context.s;
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) {
      showError(context, s.t('required'));
      return;
    }
    if (_channels.isEmpty) {
      showError(context, s.t('bcNeedChannel'));
      return;
    }
    setState(() => _busy = true);
    try {
      final sent = await ref.read(adminRepositoryProvider).sendBroadcast(BroadcastDraft(
            title: _title.text,
            titleAr: _titleAr.text,
            body: _body.text,
            bodyAr: _bodyAr.text,
            audience: _audience,
            priority: _priority,
            channels: BroadcastChannel.values.where(_channels.contains).toList(),
          ));
      if (!mounted) return;
      for (final c in [_title, _titleAr, _body, _bodyAr]) {
        c.clear();
      }
      ref.invalidate(adminBroadcastsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.t('bcSent', {'n': NumberFormat.decimalPattern('en').format(sent.recipients)})), behavior: SnackBarBehavior.floating),
      );
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final n = NumberFormat.decimalPattern('en');
    final history = ref.watch(adminBroadcastsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('navBroadcast'))),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(adminBroadcastsProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 40),
          children: [
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Icon(Icons.campaign_outlined, color: c.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(s.t('bcCompose'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                ]),
                const SizedBox(height: 14),
                DropdownButtonFormField<BroadcastAudience>(
                  key: const ValueKey('broadcast-audience'),
                  initialValue: _audience,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('bcAudience')),
                  items: [for (final a in BroadcastAudience.values) DropdownMenuItem(value: a, child: Text(s.t(_audienceKey(a))))],
                  onChanged: (v) => setState(() => _audience = v ?? _audience),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 12),
                  child: Text(s.t('bcReach', {'n': n.format(broadcastReach(_audience))}),
                      key: const ValueKey('broadcast-reach'), style: AppTheme.mono(size: 12, color: c.muted)),
                ),
                DropdownButtonFormField<BroadcastPriority>(
                  key: const ValueKey('broadcast-priority'),
                  initialValue: _priority,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('bcPriority')),
                  items: [for (final p in BroadcastPriority.values) DropdownMenuItem(value: p, child: Text(s.t(_priorityKey(p))))],
                  onChanged: (v) => setState(() => _priority = v ?? _priority),
                ),
                const SizedBox(height: 14),
                Text(s.t('bcChannels'), style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final ch in BroadcastChannel.values)
                    FilterChip(
                      key: ValueKey('channel-${ch.name}'),
                      label: Text(s.t(_channelKey(ch))),
                      selected: _channels.contains(ch),
                      onSelected: (on) => setState(() => on ? _channels.add(ch) : _channels.remove(ch)),
                    ),
                ]),
                const SizedBox(height: 14),
                TextField(key: const ValueKey('broadcast-title'), controller: _title, decoration: InputDecoration(labelText: s.t('bcTitleEn'))),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey('broadcast-body'),
                  controller: _body,
                  minLines: 3,
                  maxLines: 6,
                  decoration: InputDecoration(labelText: s.t('bcBodyEn'), alignLabelWithHint: true),
                ),
                const SizedBox(height: 12),
                TextField(controller: _titleAr, decoration: InputDecoration(labelText: s.t('bcTitleAr'))),
                const SizedBox(height: 12),
                TextField(
                  controller: _bodyAr,
                  minLines: 3,
                  maxLines: 6,
                  decoration: InputDecoration(labelText: s.t('bcBodyAr'), alignLabelWithHint: true),
                ),
                const SizedBox(height: 16),
                AppButton(
                  key: const ValueKey('broadcast-send'),
                  label: s.t('bcSendNow'),
                  icon: Icons.send_outlined,
                  loading: _busy,
                  expand: true,
                  onPressed: _busy ? null : _send,
                ),
              ]),
            ),
            const SizedBox(height: 22),
            history.when(
              loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => MessageView.error(context, e, () => ref.invalidate(adminBroadcastsProvider)),
              data: (items) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(s.t('bcHistory'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                  StatusChip(s.t('bcSentCount', {'n': items.length})),
                ]),
                const SizedBox(height: 10),
                if (items.isEmpty) MessageView(icon: Icons.campaign_outlined, title: s.t('bcEmpty'), body: ''),
                for (final b in items)
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: _BroadcastCard(item: b)),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _BroadcastCard extends StatelessWidget {
  const _BroadcastCard({required this.item});
  final Broadcast item;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final arabic = s.isArabic;
    return AppCard(
      key: ValueKey('broadcast-${item.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          StatusChip(s.t(_priorityKey(item.priority)), tone: _priorityTone(item.priority)),
          StatusChip(s.t(_audienceKey(item.audience)), tone: Tone.info),
        ]),
        const SizedBox(height: 8),
        Text(item.titleFor(arabic), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(item.bodyFor(arabic), style: TextStyle(color: c.body, fontSize: 13, height: 1.4)),
        const SizedBox(height: 10),
        Wrap(spacing: 12, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(stamp(item.sentAt, s.locale.languageCode), style: AppTheme.mono(size: 11, color: c.muted)),
          Text(item.sentBy, style: TextStyle(fontSize: 12, color: c.muted)),
          Text(s.t('bcDelivered', {'n': NumberFormat.decimalPattern('en').format(item.recipients)}),
              style: AppTheme.mono(size: 11, color: c.successText)),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, children: [for (final ch in item.channels) StatusChip(s.t(_channelKey(ch)))]),
      ]),
    );
  }
}
