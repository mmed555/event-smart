import '../../core/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../widgets/common.dart';

class BookingConfirmedScreen extends StatelessWidget {
  const BookingConfirmedScreen({super.key, required this.booking});
  final Booking? booking;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final b = booking;
    return Scaffold(
      backgroundColor: context.colors.card,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 40, 22, 24),
          children: [
            Center(
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(color: context.colors.successBg, shape: BoxShape.circle),
                child: Icon(Icons.check_rounded, size: 40, color: context.colors.success),
              ),
            ),
            const SizedBox(height: 16),
            Text(s.t('youreGoing'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
            if (b != null) ...[
              const SizedBox(height: 8),
              Text(s.t('bookingDone', {'n': b.tickets.length, 'event': b.eventTitle}),
                  textAlign: TextAlign.center, style: TextStyle(color: context.colors.muted, height: 1.5)),
              const SizedBox(height: 10),
              Center(child: StatusChip(b.code)),
              const SizedBox(height: 20),
              for (final t in b.tickets)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    padding: const EdgeInsets.all(12),
                    onTap: () => context.push('/a/ticket/${t.id}'),
                    child: Row(children: [
                      const Icon(Icons.qr_code_2, size: 30),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t.code, style: AppTheme.mono(size: 13)),
                          Text('${t.holderName} · ${t.ticketTypeName}', style: TextStyle(fontSize: 12, color: context.colors.muted)),
                        ]),
                      ),
                    ]),
                  ),
                ),
            ],
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: context.colors.successBg, borderRadius: BorderRadius.circular(12)),
              child: Text(s.t('savedOffline'), style: TextStyle(fontSize: 12.5, color: context.colors.successText)),
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: () => context.go('/a/tickets'), child: Text(s.t('viewTickets'))),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: () => context.go('/a/home'), child: Text(s.t('backHome'))),
          ],
        ),
      ),
    );
  }
}
