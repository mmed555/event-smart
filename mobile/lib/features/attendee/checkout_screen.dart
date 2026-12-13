import 'dart:async';

import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../models/event.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

class CheckoutArgs {
  const CheckoutArgs({required EventItem this.event, required this.quantities}) : resume = null;

  /// Pays a booking that is already held (the wallet's "Pay now"): no new hold is made.
  const CheckoutArgs.resume(Booking this.resume)
      : event = null,
        quantities = const {};

  final EventItem? event;
  final Map<String, int> quantities;
  final Booking? resume;

  String get eventId => event?.id ?? resume!.eventId;
  String get title => event?.title ?? resume!.eventTitle;
  DateTime get startsAt => event?.startsAt ?? resume!.eventStartsAt;
  DateTime get endsAt => event?.endsAt ?? resume!.eventStartsAt;
  String get venue => event?.venue ?? resume!.venue;
}

/// 1. On open: create a PENDING booking -> the server holds the seats.
/// 2. The attendee types one name per ticket.
/// 3. Pay (simulated) -> CONFIRMED booking with signed QR tokens.
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key, required this.args});
  final CheckoutArgs? args;

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  Booking? _pending;
  Object? _error;
  bool _paying = false;
  final List<TextEditingController> _names = [];
  Timer? _timer;
  Duration _left = Duration.zero;

  @override
  void initState() {
    super.initState();
    if (widget.args != null) _hold();
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _hold() async {
    setState(() => _error = null);
    try {
      final args = widget.args!;
      final booking = args.resume ?? await ref.read(bookingRepositoryProvider).createBooking(args.eventId, args.quantities);
      if (!mounted) return;
      final myName = ref.read(authControllerProvider).user?.name ?? '';
      _names
        ..clear()
        ..addAll(List.generate(booking.tickets.length, (i) => TextEditingController(text: i == 0 ? myName : '')));
      setState(() => _pending = booking);
      _startTimer(booking.expiresAt);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _startTimer(DateTime? until) {
    if (until == null) return;
    void tick() {
      final left = until.difference(DateTime.now());
      if (left.isNegative) {
        _timer?.cancel();
        if (!mounted) return;
        showError(context, context.tr('holdExpired'));
        context.pop();
        return;
      }
      setState(() => _left = left);
    }

    tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  Future<void> _pay() async {
    final names = _names.map((c) => c.text.trim()).toList();
    if (names.any((n) => n.isEmpty)) {
      showError(context, context.tr('required'));
      return;
    }
    setState(() => _paying = true);
    try {
      final confirmed = await ref.read(bookingRepositoryProvider).pay(_pending!.id, names);
      _timer?.cancel();
      ref.invalidate(myBookingsProvider);
      ref.invalidate(eventProvider(confirmed.eventId));
      if (mounted) context.go('/a/confirmed', extra: confirmed);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final args = widget.args;
    if (args == null) {
      // Opened without data (e.g. after an app restart): go back to events.
      return Scaffold(appBar: AppBar(), body: MessageView(icon: Icons.event_busy, title: s.t('couldNotLoad'), body: ''));
    }

    final booking = _pending;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('checkout')),
        actions: [
          if (booking != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 14),
              child: Center(child: StatusChip(clock(_left), tone: Tone.warning)),
            ),
        ],
      ),
      body: _error != null
          ? MessageView.error(context, _error!, _hold)
          : booking == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    AppCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        EventThumb(seed: args.eventId),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(args.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text('${eventDate(args.startsAt, args.endsAt, s.locale.languageCode)} · ${args.venue}',
                                style: TextStyle(fontSize: 12, color: context.colors.muted)),
                          ]),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.t('attendeeDetails'), style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(s.t('attendeeHint'), style: TextStyle(fontSize: 12, color: context.colors.muted)),
                          const SizedBox(height: 12),
                          for (var i = 0; i < booking.tickets.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: TextField(
                                controller: _names[i],
                                textCapitalization: TextCapitalization.words,
                                decoration: InputDecoration(
                                  labelText: '${booking.tickets[i].ticketTypeName} · ${i + 1}',
                                  hintText: s.t('fullName'),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(child: Text(s.t('payment'), style: const TextStyle(fontWeight: FontWeight.w600))),
                            StatusChip(s.t('testMode')),
                          ]),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: context.colors.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: context.colors.primary, width: 1.5),
                            ),
                            child: Row(children: [
                              Icon(Icons.radio_button_checked, color: context.colors.primary, size: 20),
                              const SizedBox(width: 10),
                              Expanded(child: Text(s.t('simulatedCard'))),
                              Text('•••• 4242', style: AppTheme.mono(size: 12, color: context.colors.body)),
                            ]),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    AppCard(
                      child: Row(children: [
                        Expanded(child: Text(s.t('total'), style: const TextStyle(fontWeight: FontWeight.w600))),
                        Text(money(booking.total, freeLabel: s.t('free')), style: AppTheme.mono(size: 15)),
                      ]),
                    ),
                    const SizedBox(height: 8),
                    Text(s.t('seatsHeld'), textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: context.colors.muted)),
                  ],
                ),
      bottomNavigationBar: booking == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                child: FilledButton(
                  onPressed: _paying ? null : _pay,
                  child: _paying
                      ? SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: context.colors.onPrimary))
                      : Text(s.t('payAmount', {'amount': money(booking.total, freeLabel: s.t('free'))})),
                ),
              ),
            ),
    );
  }
}
