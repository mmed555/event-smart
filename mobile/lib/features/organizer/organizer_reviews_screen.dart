import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../reviews/rating_widgets.dart';

/// Organizer: the reviews it gave to vendors after completed service orders
/// (website `OrganizerReviewsView`, FR O24), with the vendor's answer.
class OrganizerReviewsScreen extends ConsumerWidget {
  const OrganizerReviewsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final c = context.colors;
    final async = ref.watch(organizerOrdersProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('vendorReviewsTitle'))),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(organizerOrdersProvider)),
        data: (orders) {
          final reviewed = orders.where((o) => o.review != null).toList();
          return RefreshIndicator(
            onRefresh: () => ref.refresh(organizerOrdersProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Text(s.t('organizerReviewsBody'), style: TextStyle(color: c.muted, fontSize: 12.5)),
                const SizedBox(height: 12),
                if (reviewed.isEmpty)
                  MessageView(icon: Icons.star_outline, title: s.t('noVendorReviews'), body: s.t('noVendorReviewsBody'))
                else
                  for (final o in reviewed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AppCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(child: Text(o.vendorName, style: const TextStyle(fontWeight: FontWeight.w700))),
                            Stars(o.review!.rating.toDouble(), size: 15),
                            const SizedBox(width: 6),
                            Text('${o.review!.rating} / 5', style: AppTheme.mono(size: 12, color: c.body)),
                          ]),
                          Text('${o.eventTitle} · ${eventDate(o.review!.createdAt, o.review!.createdAt, s.locale.languageCode)}',
                              style: TextStyle(fontSize: 12, color: c.muted)),
                          if (o.review!.comment.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            DecoratedBox(
                              decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(AppRadii.md), border: Border.all(color: c.border)),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text('“${o.review!.comment}”', style: TextStyle(fontSize: 12.5, color: c.body, height: 1.5)),
                              ),
                            ),
                          ],
                          if ((o.review!.reply ?? '').isNotEmpty) ...[
                            const SizedBox(height: 10),
                            DecoratedBox(
                              decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(AppRadii.md)),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(s.t('vendorResponse'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.primaryDark)),
                                  const SizedBox(height: 4),
                                  Text(o.review!.reply!, style: TextStyle(fontSize: 12.5, color: c.body, height: 1.5)),
                                ]),
                              ),
                            ),
                          ],
                        ]),
                      ),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}
