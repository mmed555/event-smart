import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../core/share.dart';
import '../../core/theme.dart';
import '../../models/organizer.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// Attendee state filter of the website's "Attendees & Bookings" list.
enum AttendeeFilter { all, checkedIn, awaiting }

/// Organizer: every ticket sold for the organizer's events, searchable by
/// attendee, ticket code or event (website `BookingsListView`, FR O10).
/// Whether a ticket was used is decided by the server at the gate.
class BookingsScreen extends ConsumerStatefulWidget {
  const BookingsScreen({super.key});

  @override
  ConsumerState<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends ConsumerState<BookingsScreen> {
  String _query = '';
  AttendeeFilter _filter = AttendeeFilter.all;

  List<AttendeeRecord> _visible(List<AttendeeRecord> all) {
    final q = _query.trim().toLowerCase();
    return [
      for (final a in all)
        if ((_filter == AttendeeFilter.all ||
                (_filter == AttendeeFilter.checkedIn && a.checkedIn) ||
                (_filter == AttendeeFilter.awaiting && !a.checkedIn)) &&
            (q.isEmpty || a.holderName.toLowerCase().contains(q) || a.code.toLowerCase().contains(q) || a.eventTitle.toLowerCase().contains(q)))
          a,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final async = ref.watch(organizerAttendeesProvider(null));
    final rows = async.valueOrNull == null ? const <AttendeeRecord>[] : _visible(async.value!);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('attendeesBookings')),
        actions: [
          IconButton(
            key: const ValueKey('export-csv'),
            tooltip: s.t('exportCsv'),
            icon: const Icon(Icons.download_outlined),
            onPressed: rows.isEmpty ? null : () => exportAttendees(context, rows),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(organizerAttendeesProvider(null))),
        data: (all) => RefreshIndicator(
          onRefresh: () => ref.refresh(organizerAttendeesProvider(null).future),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Text(s.t('attendeesBookingsBody'), style: TextStyle(color: context.colors.muted, fontSize: 12.5)),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('attendee-search'),
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: s.t('searchAttendees')),
              ),
              const SizedBox(height: 10),
              AttendeeFilterBar(value: _filter, onChanged: (f) => setState(() => _filter = f)),
              const SizedBox(height: 12),
              if (rows.isEmpty)
                MessageView(icon: Icons.groups_outlined, title: s.t('noAttendees'), body: s.t('noAttendeesBody'))
              else
                for (final a in rows) Padding(padding: const EdgeInsets.only(bottom: 10), child: AttendeeTile(record: a, showEvent: true)),
            ],
          ),
        ),
      ),
    );
  }
}

/// All / Checked in / Awaiting arrival, as the website's state filter.
class AttendeeFilterBar extends StatelessWidget {
  const AttendeeFilterBar({super.key, required this.value, required this.onChanged});
  final AttendeeFilter value;
  final ValueChanged<AttendeeFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final f in AttendeeFilter.values)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              key: ValueKey('attendee-filter-${f.name}'),
              label: Text(s.t('attendeeFilter_${f.name}')),
              selected: value == f,
              onSelected: (_) => onChanged(f),
            ),
          ),
      ]),
    );
  }
}

/// One ticket holder: name, event, tier, ticket code, seat and gate status.
class AttendeeTile extends StatelessWidget {
  const AttendeeTile({super.key, required this.record, this.showEvent = false});
  final AttendeeRecord record;
  final bool showEvent;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final a = record;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(a.holderName, style: const TextStyle(fontWeight: FontWeight.w700))),
          StatusChip(s.t(a.checkedIn ? 'attendeeAdmitted' : 'attendeeConfirmed'), tone: a.checkedIn ? Tone.success : Tone.neutral, dot: true),
        ]),
        if (showEvent) ...[
          const SizedBox(height: 2),
          Text(a.eventTitle, style: TextStyle(fontSize: 12.5, color: c.body)),
        ],
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          StatusChip(a.tierName, tone: Tone.info),
          Text(a.code, style: AppTheme.mono(size: 11, color: c.muted)),
        ]),
        const SizedBox(height: 6),
        Text(a.seat ?? s.t('generalAccess'), style: TextStyle(fontSize: 12, color: c.muted)),
      ]),
    );
  }
}

/// "Export CSV": the list as CSV text through Android's share sheet.
Future<void> exportAttendees(BuildContext context, List<AttendeeRecord> rows) =>
    shareText(context, AttendeeRecord.toCsv(rows), subject: context.tr('attendeesBookings'));
