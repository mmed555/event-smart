import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/share.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../models/event.dart';
import '../../models/user.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../reviews/rating_widgets.dart';
import 'checkout_screen.dart';
import 'event_card.dart';

class EventDetailsScreen extends ConsumerStatefulWidget {
  const EventDetailsScreen({super.key, required this.eventId});
  final String eventId;

  @override
  ConsumerState<EventDetailsScreen> createState() => _EventDetailsScreenState();
}

class _EventDetailsScreenState extends ConsumerState<EventDetailsScreen> {
  static const maxPerBooking = 6;
  final Map<String, int> _qty = {};
  final Map<String, int> _waitlist = {};

  int get _count => _qty.values.fold(0, (a, b) => a + b);

  /// Ended events can't be booked any more, only reviewed.
  static bool _ended(EventItem e) => e.endsAt.isBefore(DateTime.now());

  /// `09:00 – 18:00` from the event's first start and last end.
  static String _timeRange(EventItem e) {
    String hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return '${hm(e.startsAt)} – ${hm(e.endsAt)}';
  }

  int _total(EventItem e) =>
      e.ticketTypes.fold(0, (sum, t) => sum + t.price * (_qty[t.id] ?? 0));

  Future<void> _joinWaitlist(TicketType type) async {
    try {
      final pos = await ref.read(eventRepositoryProvider).joinWaitingList(widget.eventId, type.id);
      setState(() => _waitlist[type.id] = pos);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final lang = s.locale.languageCode;
    final async = ref.watch(eventProvider(widget.eventId));
    final saved = ref.watch(favoritesProvider).valueOrNull?.contains(widget.eventId) ?? false;

    return Scaffold(
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => SafeArea(child: MessageView.error(context, e, () => ref.invalidate(eventProvider(widget.eventId)))),
        data: (event) => CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 200,
              backgroundColor: context.colors.hero,
              foregroundColor: context.colors.onHero,
              actions: [
                // Android's share sheet: title, date, place.
                Builder(
                  builder: (btn) => IconButton(
                    key: const ValueKey('share-event'),
                    tooltip: context.tr('shareEvent'),
                    icon: const Icon(Icons.share_outlined),
                    onPressed: () => shareText(
                      btn,
                      '${s.t('shareEventText', {
                            'title': event.localTitle(lang),
                            'date': eventDate(event.startsAt, event.endsAt, lang),
                            'venue': '${event.venue}, ${cityLabel(event.city, lang)}',
                          })}\n${s.t('eventShareLinkLine')}',
                      subject: event.localTitle(lang),
                    ),
                  ),
                ),
                if (ref.watch(authControllerProvider).user?.role == UserRole.attendee)
                  Padding(padding: const EdgeInsetsDirectional.only(end: 12), child: Center(child: FavoriteButton(eventId: event.id, saved: saved))),
              ],
              flexibleSpace: FlexibleSpaceBar(
                titlePadding: const EdgeInsetsDirectional.only(start: 56, bottom: 14, end: 16),
                title: Text(event.localTitle(lang), maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.colors.onHero)),
                background: Stack(fit: StackFit.expand, children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [context.colors.heroTop, context.colors.hero],
                      ),
                    ),
                  ),
                  if (event.imageUrl != null) Image.network(event.imageUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, context.colors.hero.withValues(alpha: 0.85)],
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(18),
              sliver: SliverList.list(
                children: [
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    StatusChip(categoryLabel(event.category, lang), tone: Tone.dark),
                    if (event.isMultiDay) StatusChip(s.t('multiDayConference'), tone: Tone.info),
                    if (event.matchScore != null)
                      StatusChip(s.t('match', {'n': (event.matchScore! * 100).round()}), tone: Tone.ai),
                  ]),
                  const SizedBox(height: 14),
                  Text(event.localTitle(lang), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.25)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: _InfoBox(
                        icon: Icons.calendar_today_outlined,
                        title: eventDate(event.startsAt, event.endsAt, lang),
                        subtitle: _timeRange(event),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: _InfoBox(icon: Icons.place_outlined, title: event.venue, subtitle: cityLabel(event.city, lang))),
                  ]),
                  const SizedBox(height: 10),
                  AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: context.colors.primarySoft,
                        child: Text(event.organizerName.isEmpty ? '' : event.organizerName.characters.first,
                            style: TextStyle(fontWeight: FontWeight.w800, color: context.colors.primaryDark)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(s.t('organizedBy'), style: TextStyle(fontSize: 11.5, color: context.colors.muted)),
                          Text(event.organizerName, style: const TextStyle(fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  Text(s.t('about'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 6),
                  Text(event.localDescription(lang), style: TextStyle(color: context.colors.body, height: 1.55)),
                  if (event.agenda.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(s.t('eventSchedule'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 10),
                    for (final item in event.agenda) _AgendaRow(item: item),
                  ],
                  if (event.speakers.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(s.t('speakersTitle'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 2),
                    Text(s.t('speakersHint'), style: TextStyle(fontSize: 12.5, color: context.colors.muted)),
                    const SizedBox(height: 10),
                    for (final sp in event.speakers) _SpeakerRow(eventId: event.id, speaker: sp, lang: lang),
                  ],
                  if (event.sponsors.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(s.t('sponsorsTitle'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: [for (final sp in event.sponsors) StatusChip(sp.name, tone: Tone.neutral)]),
                  ],
                  const SizedBox(height: 20),
                  Text(s.t('venueLocation'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 10),
                  AppCard(
                    child: Row(children: [
                      Icon(Icons.place_outlined, color: context.colors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(event.venue, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(event.address ?? cityLabel(event.city, lang), style: TextStyle(fontSize: 12.5, color: context.colors.muted)),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  _EventReviews(event: event),
                  const SizedBox(height: 22),
                  if (_ended(event))
                    Row(children: [
                      Icon(Icons.event_busy_outlined, size: 18, color: context.colors.muted),
                      const SizedBox(width: 8),
                      Text(s.t('eventEnded'), style: TextStyle(color: context.colors.muted)),
                    ])
                  else ...[
                    Row(children: [
                      Expanded(child: Text(s.t('selectTickets'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                      if (event.ticketTypes.isNotEmpty) StatusChip(s.t('seatsLeft', {'n': event.remaining}), tone: event.remaining <= 20 ? Tone.danger : Tone.neutral),
                    ]),
                    const SizedBox(height: 2),
                    Text(s.t('selectQtyPerTier'), style: TextStyle(fontSize: 12.5, color: context.colors.muted)),
                    const SizedBox(height: 10),
                    for (final type in event.ticketTypes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _TicketTypeCard(
                          type: type,
                          quantity: _qty[type.id] ?? 0,
                          waitlistPosition: _waitlist[type.id],
                          canAddMore: _count < maxPerBooking,
                          onChanged: (q) => setState(() => _qty[type.id] = q),
                          onJoinWaitlist: () => _joinWaitlist(type),
                        ),
                      ),
                  ],
                  const SizedBox(height: 80),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: async.maybeWhen<Widget?>(
        data: (event) => _ended(event) ? null : SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
            decoration: BoxDecoration(color: context.colors.card, border: Border(top: BorderSide(color: context.colors.border))),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${s.t('ticketsCount', {'n': _count})} · ${s.t('serverCalculated')}',
                          style: TextStyle(fontSize: 11.5, color: context.colors.muted)),
                      Text(money(_total(event), freeLabel: s.t('free')), style: AppTheme.mono(size: 20)),
                    ],
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(140, 48)),
                  onPressed: _count == 0
                      ? null
                      : () => context.push('/a/checkout', extra: CheckoutArgs(event: event, quantities: Map.of(_qty))),
                  child: Text(s.t('checkout')),
                ),
              ],
            ),
          ),
        ),
        orElse: () => null,
      ),
    );
  }
}

class _AgendaRow extends StatelessWidget {
  const _AgendaRow({required this.item});
  final AgendaItem item;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    String hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final time = item.time ?? (item.startsAt == null ? '' : '${hm(item.startsAt!)}${item.endsAt == null ? '' : ' - ${hm(item.endsAt!)}'}');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (time.isNotEmpty) Text(time, style: AppTheme.mono(size: 12, color: c.primaryDark)),
            if (item.room != null) ...[
              const SizedBox(width: 8),
              Flexible(child: StatusChip(item.room!, tone: Tone.neutral)),
            ],
          ]),
          const SizedBox(height: 6),
          Text(item.title, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.3)),
          if (item.speaker != null)
            Padding(padding: const EdgeInsets.only(top: 4), child: Text('${s.t('speakerColon')} ${item.speaker}', style: TextStyle(fontSize: 12.5, color: c.muted))),
        ]),
      ),
    );
  }
}

class _SpeakerRow extends StatelessWidget {
  const _SpeakerRow({required this.eventId, required this.speaker, required this.lang});
  final String eventId;
  final Speaker speaker;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final role = [speaker.localRole(lang), speaker.localCompany(lang)].whereType<String>().join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        key: ValueKey('speaker-${speaker.id}'),
        onTap: () => context.push('/a/event/$eventId/speaker/${speaker.id}'),
        child: Row(children: [
          SpeakerAvatar(speaker: speaker, radius: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(speaker.localName(lang), style: const TextStyle(fontWeight: FontWeight.w700)),
              if (role.isNotEmpty) Text(role, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.muted)),
            ]),
          ),
          Icon(Icons.chevron_right, color: c.muted),
        ]),
      ),
    );
  }
}

/// A speaker's photo, or their initial when there is none.
class SpeakerAvatar extends StatelessWidget {
  const SpeakerAvatar({super.key, required this.speaker, this.radius = 24});
  final Speaker speaker;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final initial = speaker.name.replaceAll(RegExp(r'^(Eng|Dr)\.?\s*'), '').characters.firstOrNull ?? '';
    return CircleAvatar(
      radius: radius,
      backgroundColor: c.primarySoft,
      foregroundImage: speaker.photoUrl == null ? null : NetworkImage(speaker.photoUrl!),
      onForegroundImageError: speaker.photoUrl == null ? null : (_, __) {},
      child: Text(initial, style: TextStyle(fontWeight: FontWeight.w800, color: c.primaryDark, fontSize: radius * 0.8)),
    );
  }
}

class _InfoBox extends StatelessWidget {
  const _InfoBox({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: context.colors.primary),
            const SizedBox(height: 6),
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: context.colors.muted, fontSize: 11.5)),
          ],
        ),
      );
}

class _TicketTypeCard extends StatelessWidget {
  const _TicketTypeCard({
    required this.type,
    required this.quantity,
    required this.waitlistPosition,
    required this.canAddMore,
    required this.onChanged,
    required this.onJoinWaitlist,
  });

  final TicketType type;
  final int quantity;
  final int? waitlistPosition;
  final bool canAddMore;
  final ValueChanged<int> onChanged;
  final VoidCallback onJoinWaitlist;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final freeLabel = s.t('free');

    if (type.soldOut) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text(type.name, style: TextStyle(fontWeight: FontWeight.w600, color: context.colors.muted))),
              StatusChip(s.t('soldOut'), tone: Tone.danger),
            ]),
            Text(money(type.price, freeLabel: freeLabel),
                style: AppTheme.mono(size: 13, color: context.colors.muted).copyWith(decoration: TextDecoration.lineThrough)),
            const SizedBox(height: 10),
            if (waitlistPosition != null)
              StatusChip(s.t('onWaitlist', {'n': waitlistPosition!}), tone: Tone.info)
            else
              OutlinedButton.icon(
                onPressed: onJoinWaitlist,
                icon: const Icon(Icons.person_add_alt, size: 18),
                label: Text(s.t('joinWaitlist')),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
              ),
          ],
        ),
      );
    }

    return AppCard(
      borderColor: quantity > 0 ? context.colors.primary : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(type.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(money(type.price, freeLabel: freeLabel), style: AppTheme.mono(size: 13)),
                Text(
                  [
                    if (type.remaining <= 25) s.t('left', {'n': type.remaining}),
                    type.cancellable ? s.t('cancellable') : s.t('nonCancellable'),
                  ].join(' · '),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: type.remaining <= 25 ? context.colors.warningText : context.colors.muted,
                  ),
                ),
                for (final perk in type.perks)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Row(children: [
                      Icon(Icons.check_circle, size: 13, color: context.colors.success),
                      const SizedBox(width: 6),
                      Expanded(child: Text(perk, style: TextStyle(fontSize: 12, color: context.colors.body))),
                    ]),
                  ),
              ],
            ),
          ),
          IconButton.outlined(
            tooltip: '−',
            onPressed: quantity > 0 ? () => onChanged(quantity - 1) : null,
            icon: const Icon(Icons.remove, size: 18),
          ),
          SizedBox(width: 28, child: Text('$quantity', textAlign: TextAlign.center, style: AppTheme.mono(size: 15))),
          IconButton.outlined(
            tooltip: '+',
            onPressed: canAddMore && quantity < type.remaining ? () => onChanged(quantity + 1) : null,
            icon: const Icon(Icons.add, size: 18),
          ),
        ],
      ),
    );
  }
}

/// Average, recent reviews, the attendee's own review, and "Rate this event"
/// when the server says they may (they checked in and have not reviewed yet).
class _EventReviews extends ConsumerWidget {
  const _EventReviews({required this.event});
  final EventItem event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(eventRatingsProvider(event.id));
    return async.when(
      loading: () => const SizedBox.shrink(),
      // Reviews are secondary here; a failure must not hide the event.
      error: (_, __) => const SizedBox.shrink(),
      // Nothing to show or do yet (e.g. an upcoming event): keep the page short.
      data: (summary) => summary.count == 0 && !summary.canReview && summary.mine == null
          ? const SizedBox.shrink()
          : ReviewSummaryCard(
        title: s.t('ratingsReviews'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ReviewList(summary: summary, limit: 3, excludeId: summary.mine?.id),
          if (summary.mine != null) ...[
            const Divider(height: 18),
            Text(s.t('yourReview'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.colors.link)),
            ReviewTile(review: summary.mine!),
          ],
          if (summary.canReview) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              key: const ValueKey('rate-event'),
              icon: const Icon(Icons.star_rounded),
              label: Text(s.t('rateEvent')),
              onPressed: () async {
                final posted = await showReviewSheet(
                  context,
                  title: s.t('rateEventTitle', {'event': event.title}),
                  hint: s.t('rateEventHint'),
                  onSubmit: (rating, comment) =>
                      ref.read(reviewRepositoryProvider).reviewEvent(event.id, rating: rating, comment: comment),
                );
                if (!posted) return;
                ref.invalidate(eventRatingsProvider(event.id));
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('reviewThanks'))));
              },
            ),
          ],
        ]),
      ),
    );
  }
}

