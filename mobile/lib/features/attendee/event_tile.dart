import '../../core/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../models/event.dart';
import '../../widgets/common.dart';

class EventTile extends StatelessWidget {
  const EventTile({super.key, required this.event});
  final EventItem event;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return AppCard(
      padding: const EdgeInsets.all(10),
      onTap: () => context.push('/a/event/${event.id}'),
      child: Row(
        children: [
          EventThumb(seed: event.id, imageUrl: event.imageUrl, size: 60),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(eventDate(event.startsAt, event.endsAt, s.locale.languageCode),
                    style: TextStyle(fontSize: 11.5, color: context.colors.primaryDark, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(event.localTitle(s.locale.languageCode), maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                const SizedBox(height: 2),
                Text('${event.venue}, ${cityLabel(event.city, s.locale.languageCode)}', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: context.colors.muted)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(money(event.minPrice, freeLabel: s.t('free')),
                        style: AppTheme.mono(size: 12.5, color: event.minPrice == 0 ? context.colors.successText : context.colors.ink)),
                    if (event.matchScore != null) ...[
                      StatusChip(s.t('match', {'n': (event.matchScore! * 100).round()}), tone: Tone.ai),
                    ],
                    Text(s.t('viewDetails'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: context.colors.link)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
