import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'checkout_screen.dart';

Tone toneForTicket(TicketStatus s) => switch (s) {
      TicketStatus.confirmed => Tone.success,
      TicketStatus.reserved => Tone.warning,
      TicketStatus.used => Tone.neutral,
      TicketStatus.cancelled => Tone.danger,
    };

Tone toneForBooking(BookingStatus s) => switch (s) {
      BookingStatus.confirmed => Tone.success,
      BookingStatus.pending => Tone.warning,
      BookingStatus.completed => Tone.neutral,
      BookingStatus.cancelled => Tone.danger,
    };

/// Website "My Bookings & Tickets": tabs All / Upcoming / Past, a banner for
/// unpaid bookings, and one expandable card per booking.
class TicketsScreen extends ConsumerWidget {
  const TicketsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final c = context.colors;
    final async = ref.watch(myBookingsProvider);

    return DefaultTabController(
      length: 3,
      initialIndex: 1,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t('myTickets')),
          bottom: TabBar(tabs: [Tab(text: s.t('all')), Tab(text: s.t('upcoming')), Tab(text: s.t('past'))]),
        ),
        body: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => MessageView.error(context, e, () => ref.invalidate(myBookingsProvider)),
          data: (state) {
            final pending = state.bookings.where((b) => b.status == BookingStatus.pending).toList();
            Widget list(List<Booking> items) => items.isEmpty
                ? MessageView(
                    icon: Icons.confirmation_number_outlined,
                    title: s.t('noTickets'),
                    body: s.t('noTicketsBody'),
                    actionLabel: s.t('exploreEvents'),
                    onAction: () => context.go('/a/explore'),
                  )
                : RefreshIndicator(
                    onRefresh: () => ref.read(myBookingsProvider.notifier).reload(),
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, i) => _BookingCard(key: ValueKey('booking-${items[i].id}'), booking: items[i]),
                    ),
                  );

            return Column(children: [
              if (state.fromCache) const OfflineBanner(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.t('walletTitle'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900, color: c.ink)),
                    const SizedBox(height: 2),
                    Text(s.t('walletSubtitle'), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted)),
                  ]),
                ),
              ),
              if (pending.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Container(
                    key: const ValueKey('payment-pending'),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: c.warningBg, borderRadius: BorderRadius.circular(AppRadii.md)),
                    child: Row(children: [
                      Icon(Icons.schedule, color: c.warningText, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(s.t('paymentPending'), style: TextStyle(fontWeight: FontWeight.w800, color: c.warningText)),
                          Text(s.t('paymentPendingBody'), style: TextStyle(fontSize: 12.5, color: c.warningText)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              Expanded(
                child: TabBarView(children: [
                  list(state.bookings),
                  list(state.bookings.where((b) => b.isUpcoming).toList()),
                  list(state.bookings.where((b) => !b.isUpcoming).toList()),
                ]),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _BookingCard extends StatefulWidget {
  const _BookingCard({super.key, required this.booking});
  final Booking booking;

  @override
  State<_BookingCard> createState() => _BookingCardState();
}

class _BookingCardState extends State<_BookingCard> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final booking = widget.booking;
    final pending = booking.status == BookingStatus.pending;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            EventThumb(seed: booking.eventId, size: 64, radius: AppRadii.md),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                InkWell(
                  onTap: () => context.push('/a/event/${booking.eventId}'),
                  child: Text(booking.eventTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 2),
                Text('${eventDate(booking.eventStartsAt, booking.eventStartsAt, s.locale.languageCode)} · ${booking.code}',
                    style: AppTheme.mono(size: 11, weight: FontWeight.w500, color: c.muted)),
                const SizedBox(height: 4),
                Row(children: [
                  Flexible(
                    child: Text('${s.t('ticketCountN', {'n': booking.tickets.length})} · ${money(booking.total, freeLabel: s.t('free'))}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall?.copyWith(color: c.body, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            StatusChip(s.t('st_${booking.status.name}'), tone: toneForBooking(booking.status), dot: true),
            if (pending)
              AppButton(
                key: ValueKey('pay-${booking.id}'),
                label: s.t('payNow'),
                size: AppButtonSize.sm,
                icon: Icons.credit_card,
                onPressed: () => context.push('/a/checkout', extra: CheckoutArgs.resume(booking)),
              ),
            AppButton(
              key: ValueKey('toggle-${booking.id}'),
              label: s.t(_open ? 'hideTickets' : 'showTickets'),
              size: AppButtonSize.sm,
              variant: AppButtonVariant.ghost,
              icon: _open ? Icons.expand_less : Icons.expand_more,
              onPressed: () => setState(() => _open = !_open),
            ),
          ]),
          if (_open) ...[
            const Divider(height: 20),
            for (final t in booking.tickets)
              ListTile(
                key: ValueKey('ticket-${t.id}'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(Icons.qr_code_2, color: pending ? c.border : c.primary),
                title: Text(t.code, style: AppTheme.mono(size: 12.5)),
                subtitle: Text('${t.holderName} · ${t.ticketTypeName}'),
                trailing: StatusChip(s.t(pending ? 'st_reserved' : 'st_${t.status.name}'), tone: pending ? Tone.warning : toneForTicket(t.status)),
                // Unpaid tickets have no QR yet.
                onTap: pending ? null : () => context.push('/a/ticket/${t.id}'),
              ),
          ],
          // Attended (a ticket was scanned): the event page offers the review.
          if (!booking.isUpcoming && booking.tickets.any((t) => t.status == TicketStatus.used))
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () => context.push('/a/event/${booking.eventId}'),
                icon: const Icon(Icons.star_outline_rounded, size: 18),
                label: Text(s.t('rateEvent')),
              ),
            ),
        ],
      ),
    );
  }
}
