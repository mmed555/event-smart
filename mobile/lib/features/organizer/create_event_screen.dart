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
import '../../models/event_draft.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../vendor/vendor_widgets.dart' show NetImage;

/// The organizer's 5-step wizard (website `CreateEventWizardView`):
///   1 Basic info and cover · 2 Venue, schedule and capacity · 3 Ticket tiers
///   4 Program (agenda, speakers, sponsors) · 5 Review
/// Everything is collected in one [EventDraft] and sent once, as a DRAFT
/// ("Save draft") or straight to the Super Admin ("Submit for approval").
///
/// With [editing] it edits an existing event instead. What can change depends
/// on its status ([editLevelFor]): drafts and rejected events fully; approved
/// and published events only where no ticket holder is affected.
class CreateEventScreen extends ConsumerStatefulWidget {
  const CreateEventScreen({super.key, this.editing});
  final OrganizerEvent? editing;

  @override
  ConsumerState<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends ConsumerState<CreateEventScreen> {
  static final _categories = eventCategories;
  static const _cities = ['Cairo', 'Giza', 'Alexandria'];
  static const _stepKeys = ['stepBasic', 'stepVenue', 'stepTickets', 'stepSpeakers', 'stepReview'];
  static const _last = 4;

  EventDraft _draft = EventDraft()
    ..tickets.add(TicketTierDraft(name: 'Regular Pass'))
    ..speakers.add(SpeakerDraft());
  final _sponsor = TextEditingController();
  final _capacity = TextEditingController();
  int _step = 0;
  bool _busy = false;

  /// Edit mode: the event as loaded, to know what was there before.
  EventDraft? _original;
  bool _loading = false;
  Object? _loadError;

  bool get _editing => widget.editing != null;
  EventEditLevel get _level => _editing ? editLevelFor(widget.editing!.status) : EventEditLevel.full;

  /// Approved / published: basics, venue and schedule are fixed.
  bool get _limited => _level == EventEditLevel.limited;

  /// A ticket type that existed before this edit (its name, price and rule are fixed when [_limited]).
  bool _existing(TicketTierDraft t) => t.id != null && (_original?.tickets.any((o) => o.id == t.id) ?? false);
  int _minCapacity(TicketTierDraft t) => _original?.tickets.where((o) => o.id == t.id).firstOrNull?.capacity ?? 0;

  @override
  void initState() {
    super.initState();
    if (_editing) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final d = await ref.read(organizerRepositoryProvider).eventDraft(widget.editing!.id);
      if (!mounted) return;
      setState(() {
        _original = d.copy();
        _draft = d;
        _capacity.text = d.totalCapacity > 0 ? '${d.totalCapacity}' : '';
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = e;
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _sponsor.dispose();
    _capacity.dispose();
    super.dispose();
  }

  /// Returns the l10n key of what is missing on the current step, or null.
  String? _problem(int step) {
    final d = _draft;
    switch (step) {
      case 0:
        if (d.title.trim().isEmpty || d.description.trim().isEmpty) return 'needBasics';
      case 1:
        if (d.venue.trim().isEmpty || d.address.trim().isEmpty) return 'needVenue';
        if (d.schedule.isEmpty) return 'needSchedule';
        if (d.schedule.any((s) => s.endMinutes <= s.startMinutes)) return 'needTimes';
        if (d.totalCapacity > 0 && d.totalCapacity < d.ticketCapacity) return 'wzNeedCapacity';
      case 2:
        if (d.tickets.isEmpty || d.tickets.any((t) => t.name.trim().isEmpty || t.capacity <= 0)) return 'needTickets';
        if (d.totalCapacity > 0 && d.totalCapacity < d.ticketCapacity) return 'wzNeedCapacity';
    }
    return null;
  }

  void _next() {
    final problem = _problem(_step);
    if (problem != null) {
      showError(context, context.tr(problem));
      return;
    }
    setState(() => _step++);
  }

  Future<void> _save({required bool submit}) async {
    final s = context.s;
    if (_draft.title.trim().isEmpty) {
      showError(context, s.t('needBasics'));
      return;
    }
    if (submit) {
      for (var i = 0; i < 3; i++) {
        final problem = _problem(i);
        if (problem != null) {
          setState(() => _step = i);
          showError(context, s.t(problem));
          return;
        }
      }
    }
    if (_limited) {
      final problem = limitedEditProblem(_original!, _draft);
      if (problem != null) {
        showError(context, s.t(problem));
        return;
      }
    }
    // Speakers left blank are not sent.
    _draft.speakers.removeWhere((sp) => sp.name.trim().isEmpty);
    _draft.agenda.removeWhere((a) => a.title.trim().isEmpty);
    for (final t in _draft.tickets) {
      t.perks.removeWhere((p) => p.trim().isEmpty);
    }
    setState(() => _busy = true);
    try {
      final repo = ref.read(organizerRepositoryProvider);
      if (_editing) {
        await repo.updateEvent(widget.editing!.id, _draft, submit: submit);
      } else {
        await repo.createEvent(_draft, submit: submit);
      }
      ref.invalidate(organizerEventsProvider);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      context.pop();
      messenger.showSnackBar(SnackBar(content: Text(s.t(submit ? 'submittedMsg' : (_limited ? 'changesSaved' : 'draftSaved')))));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    if (_editing && (_loading || _loadError != null || _original == null)) {
      return Scaffold(
        appBar: AppBar(title: Text(s.t('editEvent'))),
        body: _loadError != null
            ? MessageView.error(context, _loadError!, _load)
            : const Center(child: CircularProgressIndicator()),
      );
    }
    if (_level == EventEditLevel.none) {
      return Scaffold(
        appBar: AppBar(title: Text(s.t('editEvent'))),
        body: MessageView(icon: Icons.lock_outline, title: s.t('notEditable'), body: s.t('notEditableBody')),
      );
    }
    return Scaffold(
      backgroundColor: context.colors.card,
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${s.t('stepOf', {'n': _step + 1})} · ${s.t(_stepKeys[_step])}',
              style: TextStyle(fontSize: 12, color: context.colors.muted)),
          Text(s.t(_editing ? 'editEvent' : 'createEvent'), style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        actions: [
          // Approved / published events are saved as they are, never back to draft.
          if (!_limited) TextButton(onPressed: _busy ? null : () => _save(submit: false), child: Text(s.t('saveDraft'))),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
            child: Row(children: [
              for (var i = 0; i <= _last; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= _step ? context.colors.primary : context.colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            ]),
          ),
        ),
      ),
      body: ListView(
        // A fresh list per step, so a field never inherits another step's text.
        key: ValueKey(_step),
        padding: const EdgeInsets.all(18),
        children: [
          if (_limited) _LockedNotice(status: widget.editing!.status),
          ...switch (_step) {
            0 => _basics(s),
            1 => _venue(s),
            2 => _tickets(s),
            3 => _program(s),
            _ => _review(s),
          },
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
          child: Row(children: [
            if (_step > 0) ...[
              SizedBox(
                width: 110,
                child: OutlinedButton(onPressed: _busy ? null : () => setState(() => _step--), child: Text(s.t('back'))),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: _step < _last
                  ? FilledButton(onPressed: _next, child: Text(s.t('continueLabel')))
                  : _limited
                      ? FilledButton.icon(
                          key: const ValueKey('save-changes'),
                          onPressed: _busy ? null : () => _save(submit: false),
                          icon: const Icon(Icons.check, size: 18),
                          label: Text(s.t('saveChanges')),
                        )
                      : FilledButton.icon(
                          onPressed: _busy ? null : () => _save(submit: true),
                          icon: const Icon(Icons.send_outlined, size: 18),
                          label: Text(s.t('submitForApproval')),
                        ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
      );

  Widget _chips(List<String> options, String selected, ValueChanged<String> onPick) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final o in options)
          ChoiceChip(
            label: Text(categoryLabel(o, context.s.locale.languageCode)),
            selected: o == selected,
            onSelected: _limited ? null : (_) => setState(() => onPick(o)),
          ),
      ]);

  // ── Step 1 ──
  List<Widget> _basics(S s) => [
        TextFormField(
          initialValue: _draft.title,
          enabled: !_limited,
          onChanged: (v) => _draft.title = v,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: '${s.t('eventTitle')} *'),
        ),
        _label(s.t('category')),
        _chips(_categories, _draft.category, (v) => _draft.category = v),
        _label(s.t('slot_format')),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 'IN_PERSON', label: Text(s.t('inPerson'))),
            ButtonSegment(value: 'ONLINE', label: Text(s.t('online'))),
            ButtonSegment(value: 'HYBRID', label: Text(s.t('hybrid'))),
          ],
          selected: {_draft.format},
          onSelectionChanged: _limited ? null : (v) => setState(() => _draft.format = v.first),
        ),
        const SizedBox(height: 18),
        TextFormField(
          initialValue: _draft.description,
          onChanged: (v) => _draft.description = v,
          minLines: 4,
          maxLines: 8,
          decoration: InputDecoration(labelText: '${s.t('descriptionLabel')} *', alignLabelWithHint: true),
        ),
        const SizedBox(height: 18),
        TextFormField(
          key: const ValueKey('cover-image'),
          initialValue: _draft.coverImage,
          onChanged: (v) => setState(() => _draft.coverImage = v.trim()),
          keyboardType: TextInputType.url,
          decoration: InputDecoration(labelText: s.t('wzCover'), hintText: 'https://...'),
        ),
        if (_draft.coverImage.isNotEmpty) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.md),
            child: NetImage(_draft.coverImage, key: const ValueKey('cover-preview'), height: 140, width: double.infinity),
          ),
        ],
      ];

  // ── Step 2 ──
  List<Widget> _venue(S s) {
    final dateFormat = DateFormat.yMMMEd(s.locale.languageCode);
    return [
      TextFormField(
        initialValue: _draft.venue,
        enabled: !_limited,
        onChanged: (v) => _draft.venue = v,
        decoration: InputDecoration(labelText: '${s.t('venueName')} *'),
      ),
      _label(s.t('slot_city')),
      _chips(_cities, _draft.city, (v) => _draft.city = v),
      const SizedBox(height: 16),
      TextFormField(
        initialValue: _draft.address,
        enabled: !_limited,
        onChanged: (v) => _draft.address = v,
        decoration: InputDecoration(labelText: '${s.t('address')} *'),
      ),
      _label(s.t('wzDailyWindow')),
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 0, runSpacing: 4, children: [
        _timeButton(_draft.dailyStart, (m) => _draft.dailyStart = m, key: const ValueKey('window-start'), editable: !_limited),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('–')),
        _timeButton(_draft.dailyEnd, (m) => _draft.dailyEnd = m, key: const ValueKey('window-end'), editable: !_limited),
        const SizedBox(width: 12),
        if (!_limited && _draft.schedule.isNotEmpty)
          TextButton(
            key: const ValueKey('apply-window'),
            onPressed: () => setState(() {
              for (final d in _draft.schedule) {
                d.startMinutes = _draft.dailyStart;
                d.endMinutes = _draft.dailyEnd;
              }
            }),
            child: Text(s.t('wzApplyAll')),
          ),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: _label(s.t('schedule'))),
        if (!_limited)
        TextButton.icon(
          onPressed: () async {
            final last = _draft.schedule.isEmpty ? DateTime.now().add(const Duration(days: 13)) : _draft.schedule.last.date;
            final picked = await showDatePicker(
              context: context,
              initialDate: last.add(const Duration(days: 1)),
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 730)),
            );
            if (picked != null) {
              setState(() => _draft.schedule.add(ScheduleSlot(date: picked, startMinutes: _draft.dailyStart, endMinutes: _draft.dailyEnd)));
            }
          },
          icon: const Icon(Icons.add, size: 18),
          label: Text(s.t('addDay')),
        ),
      ]),
      if (_draft.schedule.isEmpty) Text(s.t('noDays'), style: TextStyle(color: context.colors.muted, fontSize: 13)),
      for (var i = 0; i < _draft.schedule.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            key: ObjectKey(_draft.schedule[i]),
            padding: const EdgeInsets.fromLTRB(14, 8, 6, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                StatusChip(s.t('dayN', {'n': i + 1}), tone: Tone.info),
                const SizedBox(width: 8),
                Expanded(child: Text(dateFormat.format(_draft.schedule[i].date), style: const TextStyle(fontWeight: FontWeight.w600))),
                if (!_limited)
                  IconButton(
                    tooltip: s.t('delete'),
                    icon: const Icon(Icons.delete_outline, size: 20),
                    onPressed: () => setState(() => _draft.schedule.removeAt(i)),
                  ),
              ]),
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 4, children: [
                _timeButton(_draft.schedule[i].startMinutes, (m) => _draft.schedule[i].startMinutes = m),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('–')),
                _timeButton(_draft.schedule[i].endMinutes, (m) => _draft.schedule[i].endMinutes = m),
              ]),
            ]),
          ),
        ),
      const SizedBox(height: 8),
      TextFormField(
        key: const ValueKey('total-capacity'),
        initialValue: _capacity.text,
        onChanged: (v) => setState(() => _draft.totalCapacity = int.tryParse(v) ?? 0),
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: s.t('wzTotalCapacity'),
          helperText: s.t('wzTotalCapacityHelp', {'n': _draft.ticketCapacity}),
          helperMaxLines: 2,
        ),
      ),
    ];
  }

  Widget _timeButton(int minutes, ValueChanged<int> onPick, {Key? key, bool editable = true}) {
    final time = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    return OutlinedButton(
      key: key,
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
      onPressed: _limited || !editable
          ? null
          : () async {
              final picked = await showTimePicker(context: context, initialTime: time);
              if (picked != null) setState(() => onPick(picked.hour * 60 + picked.minute));
            },
      child: Text(time.format(context)),
    );
  }

  // ── Step 3 ──
  List<Widget> _tickets(S s) {
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return [
      Row(children: [
        Expanded(child: Text(s.t('ticketTiers'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
        Text('${s.t('totalCapacity')} ${_draft.capacity}', style: AppTheme.mono(size: 12.5, weight: FontWeight.w500, color: context.colors.muted)),
      ]),
      const SizedBox(height: 10),
      for (final t in _draft.tickets)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppCard(
            key: ObjectKey(t),
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: TextFormField(
                    initialValue: t.name,
                    enabled: !(_limited && _existing(t)),
                    onChanged: (v) => t.name = v,
                    decoration: InputDecoration(labelText: s.t('tierName'), isDense: true),
                  ),
                ),
                if (!(_limited && _existing(t)))
                  IconButton(
                    tooltip: s.t('delete'),
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => setState(() => _draft.tickets.remove(t)),
                  ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: TextFormField(
                    initialValue: t.price == 0 ? '' : '${t.price}',
                    enabled: !(_limited && _existing(t)),
                    onChanged: (v) => t.price = int.tryParse(v) ?? 0,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    decoration: InputDecoration(labelText: s.t('priceEgp'), hintText: '0', isDense: true),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    initialValue: t.capacity == 0 ? '' : '${t.capacity}',
                    onChanged: (v) => setState(() => t.capacity = int.tryParse(v) ?? 0),
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    decoration: InputDecoration(
                      labelText: s.t('capacity'),
                      isDense: true,
                      // Seats can be added after approval, never taken away.
                      helperText: _limited && _existing(t) ? s.t('minCapacity', {'n': _minCapacity(t)}) : null,
                    ),
                  ),
                ),
              ]),
              _PerksEditor(key: ObjectKey(t.perks), perks: t.perks, onChanged: () => setState(() {})),
              SwitchListTile(
                value: t.cancellable,
                onChanged: _limited && _existing(t) ? null : (v) => setState(() => t.cancellable = v),
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  t.cancellable ? s.t('cancellable') : s.t('nonCancellable'),
                  style: TextStyle(color: t.cancellable ? context.colors.successText : context.colors.body, fontWeight: FontWeight.w500),
                ),
              ),
            ]),
          ),
        ),
      OutlinedButton.icon(
        onPressed: () => setState(() => _draft.tickets.add(TicketTierDraft())),
        icon: const Icon(Icons.add, size: 18),
        label: Text(s.t('addTier')),
      ),
    ];
  }

  // ── Step 4 ──
  List<Widget> _program(S s) => [..._agendaSection(s), const Divider(height: 32), ..._speakers(s)];

  List<Widget> _agendaSection(S s) {
    final dateFormat = DateFormat.MMMEd(s.locale.languageCode);
    return [
      Row(children: [
        Expanded(child: Text(s.t('wzAgenda'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
        TextButton.icon(
          key: const ValueKey('add-session'),
          onPressed: () => setState(() {
            final last = _draft.agenda.isEmpty ? null : _draft.agenda.last;
            _draft.agenda.add(AgendaDraft(
              day: last?.day ?? 0,
              minutes: last == null ? _draft.dailyStart : (last.minutes + 60).clamp(0, 23 * 60 + 59),
            ));
          }),
          icon: const Icon(Icons.add, size: 18),
          label: Text(s.t('wzAddSession')),
        ),
      ]),
      if (_draft.agenda.isEmpty) Text(s.t('wzNoSessions'), style: TextStyle(color: context.colors.muted, fontSize: 13)),
      for (var i = 0; i < _draft.agenda.length; i++)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: AppCard(
            key: ObjectKey(_draft.agenda[i]),
            padding: const EdgeInsets.fromLTRB(14, 8, 6, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                _timeButton(_draft.agenda[i].minutes, (m) => _draft.agenda[i].minutes = m, key: ValueKey('session-time-$i'), editable: true),
                const SizedBox(width: 10),
                if (_draft.schedule.length > 1)
                  Expanded(
                    child: DropdownButton<int>(
                      key: ValueKey('session-day-$i'),
                      isExpanded: true,
                      value: _draft.agenda[i].day.clamp(0, _draft.schedule.length - 1),
                      items: [
                        for (var d = 0; d < _draft.schedule.length; d++)
                          DropdownMenuItem(value: d, child: Text('${s.t('dayN', {'n': d + 1})} · ${dateFormat.format(_draft.schedule[d].date)}', overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setState(() => _draft.agenda[i].day = v ?? 0),
                    ),
                  )
                else
                  const Spacer(),
                IconButton(
                  tooltip: s.t('delete'),
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () => setState(() => _draft.agenda.removeAt(i)),
                ),
              ]),
              TextFormField(
                key: ValueKey('session-title-$i'),
                initialValue: _draft.agenda[i].title,
                onChanged: (v) => _draft.agenda[i].title = v,
                decoration: InputDecoration(labelText: s.t('wzSessionTitle'), isDense: true),
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: ValueKey('session-speaker-$i'),
                initialValue: _draft.agenda[i].speaker,
                onChanged: (v) => _draft.agenda[i].speaker = v,
                decoration: InputDecoration(labelText: s.t('wzSessionSpeaker'), isDense: true),
              ),
            ]),
          ),
        ),
    ];
  }

  List<Widget> _speakers(S s) => [
        for (final sp in _draft.speakers)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: AppCard(
              key: ObjectKey(sp),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: sp.name,
                      onChanged: (v) => sp.name = v,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(labelText: s.t('speakerName'), isDense: true),
                    ),
                  ),
                  IconButton(
                    tooltip: s.t('delete'),
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => setState(() => _draft.speakers.remove(sp)),
                  ),
                ]),
                const SizedBox(height: 10),
                TextFormField(
                  key: ValueKey('bio-${identityHashCode(sp)}'),
                  initialValue: sp.bio,
                  onChanged: (v) => sp.bio = v,
                  minLines: 3,
                  maxLines: 6,
                  decoration: InputDecoration(labelText: s.t('biography'), hintText: s.t('bioHint'), alignLabelWithHint: true),
                ),
              ]),
            ),
          ),
        OutlinedButton.icon(
          onPressed: () => setState(() => _draft.speakers.add(SpeakerDraft())),
          icon: const Icon(Icons.add, size: 18),
          label: Text(s.t('addSpeaker')),
        ),
        _label(s.t('sponsors')),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final name in _draft.sponsors)
            InputChip(label: Text(name), onDeleted: () => setState(() => _draft.sponsors.remove(name))),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _sponsor,
              onSubmitted: (_) => _addSponsor(),
              decoration: InputDecoration(hintText: s.t('sponsorName'), isDense: true),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(tooltip: s.t('addSponsor'), onPressed: _addSponsor, icon: const Icon(Icons.add)),
        ]),
      ];

  // ── Step 5 ──
  Widget _section(S s, int step, String title, List<Widget> body) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: AppCard(
          key: ValueKey('review-$step'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
              TextButton(key: ValueKey('review-edit-$step'), onPressed: () => setState(() => _step = step), child: Text(s.t('wzEdit'))),
            ]),
            ...body,
          ]),
        ),
      );

  Widget _fact(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: context.colors.muted)),
          const SizedBox(width: 12),
          Expanded(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500))),
        ]),
      );

  List<Widget> _review(S s) {
    final d = _draft;
    final c = context.colors;
    final lang = s.locale.languageCode;
    final n = NumberFormat.decimalPattern('en');
    final problems = [
      for (var i = 0; i < 3; i++)
        if (_problem(i) != null) (i, _problem(i)!),
    ];
    String time(int m) => TimeOfDay(hour: m ~/ 60, minute: m % 60).format(context);
    final speakers = d.speakers.where((sp) => sp.name.trim().isNotEmpty).length;
    final sessions = d.agenda.where((a) => a.title.trim().isNotEmpty).length;
    return [
      Text(s.t('wzReviewTitle'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Text(s.t('wzReviewSub'), style: TextStyle(fontSize: 12.5, color: c.muted)),
      const SizedBox(height: 14),
      if (problems.isNotEmpty)
        Container(
          key: const ValueKey('review-problems'),
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: c.warningBg, borderRadius: BorderRadius.circular(AppRadii.md)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('wzFix'), style: TextStyle(fontWeight: FontWeight.w700, color: c.warningText)),
            for (final (step, key) in problems)
              InkWell(
                onTap: () => setState(() => _step = step),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Icon(Icons.warning_amber_rounded, size: 16, color: c.warningText),
                    const SizedBox(width: 8),
                    Expanded(child: Text('${s.t(_stepKeys[step])}: ${s.t(key)}', style: TextStyle(fontSize: 13, color: c.warningText))),
                  ]),
                ),
              ),
          ]),
        ),
      _section(s, 0, s.t('stepBasic'), [
        if (d.coverImage.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ClipRRect(borderRadius: BorderRadius.circular(AppRadii.md), child: NetImage(d.coverImage, height: 120, width: double.infinity)),
          ),
        Text(d.title.isEmpty ? '—' : d.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          StatusChip(categoryLabel(d.category, lang), tone: Tone.info),
          StatusChip(s.t(switch (d.format) { 'ONLINE' => 'online', 'HYBRID' => 'hybrid', _ => 'inPerson' })),
        ]),
        if (d.description.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(d.description, maxLines: 4, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.body, height: 1.4)),
        ],
      ]),
      _section(s, 1, s.t('stepVenue'), [
        _fact(s.t('venueName'), d.venue.isEmpty ? '—' : d.venue),
        _fact(s.t('address'), d.address.isEmpty ? '—' : '${d.address}, ${categoryLabel(d.city, lang)}'),
        if (d.schedule.isNotEmpty) ...[
          _fact(s.t('schedule'), '${s.t('wzDays', {'n': d.schedule.length})} · ${eventDate(d.startsAt, d.endsAt, lang)}'),
          _fact(s.t('wzDailyWindow'), '${time(d.schedule.first.startMinutes)} – ${time(d.schedule.first.endMinutes)}'),
        ],
        _fact(s.t('totalCapacity'), s.t('wzSeats', {'n': n.format(d.capacity)})),
      ]),
      _section(s, 2, s.t('stepTickets'), [
        for (final t in d.tickets)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.name.isEmpty ? '—' : t.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text('${s.t('wzSeats', {'n': t.capacity})} · ${s.t(t.cancellable ? 'cancellable' : 'nonCancellable')}',
                      style: TextStyle(fontSize: 12, color: c.muted)),
                  if (t.perks.isNotEmpty) Text(t.perks.join(' · '), style: TextStyle(fontSize: 12, color: c.body)),
                ]),
              ),
              Text(t.price == 0 ? s.t('free') : '${n.format(t.price)} ${s.t('currencyEgp')}', style: AppTheme.mono(size: 13)),
            ]),
          ),
      ]),
      _section(s, 3, s.t('stepSpeakers'), [
        _fact(s.t('wzAgenda'), sessions == 0 ? s.t('wzNone') : s.t('wzSessions', {'n': sessions})),
        _fact(s.t('wzSpeakers'), speakers == 0 ? s.t('wzNone') : s.t('wzSpeakersN', {'n': speakers})),
        _fact(s.t('sponsors'), d.sponsors.isEmpty ? s.t('wzNone') : s.t('wzSponsorsN', {'n': d.sponsors.length})),
      ]),
      if (!_limited) Text(s.t('wzSubmitNote'), style: TextStyle(fontSize: 12.5, color: c.muted)),
    ];
  }

  void _addSponsor() {
    final name = _sponsor.text.trim();
    if (name.isEmpty || _draft.sponsors.contains(name)) return;
    setState(() => _draft.sponsors.add(name));
    _sponsor.clear();
  }
}

/// Shown on every step when the event is approved or published.
class _LockedNotice extends StatelessWidget {
  const _LockedNotice({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.warningBg, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.lock_outline, size: 18, color: c.warningText),
        const SizedBox(width: 10),
        Expanded(
          child: Text(context.tr('lockedNotice', {'status': context.tr('es_$status')}),
              style: TextStyle(fontSize: 12.5, color: c.warningText, height: 1.4)),
        ),
      ]),
    );
  }
}

/// The features of one ticket type (web `perks`): a field and removable chips.
class _PerksEditor extends StatefulWidget {
  const _PerksEditor({super.key, required this.perks, required this.onChanged});
  final List<String> perks;
  final VoidCallback onChanged;

  @override
  State<_PerksEditor> createState() => _PerksEditorState();
}

class _PerksEditorState extends State<_PerksEditor> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _add() {
    final v = _input.text.trim();
    if (v.isEmpty) return;
    setState(() => widget.perks.add(v));
    _input.clear();
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: TextField(
            controller: _input,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _add(),
            decoration: InputDecoration(labelText: s.t('wzPerks'), hintText: s.t('wzAddPerk'), isDense: true),
          ),
        ),
        IconButton.filledTonal(tooltip: s.t('wzPerks'), onPressed: _add, icon: const Icon(Icons.add)),
      ]),
      if (widget.perks.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (var i = 0; i < widget.perks.length; i++)
              InputChip(
                label: Text(widget.perks[i]),
                onDeleted: () {
                  setState(() => widget.perks.removeAt(i));
                  widget.onChanged();
                },
              ),
          ]),
        ),
    ]);
  }
}
