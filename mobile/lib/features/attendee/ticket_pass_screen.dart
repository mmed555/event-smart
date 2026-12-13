import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/calendar.dart';
import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/links.dart';
import '../../core/share.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'tickets_screen.dart';

/// Reads the ticket from "my bookings", which falls back to the on-device
/// copy when offline — so the pass opens at the gate without internet.
class TicketPassScreen extends ConsumerWidget {
  const TicketPassScreen({super.key, required this.ticketId});
  final String ticketId;

  Future<void> _confirmCancel(BuildContext context, WidgetRef ref, Booking booking) async {
    final s = context.s;
    final yes = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.t('cancelBookingQ'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(s.t('cancelBody'), style: TextStyle(color: context.colors.body, height: 1.5)),
            const SizedBox(height: 14),
            AppCard(
              child: Column(children: [
                _row(context, s.t('booking'), Text(booking.code, style: AppTheme.mono(size: 13))),
                const SizedBox(height: 6),
                _row(context, s.t('refund'), Text(money(booking.tickets.where((t) => t.status == TicketStatus.confirmed).fold<int>(0, (a, t) => a + t.price)), style: AppTheme.mono(size: 13, color: context.colors.successText))),
              ]),
            ),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('keepBooking')))),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: context.colors.dangerFill),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(s.t('cancelBooking')),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
    if (yes != true) return;
    try {
      await ref.read(myBookingsProvider.notifier).cancelBooking(booking.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('bookingCancelled'))));
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  static Widget _row(BuildContext context, String label, Widget value) => Row(children: [
        Text(label, style: TextStyle(color: context.colors.muted, fontSize: 13)),
        const SizedBox(width: 12),
        Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: value)),
      ]);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(myBookingsProvider);

    return Scaffold(
      backgroundColor: context.colors.hero,
      appBar: AppBar(
        backgroundColor: context.colors.hero,
        foregroundColor: context.colors.onHero,
        title: Text(s.t('ticketPass')),
        actions: [
          if (async.valueOrNull?.fromCache == true)
            const Padding(padding: EdgeInsetsDirectional.only(end: 14), child: Icon(Icons.cloud_off, size: 20)),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(myBookingsProvider)),
        data: (state) {
          final found = state.findTicket(ticketId);
          if (found == null) {
            return MessageView(icon: Icons.confirmation_number_outlined, title: s.t('noTickets'), body: '');
          }
          final (:booking, :ticket) = found;
          final active = ticket.status == TicketStatus.confirmed;
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: ColoredBox(
                  color: context.colors.card,
                  child: Column(children: [
                    Container(
                      width: double.infinity,
                      color: context.colors.aiFill,
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Eviq Pass · ${ticket.ticketTypeName}', style: TextStyle(color: context.colors.onPrimary.withValues(alpha: 0.8), fontSize: 12)),
                        const SizedBox(height: 4),
                        Text(booking.eventTitle,
                            style: TextStyle(color: context.colors.onPrimary, fontSize: 20, fontWeight: FontWeight.w700)),
                        Text('${eventDate(booking.eventStartsAt, booking.eventStartsAt, s.locale.languageCode)} · ${booking.venue}, ${booking.city}',
                            style: TextStyle(color: context.colors.onPrimary.withValues(alpha: 0.88), fontSize: 12)),
                      ]),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(22),
                      child: Opacity(
                        opacity: active ? 1 : 0.25,
                        child: QrImageView(
                          data: ticket.qrToken.isEmpty ? ticket.code : ticket.qrToken,
                          size: 220,
                          backgroundColor: context.colors.qrBackground,
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(children: [
                        _row(context, s.t('attendee'), Text(ticket.holderName, style: const TextStyle(fontWeight: FontWeight.w600))),
                        const SizedBox(height: 8),
                        _row(context, s.t('status'), StatusChip(s.t('st_${ticket.status.name}'), tone: toneForTicket(ticket.status))),
                        const SizedBox(height: 8),
                        _row(context, s.t('ticketType'), Text('${ticket.ticketTypeName} — ${money(ticket.price, freeLabel: s.t('free'))}')),
                        const SizedBox(height: 8),
                        _row(context, s.t('booking'), Text(booking.code, style: AppTheme.mono(size: 12.5))),
                        const SizedBox(height: 8),
                        _row(context, s.t('ticketId'), Text(ticket.code, style: AppTheme.mono(size: 13))),
                        if (ticket.gate != null && ticket.gate!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _row(context, s.t('gate'), Text(ticket.gate!, style: AppTheme.mono(size: 13))),
                        ],
                        if (ticket.seat != null && ticket.seat!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _row(context, s.t('seat'), Text(ticket.seat!, style: AppTheme.mono(size: 13))),
                        ],
                        const SizedBox(height: 12),
                        Row(children: [
                          Icon(Icons.shield_outlined, size: 14, color: context.colors.muted),
                          const SizedBox(width: 6),
                          Expanded(child: Text(s.t('antiReplay'), style: TextStyle(fontSize: 11.5, color: context.colors.muted))),
                        ]),
                      ]),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: AppButton(
                    key: const ValueKey('add-to-calendar'),
                    label: s.t('addToCalendar'),
                    icon: Icons.event_outlined,
                    variant: AppButtonVariant.outline,
                    expand: true,
                    onPressed: () => openLink(
                      context,
                      calendarLink(
                        title: booking.eventTitle,
                        start: booking.eventStartsAt,
                        location: '${booking.venue}, ${booking.city}',
                        details: '${s.t('ticketId')}: ${ticket.code}',
                      ).toString(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Builder(
                    builder: (btn) => AppButton(
                      key: const ValueKey('share-ticket'),
                      label: s.t('shareTicket'),
                      icon: Icons.share_outlined,
                      variant: AppButtonVariant.outline,
                      expand: true,
                      onPressed: () => shareText(
                        btn,
                        s.t('shareTicketText', {
                          'title': booking.eventTitle,
                          'date': eventDate(booking.eventStartsAt, booking.eventStartsAt, s.locale.languageCode),
                          'venue': '${booking.venue}, ${booking.city}',
                          'code': ticket.code,
                        }),
                        subject: booking.eventTitle,
                      ),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              if (booking.canCancel && !state.fromCache)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.colors.onHeroDanger,
                    side: BorderSide(color: context.colors.heroRaised),
                  ),
                  onPressed: () => _confirmCancel(context, ref, booking),
                  child: Text(s.t('cancelBooking')),
                ),
            ],
          );
        },
      ),
    );
  }
}
