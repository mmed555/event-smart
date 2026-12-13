import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../models/checkin.dart';
import '../../models/event_draft.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/review_widgets.dart';
import 'organizer_home_screen.dart';

/// "My Events" with the lifecycle actions from the Event State Diagram:
/// DRAFT -> submit -> PENDING_APPROVAL -> (admin) -> APPROVED -> publish -> PUBLISHED,
/// plus edit, cancel (PUBLISHED / ACTIVE, with a reason) and delete (never published).
class OrganizerEventsScreen extends ConsumerStatefulWidget {
  const OrganizerEventsScreen({super.key});

  @override
  ConsumerState<OrganizerEventsScreen> createState() => _OrganizerEventsScreenState();
}

class _OrganizerEventsScreenState extends ConsumerState<OrganizerEventsScreen> {
  String _query = '';
  String? _category;

  static const groups = <String, List<String>?>{
    'all': null,
    'liveTab': ['PUBLISHED', 'ACTIVE'],
    'reviewTab': ['PENDING_APPROVAL', 'APPROVED', 'REJECTED'],
    'draftsTab': ['DRAFT'],
    'closedTab': ['COMPLETED', 'CANCELLED'],
  };

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final async = ref.watch(organizerEventsProvider);
    final all = async.valueOrNull ?? const <OrganizerEvent>[];
    final q = _query.trim().toLowerCase();
    final categories = {for (final e in all) if (e.category != null && e.category!.isNotEmpty) e.category!}.toList()..sort();
    List<OrganizerEvent> inGroup(List<String>? statuses) =>
        [for (final e in all) if ((statuses == null || statuses.contains(e.status)) && (_category == null || e.category == _category) && (q.isEmpty || e.title.toLowerCase().contains(q) || e.city.toLowerCase().contains(q))) e];
    return DefaultTabController(
      length: groups.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t('myEvents')),
          actions: [
            IconButton(tooltip: s.t('createEvent'), icon: const Icon(Icons.add), onPressed: () => context.push('/o/create')),
          ],
          bottom: TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
            for (final entry in groups.entries)
              Tab(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(s.t(entry.key)),
                  const SizedBox(width: 6),
                  DecoratedBox(
                    decoration: BoxDecoration(color: c.neutralBg, borderRadius: BorderRadius.circular(AppRadii.sm)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      child: Text('${[for (final e in all) if (entry.value == null || entry.value!.contains(e.status)) e].length}',
                          style: AppTheme.mono(size: 10.5, color: c.body)),
                    ),
                  ),
                ]),
              ),
          ]),
        ),
        body: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => MessageView.error(context, e, () => ref.invalidate(organizerEventsProvider)),
          data: (_) => Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
              child: TextField(
                key: const ValueKey('events-search'),
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: s.t('searchMyEvents')),
              ),
            ),
            if (categories.isNotEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                child: Row(children: [
                  for (final c in <String?>[null, ...categories])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        key: ValueKey('events-cat-${c ?? 'all'}'),
                        label: Text(c == null ? s.t('allCategories') : categoryLabel(c, s.locale.languageCode)),
                        selected: _category == c,
                        onSelected: (_) => setState(() => _category = c),
                      ),
                    ),
                ]),
              ),
            Expanded(
              child: TabBarView(children: [
                for (final statuses in groups.values)
                  RefreshIndicator(
                    onRefresh: () => ref.refresh(organizerEventsProvider.future),
                    child: ListView(
                      padding: const EdgeInsets.all(18),
                      children: [
                        if (inGroup(statuses).isEmpty)
                          MessageView(icon: Icons.event_note_outlined, title: s.t('noEventsMatch'), body: s.t('noEventsMatchBody')),
                        for (final e in inGroup(statuses)) Padding(padding: const EdgeInsets.only(bottom: 10), child: OrganizerEventCard(event: e)),
                      ],
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class OrganizerEventCard extends ConsumerStatefulWidget {
  const OrganizerEventCard({super.key, required this.event});
  final OrganizerEvent event;

  @override
  ConsumerState<OrganizerEventCard> createState() => _OrganizerEventCardState();
}

class _OrganizerEventCardState extends ConsumerState<OrganizerEventCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String doneKey) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(organizerEventsProvider);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr(doneKey))));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// `POST /events/:id/cancel` with a reason.
  Future<void> _cancel(OrganizerEvent e) async {
    final reason = await showRejectSheet(
      context,
      title: context.tr('cancelEventTitle'),
      reasonKeys: const ['reasonLowSales', 'reasonVenueIssue', 'reasonEmergency', 'reasonOther'],
      bodyKey: 'cancelEventBody',
      confirmKey: 'cancelEvent',
    );
    if (reason == null) return;
    await _run(() => ref.read(organizerRepositoryProvider).cancelEvent(e.id, reason: reason), 'eventCancelledMsg');
    ref.invalidate(organizerOrdersProvider);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final e = widget.event;
    final repo = ref.read(organizerRepositoryProvider);
    final canEdit = editLevelFor(e.status) != EventEditLevel.none;
    final canCancel = canCancelEvent(e.status);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(e.title, style: const TextStyle(fontWeight: FontWeight.w600))),
          StatusChip(s.t('status_${e.status}'), tone: OrganizerHomeScreen.toneFor(e.status)),
          if (canEdit || canCancel)
            PopupMenuButton<String>(
              key: ValueKey('event-menu-${e.id}'),
              tooltip: s.t('more'),
              enabled: !_busy,
              padding: EdgeInsets.zero,
              onSelected: (v) => v == 'cancel' ? _cancel(e) : context.push('/o/event/${e.id}/edit', extra: e),
              itemBuilder: (_) => [
                if (canEdit)
                  PopupMenuItem(value: 'edit', child: ListTile(leading: const Icon(Icons.edit_outlined), title: Text(s.t('editEvent')))),
                if (canCancel)
                  PopupMenuItem(
                    key: ValueKey('cancel-event-${e.id}'),
                    value: 'cancel',
                    child: ListTile(
                      leading: Icon(Icons.event_busy_outlined, color: context.colors.danger),
                      title: Text(s.t('cancelEvent'), style: TextStyle(color: context.colors.danger)),
                    ),
                  ),
              ],
            ),
        ]),
        Text('${eventDate(e.startsAt, e.startsAt, s.locale.languageCode)} · ${e.city}',
            style: TextStyle(fontSize: 12, color: context.colors.muted)),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: e.capacity == 0 ? 0 : e.sold / e.capacity,
          minHeight: 4,
          borderRadius: BorderRadius.circular(2),
          backgroundColor: context.colors.border,
        ),
        const SizedBox(height: 4),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Text('${e.sold}/${e.capacity}', style: AppTheme.mono(size: 11, color: context.colors.muted)),
        ),
        if (e.status == 'PENDING_APPROVAL')
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(s.t('underAdminReview'), style: TextStyle(fontSize: 12, color: context.colors.warningText)),
          ),
        if ((e.status == 'CANCELLED' || e.status == 'REJECTED') && (e.statusReason ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(s.t(e.status == 'CANCELLED' ? 'cancelledBecause' : 'rejectedBecause', {'reason': e.statusReason!}),
                style: TextStyle(fontSize: 12, color: context.colors.dangerText)),
          ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: [
          OutlinedButton.icon(
            key: ValueKey('manage-${e.id}'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
            onPressed: () => context.push('/o/command?event=${e.id}'),
            icon: const Icon(Icons.tune, size: 18),
            label: Text(s.t('manageEvent')),
          ),
        if (e.status == 'DRAFT' || e.status == 'REJECTED' || e.status == 'APPROVED' || e.canScan)
          _busy
                ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                : switch (e.status) {
                    'DRAFT' || 'REJECTED' => OutlinedButton(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                        onPressed: () => _run(() => repo.submitForApproval(e.id), 'submittedMsg'),
                        child: Text(s.t('submitForApproval')),
                      ),
                    'APPROVED' => FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                        onPressed: () => _run(() => repo.publish(e.id), 'publishedMsg'),
                        child: Text(s.t('publish')),
                      ),
                    _ => FilledButton.icon(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                        onPressed: () => context.push('/o/scan/${e.id}'),
                        icon: const Icon(Icons.qr_code_scanner, size: 18),
                        label: Text(s.t('openScanner')),
                      ),
                  },
        ]),
      ]),
    );
  }
}
