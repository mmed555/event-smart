import '../../core/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/checkin.dart';
import '../../models/event_draft.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/review_widgets.dart';
import 'bookings_screen.dart';
import 'organizer_home_screen.dart';

/// The sections of the website's "Event Command Hub".
enum _Section { overview, tiers, agenda, speakers, sponsors, bookings }

/// Organizer: one event's command center (website `EventCommandCenterView`,
/// FR O06-O10): numbers, ticket tiers, agenda, speakers, sponsors and the
/// attendee list. [eventId] comes from `/o/command?event=<id>`; without it
/// the organizer's next event opens, and "Switch event" changes it.
///
/// What may change depends on the event's status ([editLevelFor]); the
/// server enforces the same rules.
class CommandCenterScreen extends ConsumerStatefulWidget {
  const CommandCenterScreen({super.key, this.eventId});
  final String? eventId;

  @override
  ConsumerState<CommandCenterScreen> createState() => _CommandCenterScreenState();
}

class _CommandCenterScreenState extends ConsumerState<CommandCenterScreen> {
  late String? _eventId = widget.eventId;
  _Section _section = _Section.overview;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final events = ref.watch(organizerEventsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('commandCenter'))),
      body: events.when(
        // Saving a change reloads the list; keep the screen while it does.
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(organizerEventsProvider)),
        data: (all) {
          if (all.isEmpty) {
            return MessageView(
              icon: Icons.event_note_outlined,
              title: s.t('noEventSelected'),
              body: s.t('noEventSelectedBody'),
              actionLabel: s.t('createEvent'),
              onAction: () => context.push('/o/create'),
            );
          }
          final event = all.where((e) => e.id == _eventId).firstOrNull ??
              (all.where((e) => e.status != 'COMPLETED' && e.status != 'CANCELLED').toList()..sort((a, b) => a.startsAt.compareTo(b.startsAt)))
                  .firstOrNull ??
              all.first;
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(organizerDraftProvider(event.id));
              ref.invalidate(organizerAttendeesProvider(event.id));
              ref.invalidate(organizerEventsProvider);
              await ref.read(organizerEventsProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                _Hero(event: event, onSwitch: () => _switchEvent(all, event)),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final sec in _Section.values)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          key: ValueKey('command-${sec.name}'),
                          label: Text(s.t('command_${sec.name}')),
                          selected: _section == sec,
                          onSelected: (_) => setState(() => _section = sec),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 14),
                switch (_section) {
                  _Section.overview => _Overview(event: event),
                  _Section.bookings => _Bookings(event: event),
                  _ => _Editable(event: event, section: _section),
                },
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _switchEvent(List<OrganizerEvent> all, OrganizerEvent current) async {
    final s = context.s;
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(s.t('switchEvent'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            for (final e in all)
              ListTile(
                key: ValueKey('switch-${e.id}'),
                selected: e.id == current.id,
                title: Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(eventDate(e.startsAt, e.startsAt, s.locale.languageCode)),
                trailing: StatusChip(s.t('status_${e.status}'), tone: OrganizerHomeScreen.toneFor(e.status)),
                onTap: () => Navigator.pop(context, e.id),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _eventId = picked);
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.event, required this.onSwitch});
  final OrganizerEvent event;
  final VoidCallback onSwitch;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(AppRadii.lg)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            StatusChip(s.t('commandCenter'), tone: Tone.info),
            Text('ID #${event.id}', style: AppTheme.mono(size: 11, color: c.onHeroMuted)),
            StatusChip(s.t('status_${event.status}'), tone: OrganizerHomeScreen.toneFor(event.status)),
          ]),
          const SizedBox(height: 12),
          Text(event.title, style: TextStyle(color: c.onHero, fontSize: 21, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text('${event.city} · ${eventDate(event.startsAt, event.startsAt, s.locale.languageCode)}',
              style: TextStyle(color: c.onHeroMuted, fontSize: 12.5)),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (event.canScan)
              AppButton(
                key: const ValueKey('command-scan'),
                label: s.t('openScanner'),
                icon: Icons.qr_code_scanner,
                variant: AppButtonVariant.success,
                size: AppButtonSize.sm,
                onPressed: () => context.push('/o/scan/${event.id}'),
              ),
            AppButton(
              key: const ValueKey('command-rfq'),
              label: s.t('procureRfq'),
              icon: Icons.business_center_outlined,
              variant: AppButtonVariant.ai,
              size: AppButtonSize.sm,
              onPressed: () => context.push('/o/rfqs'),
            ),
            AppButton(
              key: const ValueKey('command-switch'),
              label: s.t('switchEvent'),
              icon: Icons.swap_horiz,
              variant: AppButtonVariant.outline,
              size: AppButtonSize.sm,
              onPressed: onSwitch,
            ),
          ]),
        ]),
      ),
    );
  }
}

class _Overview extends ConsumerWidget {
  const _Overview({required this.event});
  final OrganizerEvent event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final draft = ref.watch(organizerDraftProvider(event.id));
    final live = event.canScan ? ref.watch(attendanceProvider(event.id)).valueOrNull : null;
    final occupancy = event.capacity == 0 ? 0 : (event.sold * 100 / event.capacity).round();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      KpiGrid(children: [
        KpiTile(icon: Icons.confirmation_number_outlined, label: s.t('ticketsSold'), value: '${event.sold} · $occupancy%'),
        KpiTile(icon: Icons.event_seat_outlined, label: s.t('totalCapacity'), value: '${event.capacity}'),
        if (event.revenue != null)
          KpiTile(icon: Icons.payments_outlined, label: s.t('grossSales'), value: money(event.revenue!), color: context.colors.success)
        else
          KpiTile(icon: Icons.layers_outlined, label: s.t('tierCount'), value: '${draft.valueOrNull?.tickets.length ?? '—'}', color: context.colors.ai),
        KpiTile(
            icon: Icons.how_to_reg_outlined,
            label: s.t('checkedIn'),
            value: live == null ? '—' : '${live.checkedIn} / ${live.capacity}',
            color: context.colors.success),
      ]),
      const SizedBox(height: 14),
      AppCard(
        child: draft.when(
          loading: () => const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
          error: (e, _) => MessageView.error(context, e, () => ref.invalidate(organizerDraftProvider(event.id))),
          data: (d) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('eventDescription'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(d.description.isEmpty ? s.t('noDescription') : d.description, style: TextStyle(color: context.colors.body, height: 1.5, fontSize: 13)),
          ]),
        ),
      ),
    ]);
  }
}

class _Bookings extends ConsumerWidget {
  const _Bookings({required this.event});
  final OrganizerEvent event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(organizerAttendeesProvider(event.id));
    return async.when(
      loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
      error: (e, _) => MessageView.error(context, e, () => ref.invalidate(organizerAttendeesProvider(event.id))),
      data: (rows) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(s.t('registeredAttendees'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
          AppButton(
            label: s.t('exportCsv'),
            icon: Icons.download_outlined,
            variant: AppButtonVariant.outline,
            size: AppButtonSize.sm,
            onPressed: rows.isEmpty ? null : () => exportAttendees(context, rows),
          ),
        ]),
        const SizedBox(height: 10),
        if (rows.isEmpty)
          MessageView(icon: Icons.groups_outlined, title: s.t('noAttendees'), body: s.t('noAttendeesBody'))
        else
          for (final a in rows) Padding(padding: const EdgeInsets.only(bottom: 10), child: AttendeeTile(record: a)),
      ]),
    );
  }
}

/// Tiers, agenda, speakers and sponsors: the parts of the event the
/// organizer edits from here, through `PATCH /events/:id`.
class _Editable extends ConsumerStatefulWidget {
  const _Editable({required this.event, required this.section});
  final OrganizerEvent event;
  final _Section section;

  @override
  ConsumerState<_Editable> createState() => _EditableState();
}

class _EditableState extends ConsumerState<_Editable> {
  bool _busy = false;

  /// Applies [change] to a copy of [original], checks the status rules and saves it.
  Future<void> _save(EventDraft original, void Function(EventDraft d) change) async {
    final s = context.s;
    final level = editLevelFor(widget.event.status);
    final edited = original.copy();
    change(edited);
    if (level == EventEditLevel.limited) {
      final problem = limitedEditProblem(original, edited);
      if (problem != null) {
        showError(context, s.t(problem));
        return;
      }
    }
    setState(() => _busy = true);
    try {
      await ref.read(organizerRepositoryProvider).updateEvent(widget.event.id, edited);
      ref.invalidate(organizerDraftProvider(widget.event.id));
      ref.invalidate(organizerEventsProvider);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('eventSaved'))));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final id = widget.event.id;
    final level = editLevelFor(widget.event.status);
    return ref.watch(organizerDraftProvider(id)).when(
          skipLoadingOnReload: true,
          loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          error: (e, _) => MessageView.error(context, e, () => ref.invalidate(organizerDraftProvider(id))),
          data: (d) {
            final full = level == EventEditLevel.full;
            final canEdit = level != EventEditLevel.none;
            Widget header(String title, String body, {VoidCallback? onAdd, required String addLabel}) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                        Text(body, style: TextStyle(fontSize: 12, color: context.colors.muted)),
                      ]),
                    ),
                    if (onAdd != null)
                      AppButton(
                        key: ValueKey('add-${widget.section.name}'),
                        label: addLabel,
                        icon: Icons.add,
                        variant: AppButtonVariant.outline,
                        size: AppButtonSize.sm,
                        onPressed: _busy ? null : onAdd,
                      ),
                  ]),
                );
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!canEdit)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: StatusChip(s.t('editLocked'), tone: Tone.warning),
                )
              else if (!full)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(s.t('limitedEditHint'), style: TextStyle(fontSize: 12, color: context.colors.warningText)),
                ),
              switch (widget.section) {
                _Section.tiers => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    header(s.t('ticketTiersTitle'), s.t('ticketTiersBody'),
                        addLabel: s.t('addTier'),
                        onAdd: canEdit ? () => _tierSheet(d, null) : null),
                    if (d.tickets.isEmpty) Text(s.t('noTiers'), style: TextStyle(color: context.colors.muted)),
                    for (var i = 0; i < d.tickets.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _TierCard(
                          tier: d.tickets[i],
                          eventId: id,
                          onEdit: canEdit ? () => _tierSheet(d, i) : null,
                          onDelete: full && d.tickets.length > 1 ? () => _save(d, (x) => x.tickets.removeAt(i)) : null,
                        ),
                      ),
                  ]),
                _Section.agenda => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    header(s.t('agendaTitle'), s.t('agendaBody'), addLabel: s.t('addSession'), onAdd: full ? () => _sessionSheet(d) : null),
                    if (d.schedule.isEmpty) Text(s.t('noSessions'), style: TextStyle(color: context.colors.muted)),
                    for (var i = 0; i < d.schedule.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _SessionCard(
                          index: i + 1,
                          slot: d.schedule[i],
                          onDelete: full && d.schedule.length > 1 ? () => _save(d, (x) => x.schedule.removeAt(i)) : null,
                        ),
                      ),
                  ]),
                _Section.speakers => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    header(s.t('speakersTitle'), s.t('speakersBody'), addLabel: s.t('addSpeaker'), onAdd: canEdit ? () => _speakerSheet(d) : null),
                    if (d.speakers.isEmpty) Text(s.t('noSpeakers'), style: TextStyle(color: context.colors.muted)),
                    for (var i = 0; i < d.speakers.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _SpeakerCard(speaker: d.speakers[i], onDelete: canEdit ? () => _save(d, (x) => x.speakers.removeAt(i)) : null),
                      ),
                  ]),
                _ => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    header(s.t('sponsorsTitle'), s.t('sponsorsBody'), addLabel: s.t('addSponsor'), onAdd: canEdit ? () => _sponsorSheet(d) : null),
                    if (d.sponsors.isEmpty) Text(s.t('noSponsors'), style: TextStyle(color: context.colors.muted)),
                    for (var i = 0; i < d.sponsors.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AppCard(
                          child: Row(children: [
                            Icon(Icons.workspace_premium_outlined, color: context.colors.warning),
                            const SizedBox(width: 10),
                            Expanded(child: Text(d.sponsors[i], style: const TextStyle(fontWeight: FontWeight.w600))),
                            if (canEdit)
                              IconButton(
                                tooltip: s.t('delete'),
                                icon: const Icon(Icons.delete_outline),
                                onPressed: _busy ? null : () => _save(d, (x) => x.sponsors.removeAt(i)),
                              ),
                          ]),
                        ),
                      ),
                  ]),
              },
            ]);
          },
        );
  }

  /// Add (index null) or edit a ticket tier. After approval an existing
  /// tier keeps its name, price and rule; only its seats can grow.
  Future<void> _tierSheet(EventDraft d, int? index) async {
    final level = editLevelFor(widget.event.status);
    final existing = index == null ? null : d.tickets[index];
    final locked = existing?.id != null && level == EventEditLevel.limited;
    final result = await showModalBottomSheet<TicketTierDraft>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _TierSheet(initial: existing, lockedExisting: locked),
    );
    if (result == null || !mounted) return;
    await _save(d, (x) {
      if (index == null) {
        x.tickets.add(result);
      } else {
        x.tickets[index] = TicketTierDraft(
            id: existing!.id, name: result.name, price: result.price, capacity: result.capacity, cancellable: result.cancellable);
      }
    });
  }

  Future<void> _sessionSheet(EventDraft d) async {
    final result = await showModalBottomSheet<ScheduleSlot>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SessionSheet(defaultDate: d.schedule.isEmpty ? widget.event.startsAt : d.schedule.last.date),
    );
    if (result != null && mounted) await _save(d, (x) => x.schedule.add(result));
  }

  Future<void> _speakerSheet(EventDraft d) async {
    final result = await _textSheet(
      context,
      title: context.tr('addSpeaker'),
      fields: [(context.tr('speakerName'), 1), (context.tr('speakerBio'), 3)],
      required: 0,
    );
    if (result != null && mounted) await _save(d, (x) => x.speakers.add(SpeakerDraft(name: result[0], bio: result[1])));
  }

  Future<void> _sponsorSheet(EventDraft d) async {
    final result = await _textSheet(context, title: context.tr('addSponsor'), fields: [(context.tr('sponsorName'), 1)], required: 0);
    if (result != null && mounted) await _save(d, (x) => x.sponsors.add(result[0]));
  }
}

/// A small bottom sheet with text fields; returns their values, or null when
/// cancelled or when the [required] field (by index) is empty.
Future<List<String>?> _textSheet(BuildContext context,
    {required String title, required List<(String, int)> fields, required int required}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _TextSheet(title: title, fields: fields, required: required),
  );
}

class _TextSheet extends StatefulWidget {
  const _TextSheet({required this.title, required this.fields, required this.required});
  final String title;
  final List<(String, int)> fields;
  final int required;

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  late final _controllers = [for (final _ in widget.fields) TextEditingController()];
  bool _missing = false;

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 0, 22, 22 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          for (var i = 0; i < widget.fields.length; i++) ...[
            TextField(
              controller: _controllers[i],
              minLines: widget.fields[i].$2,
              maxLines: widget.fields[i].$2 + 2,
              decoration: InputDecoration(
                labelText: widget.fields[i].$1,
                alignLabelWithHint: widget.fields[i].$2 > 1,
                errorText: _missing && i == widget.required && _controllers[i].text.trim().isEmpty ? s.t('required') : null,
              ),
            ),
            const SizedBox(height: 12),
          ],
          AppButton(
            label: s.t('save'),
            expand: true,
            onPressed: () {
              if (_controllers[widget.required].text.trim().isEmpty) {
                setState(() => _missing = true);
                return;
              }
              Navigator.pop(context, [for (final c in _controllers) c.text.trim()]);
            },
          ),
        ]),
      ),
    );
  }
}

class _TierCard extends ConsumerWidget {
  const _TierCard({required this.tier, required this.eventId, this.onEdit, this.onDelete});
  final TicketTierDraft tier;
  final String eventId;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final c = context.colors;
    // Seats left come from the published event; a draft has no sales yet.
    final remaining = ref
        .watch(eventProvider(eventId))
        .valueOrNull
        ?.ticketTypes
        .where((t) => t.id == tier.id)
        .firstOrNull
        ?.remaining;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(tier.name, style: const TextStyle(fontWeight: FontWeight.w700))),
          Text(money(tier.price, freeLabel: s.t('free')), style: AppTheme.mono(size: 13)),
        ]),
        const SizedBox(height: 4),
        Text(
          remaining == null
              ? '${s.t('capacity')}: ${tier.capacity}'
              : '${s.t('capacity')}: ${tier.capacity} · ${s.t('remaining')}: $remaining',
          style: TextStyle(fontSize: 12.5, color: c.muted),
        ),
        const SizedBox(height: 6),
        StatusChip(s.t(tier.cancellable ? 'cancellable' : 'nonRefundable'), tone: tier.cancellable ? Tone.success : Tone.neutral),
        if (onEdit != null || onDelete != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (onEdit != null) IconButton(tooltip: s.t('edit'), icon: const Icon(Icons.edit_outlined), onPressed: onEdit),
              if (onDelete != null) IconButton(tooltip: s.t('delete'), icon: const Icon(Icons.delete_outline), onPressed: onDelete),
            ]),
          ),
      ]),
    );
  }
}

class _TierSheet extends StatefulWidget {
  const _TierSheet({this.initial, required this.lockedExisting});
  final TicketTierDraft? initial;

  /// An approved event's existing tier: only the seats can change.
  final bool lockedExisting;

  @override
  State<_TierSheet> createState() => _TierSheetState();
}

class _TierSheetState extends State<_TierSheet> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _price = TextEditingController(text: widget.initial == null ? '' : '${widget.initial!.price}');
  late final _capacity = TextEditingController(text: widget.initial == null ? '' : '${widget.initial!.capacity}');
  late bool _cancellable = widget.initial?.cancellable ?? false;
  bool _invalid = false;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _capacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final lock = widget.lockedExisting;
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 0, 22, 22 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.t(widget.initial == null ? 'addTier' : 'editTier'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('tier-name'),
            controller: _name,
            enabled: !lock,
            decoration: InputDecoration(labelText: s.t('tierName'), errorText: _invalid && _name.text.trim().isEmpty ? s.t('required') : null),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('tier-price'),
            controller: _price,
            enabled: !lock,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(labelText: s.t('priceEgp')),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('tier-capacity'),
            controller: _capacity,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
                labelText: s.t('capacity'), errorText: _invalid && (int.tryParse(_capacity.text) ?? 0) <= 0 ? s.t('required') : null),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(s.t('cancellable')),
            value: _cancellable,
            onChanged: lock ? null : (v) => setState(() => _cancellable = v),
          ),
          const SizedBox(height: 8),
          AppButton(
            key: const ValueKey('tier-save'),
            label: s.t('save'),
            expand: true,
            onPressed: () {
              final capacity = int.tryParse(_capacity.text) ?? 0;
              if (_name.text.trim().isEmpty || capacity <= 0) {
                setState(() => _invalid = true);
                return;
              }
              Navigator.pop(context,
                  TicketTierDraft(name: _name.text.trim(), price: int.tryParse(_price.text) ?? 0, capacity: capacity, cancellable: _cancellable));
            },
          ),
        ]),
      ),
    );
  }
}

String _hm(int minutes) => '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.index, required this.slot, this.onDelete});
  final int index;
  final ScheduleSlot slot;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return AppCard(
      child: Row(children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(AppRadii.sm)),
          child: Text('$index', style: AppTheme.mono(size: 13, color: c.primaryDark)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${DateFormat('MMM d', s.locale.languageCode).format(slot.date)} · ${_hm(slot.startMinutes)}–${_hm(slot.endMinutes)}',
                style: AppTheme.mono(size: 12, color: c.link)),
            Text(slot.title.isEmpty ? s.t('untitledSession') : slot.title, style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ),
        if (onDelete != null) IconButton(tooltip: s.t('delete'), icon: const Icon(Icons.delete_outline), onPressed: onDelete),
      ]),
    );
  }
}

class _SessionSheet extends StatefulWidget {
  const _SessionSheet({required this.defaultDate});
  final DateTime defaultDate;

  @override
  State<_SessionSheet> createState() => _SessionSheetState();
}

class _SessionSheetState extends State<_SessionSheet> {
  final _title = TextEditingController();
  late DateTime _date = widget.defaultDate;
  int _start = 14 * 60;
  int _end = 15 * 60;
  bool _invalid = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(now) ? now : _date,
      firstDate: now,
      lastDate: now.add(const Duration(days: 730)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime(bool start) async {
    final current = start ? _start : _end;
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60));
    if (picked == null) return;
    setState(() => start ? _start = picked.hour * 60 + picked.minute : _end = picked.hour * 60 + picked.minute);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final bad = _end <= _start;
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 0, 22, 22 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.t('addSession'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('session-title'),
            controller: _title,
            decoration: InputDecoration(labelText: s.t('sessionTitle'), errorText: _invalid && _title.text.trim().isEmpty ? s.t('required') : null),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            AppButton(
                label: DateFormat('EEE, MMM d', s.locale.languageCode).format(_date),
                icon: Icons.calendar_today_outlined,
                variant: AppButtonVariant.outline,
                onPressed: _pickDate),
            AppButton(label: _hm(_start), icon: Icons.schedule, variant: AppButtonVariant.outline, onPressed: () => _pickTime(true)),
            AppButton(label: _hm(_end), icon: Icons.schedule, variant: AppButtonVariant.outline, onPressed: () => _pickTime(false)),
          ]),
          if (bad)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(s.t('endAfterStart'), style: TextStyle(fontSize: 12, color: context.colors.dangerText)),
            ),
          const SizedBox(height: 16),
          AppButton(
            key: const ValueKey('session-save'),
            label: s.t('save'),
            expand: true,
            onPressed: bad
                ? null
                : () {
                    if (_title.text.trim().isEmpty) {
                      setState(() => _invalid = true);
                      return;
                    }
                    Navigator.pop(context, ScheduleSlot(date: _date, startMinutes: _start, endMinutes: _end, title: _title.text.trim()));
                  },
          ),
        ]),
      ),
    );
  }
}

class _SpeakerCard extends StatelessWidget {
  const _SpeakerCard({required this.speaker, this.onDelete});
  final SpeakerDraft speaker;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return AppCard(
      child: Row(children: [
        CircleAvatar(
          backgroundColor: c.primarySoft,
          child: Text(speaker.name.isEmpty ? '?' : speaker.name.characters.first.toUpperCase(), style: TextStyle(color: c.primaryDark, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(speaker.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (speaker.bio.isNotEmpty) Text(speaker.bio, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.muted)),
          ]),
        ),
        if (onDelete != null) IconButton(tooltip: s.t('delete'), icon: const Icon(Icons.delete_outline), onPressed: onDelete),
      ]),
    );
  }
}
