import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../models/event.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// The website's `EventCard`: a 16:10 cover with the category, the AI match
/// and the heart over it, then date, title, venue, price and seats left.
/// [width] makes it a card in a horizontal list.
class EventCard extends ConsumerWidget {
  const EventCard({super.key, required this.event, this.width, this.showFeatured = true});
  final EventItem event;
  final double? width;
  final bool showFeatured;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final c = context.colors;
    final lang = s.locale.languageCode;
    final left = event.remaining;
    final saved = ref.watch(favoritesProvider).valueOrNull?.contains(event.id) ?? false;

    return SizedBox(
      width: width,
      child: AppCard(
        padding: EdgeInsets.zero,
        onTap: () => context.push('/a/event/${event.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          AspectRatio(
            aspectRatio: 16 / 10,
            child: Stack(fit: StackFit.expand, children: [
              EventThumb(seed: event.id, imageUrl: event.imageUrl, size: double.infinity, radius: 0),
              PositionedDirectional(
                top: 10,
                start: 10,
                end: 52,
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  _OverlayPill(label: categoryLabel(event.category, lang), color: c.hero.withValues(alpha: 0.8), textColor: c.onHero),
                  if (event.matchScore != null)
                    _OverlayPill(
                      label: s.t('match', {'n': (event.matchScore! * 100).round()}),
                      color: c.aiFill.withValues(alpha: 0.9),
                      textColor: c.onPrimary,
                      icon: Icons.auto_awesome,
                    ),
                ]),
              ),
              PositionedDirectional(top: 8, end: 8, child: FavoriteButton(eventId: event.id, saved: saved)),
              if (showFeatured && event.featured)
                PositionedDirectional(
                  bottom: 10,
                  start: 10,
                  child: _OverlayPill(label: s.t('featured'), color: c.warningFill.withValues(alpha: 0.92), textColor: c.onPrimary),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.calendar_today_outlined, size: 14, color: c.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(eventDate(event.startsAt, event.endsAt, lang),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.muted)),
                ),
              ]),
              const SizedBox(height: 6),
              Text(event.localTitle(lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Row(children: [
                Icon(Icons.place_outlined, size: 14, color: c.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('${event.venue}, ${cityLabel(event.city, lang)}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.muted)),
                ),
              ]),
              const SizedBox(height: 10),
              Divider(height: 1, color: c.border),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: Text(money(event.minPrice, freeLabel: s.t('free')), style: AppTheme.mono(size: 15, weight: FontWeight.w700)),
                ),
                if (event.ticketTypes.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: left <= 20 ? c.dangerBg : c.neutralBg, borderRadius: BorderRadius.circular(6)),
                    child: Text(
                      left <= 0 ? s.t('soldOut') : s.t('seatsLeft', {'n': left}),
                      style: TextStyle(fontSize: 11, fontWeight: left <= 20 ? FontWeight.w700 : FontWeight.w600, color: left <= 20 ? c.dangerText : c.body),
                    ),
                  ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _OverlayPill extends StatelessWidget {
  const _OverlayPill({required this.label, required this.color, required this.textColor, this.icon});
  final String label;
  final Color color;
  final Color textColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadii.sm)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 12, color: textColor), const SizedBox(width: 4)],
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textColor))),
        ]),
      );
}

/// The heart over an event cover: saves the event for the signed-in attendee.
class FavoriteButton extends ConsumerWidget {
  const FavoriteButton({super.key, required this.eventId, required this.saved, this.onDark = true});
  final String eventId;
  final bool saved;
  final bool onDark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: context.tr(saved ? 'removeFromSaved' : 'saveEvent'),
      child: GestureDetector(
        key: ValueKey('fav-$eventId'),
        behavior: HitTestBehavior.opaque,
        onTap: () async {
          try {
            await ref.read(favoritesProvider.notifier).toggle(eventId);
          } catch (e) {
            if (context.mounted) showError(context, e);
          }
        },
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: c.onHero.withValues(alpha: 0.92),
            shape: BoxShape.circle,
            boxShadow: AppShadows.card(c),
          ),
          child: Icon(saved ? Icons.favorite : Icons.favorite_border, size: 18, color: saved ? c.danger : c.hero.withValues(alpha: 0.5)),
        ),
      ),
    );
  }
}
