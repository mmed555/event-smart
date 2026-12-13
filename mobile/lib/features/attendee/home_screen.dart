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
import '../notifications/notifications_screen.dart';
import 'event_card.dart';
import 'explore_screen.dart';

/// The website's landing page for a signed-in attendee, adapted to a phone:
/// hero with search, popular categories, AI recommendations, featured and
/// trending events, the AI assistant promo and the top organizers. (The
/// website's testimonials and "become an organizer / vendor" call to action
/// are marketing for signed-out visitors and are not part of the app.)
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final user = ref.watch(authControllerProvider).user;
    final recommended = ref.watch(recommendedProvider);
    final all = ref.watch(allEventsProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(recommendedProvider);
            ref.invalidate(allEventsProvider);
            ref.invalidate(favoritesProvider);
            await ref.read(allEventsProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Row(children: [
                Expanded(
                  child: Text(s.t('hi', {'name': user?.firstName ?? ''}), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                ),
                const NotificationBell(),
              ]),
              const SizedBox(height: 12),
              const _Hero(),
              const SizedBox(height: 26),
              all.when(
                data: (events) => _Sections(events: events, recommended: recommended),
                loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
                error: (e, _) => MessageView.error(context, e, () => ref.invalidate(allEventsProvider)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Sections extends ConsumerWidget {
  const _Sections({required this.events, required this.recommended});
  final List<EventItem> events;
  final AsyncValue<List<EventItem>> recommended;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final lang = s.locale.languageCode;
    final featuredList = events.where((e) => e.featured).toList();
    final featured = (featuredList.length >= 2 ? featuredList : events).take(2).toList();
    final trending = events.skip(2).take(4).toList();
    final recs = (recommended.valueOrNull ?? const <EventItem>[]).take(4).toList();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _SectionHeader(title: s.t('popularCategories'), subtitle: s.t('exploreWhatsHappening'), action: s.t('viewAll'), onAction: () => openExplore(ref, context)),
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.5,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (final cat in eventCategoryList)
            _CategoryTile(
              category: cat,
              count: events.where((e) => e.category == cat.name).length,
              onTap: () => openExplore(ref, context, category: cat.name),
            ),
        ],
      ),
      if (recs.isNotEmpty) ...[
        const SizedBox(height: 28),
        StatusChip(s.t('aiRecommended'), tone: Tone.ai),
        const SizedBox(height: 8),
        _SectionHeader(title: s.t('recommendedForYou'), subtitle: s.t('recommendedHint')),
        const SizedBox(height: 10),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton(label: s.t('refineWithAi'), size: AppButtonSize.sm, variant: AppButtonVariant.outline, icon: Icons.auto_awesome, onPressed: () => context.go('/a/ai')),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 340,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: recs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => EventCard(event: recs[i], width: 280, showFeatured: false),
          ),
        ),
      ],
      if (featured.isNotEmpty) ...[
        const SizedBox(height: 28),
        _SectionHeader(title: s.t('featuredEvents')),
        const SizedBox(height: 12),
        for (final e in featured) Padding(padding: const EdgeInsets.only(bottom: 12), child: _FeaturedBanner(event: e, lang: lang)),
      ],
      if (trending.isNotEmpty) ...[
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: Text(s.t('trendingThisWeek'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
          StatusChip(s.t('hot'), tone: Tone.danger, dot: true),
        ]),
        const SizedBox(height: 12),
        for (final e in trending) Padding(padding: const EdgeInsets.only(bottom: 12), child: EventCard(event: e)),
      ],
      const SizedBox(height: 16),
      const _AiPromo(),
      const SizedBox(height: 28),
      _TopOrganizers(events: events),
    ]);
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.subtitle, this.action, this.onAction});
  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(subtitle!, style: TextStyle(fontSize: 12.5, color: context.colors.muted, height: 1.4))),
          ]),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 8)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(action!),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right, size: 18),
            ]),
          ),
      ]);
}

/// Dark hero with the title, search (city and date) and trending tags.
class _Hero extends ConsumerStatefulWidget {
  const _Hero();

  @override
  ConsumerState<_Hero> createState() => _HeroState();
}

class _HeroState extends ConsumerState<_Hero> {
  final _query = TextEditingController();
  String? _city;
  String? _date;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _go({String? q, String? category}) => openExplore(ref, context, query: q ?? _query.text.trim(), category: category, city: _city, date: _date);

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final lang = s.locale.languageCode;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.xl),
      child: Stack(children: [
        Positioned.fill(
          child: Image.network(
            'https://images.unsplash.com/photo-1540575467063-178a50c2df87?auto=format&fit=crop&w=1000&q=80',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => ColoredBox(color: c.heroRaised),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [c.hero.withValues(alpha: 0.78), c.hero.withValues(alpha: 0.93)],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: c.onHero.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadii.pill),
                border: Border.all(color: c.onHero.withValues(alpha: 0.2)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.auto_awesome, size: 13, color: c.onHeroWarning),
                const SizedBox(width: 6),
                Flexible(child: Text(s.t('heroPill'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.onHero))),
              ]),
            ),
            const SizedBox(height: 14),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: '${s.t('heroTitle1')}\n'),
                TextSpan(text: '${s.t('heroTitle2')} ', style: TextStyle(color: c.onHeroAccent)),
                TextSpan(text: s.t('heroTitle3')),
              ]),
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.25, color: c.onHero),
            ),
            const SizedBox(height: 10),
            Text(s.t('heroSubtitle'), style: TextStyle(fontSize: 13, height: 1.5, color: c.onHeroMuted)),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(AppRadii.lg), boxShadow: AppShadows.elevated(c)),
              child: Column(children: [
                TextField(
                  key: const ValueKey('hero-search'),
                  controller: _query,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _go(),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: s.t('searchEventsVenues'),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
                Divider(height: 1, color: c.border),
                Row(children: [
                  Expanded(
                    child: _PickerChip<String?>(
                      key: const ValueKey('hero-city'),
                      icon: Icons.place_outlined,
                      value: _city,
                      options: [(null, s.t('anyCity')), for (final city in cities) (city, cityLabel(city, lang))],
                      onChanged: (v) => setState(() => _city = v),
                    ),
                  ),
                  Container(width: 1, height: 24, color: c.border),
                  Expanded(
                    child: _PickerChip<String?>(
                      key: const ValueKey('hero-date'),
                      icon: Icons.calendar_today_outlined,
                      value: _date,
                      options: [(null, s.t('anyDate')), ('weekend', s.t('thisWeekend')), ('month', s.t('thisMonth'))],
                      onChanged: (v) => setState(() => _date = v),
                    ),
                  ),
                ]),
                const SizedBox(height: 6),
                AppButton(label: s.t('explore'), expand: true, onPressed: _go),
              ]),
            ),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.trending_up, size: 15, color: c.onHeroMuted),
                const SizedBox(width: 4),
                Text(s.t('trendingTags'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.onHeroMuted)),
              ]),
              for (final tag in const ['Technology', 'Design & Creativity', 'Business & Entrepreneurship'])
                GestureDetector(
                  onTap: () => _go(category: tag),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: c.onHero.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadii.pill)),
                    child: Text(categoryLabel(tag, lang), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.onHero)),
                  ),
                ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// A compact dropdown used inside the hero search.
class _PickerChip<T> extends StatelessWidget {
  const _PickerChip({super.key, required this.icon, required this.value, required this.options, required this.onChanged});
  final IconData icon;
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = options.firstWhere((o) => o.$1 == value, orElse: () => options.first).$2;
    return PopupMenuButton<int>(
      tooltip: label,
      onSelected: (i) => onChanged(options[i].$1),
      itemBuilder: (_) => [for (var i = 0; i < options.length; i++) PopupMenuItem(value: i, child: Text(options[i].$2))],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(children: [
          Icon(icon, size: 16, color: c.primary),
          const SizedBox(width: 6),
          Expanded(child: Text(label, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.body))),
          Icon(Icons.expand_more, size: 18, color: c.muted),
        ]),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.count, required this.onTap});
  final Category category;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    // The website draws each icon in its category color on a 8% tint; a near-black one
    // would vanish on the dark theme.
    final fg = c.isDark && category.color.computeLuminance() < 0.1 ? c.ink : category.color;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      onTap: onTap,
      child: Row(children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: fg.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadii.md)),
          child: Icon(category.icon, size: 20, color: fg),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(categoryLabel(category.name, s.locale.languageCode),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            Text(s.t('upcomingEventsN', {'n': count}), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: c.muted)),
          ]),
        ),
      ]),
    );
  }
}

class _FeaturedBanner extends StatelessWidget {
  const _FeaturedBanner({required this.event, required this.lang});
  final EventItem event;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return GestureDetector(
      onTap: () => context.push('/a/event/${event.id}'),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        child: SizedBox(
          height: 210,
          child: Stack(fit: StackFit.expand, children: [
            EventThumb(seed: event.id, imageUrl: event.imageUrl, size: double.infinity, radius: 0),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, c.hero.withValues(alpha: 0.92)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  StatusChip(s.t('featured'), tone: Tone.warning),
                  const SizedBox(width: 6),
                  Flexible(child: StatusChip(categoryLabel(event.category, lang), tone: Tone.dark)),
                ]),
                const SizedBox(height: 8),
                Text(event.localTitle(lang), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.onHero, height: 1.2)),
                const SizedBox(height: 4),
                Text('${eventDate(event.startsAt, event.endsAt, lang)} · ${event.venue}, ${cityLabel(event.city, lang)}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.onHeroMuted)),
                const SizedBox(height: 6),
                Text(money(event.minPrice, freeLabel: s.t('free')), style: AppTheme.mono(size: 15, weight: FontWeight.w700, color: c.onHero)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _AiPromo extends StatelessWidget {
  const _AiPromo();

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.xl),
        gradient: LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: [c.heroTop, c.hero]),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.auto_awesome, size: 16, color: c.aiBorder),
          const SizedBox(width: 6),
          Text(s.t('conversationalAi'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.aiBorder)),
        ]),
        const SizedBox(height: 8),
        Text(s.t('justTellUs'), style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: c.onHero, height: 1.25)),
        const SizedBox(height: 8),
        Text(s.t('aiPromoBody'), style: TextStyle(fontSize: 13, height: 1.55, color: c.onHeroMuted)),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final key in const ['slotDomain', 'slotCity', 'slotBudget', 'slotDate'])
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: c.onHero.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppRadii.pill), border: Border.all(color: c.onHero.withValues(alpha: 0.18))),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.check, size: 13, color: c.onHeroSuccess),
                const SizedBox(width: 5),
                Flexible(child: Text(s.t(key), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: c.onHero))),
              ]),
            ),
        ]),
        const SizedBox(height: 16),
        AppButton(label: s.t('launchAi'), icon: Icons.smart_toy_outlined, variant: AppButtonVariant.ai, size: AppButtonSize.lg, expand: true, onPressed: () => context.go('/a/ai')),
      ]),
    );
  }
}

/// The organizers behind the listed events, with the follow button.
class _TopOrganizers extends ConsumerWidget {
  const _TopOrganizers({required this.events});
  final List<EventItem> events;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final c = context.colors;
    final followed = ref.watch(followedOrganizersProvider);
    final byOrg = <String, List<EventItem>>{};
    for (final e in events) {
      byOrg.putIfAbsent(e.organizerName, () => []).add(e);
    }
    double rating(List<EventItem> list) {
      final rated = list.where((e) => e.rating != null).toList();
      return rated.isEmpty ? 0 : rated.fold<double>(0, (a, e) => a + e.rating!) / rated.length;
    }

    final orgs = byOrg.entries.toList()
      ..sort((a, b) => rating(b.value).compareTo(rating(a.value)) != 0 ? rating(b.value).compareTo(rating(a.value)) : b.value.length.compareTo(a.value.length));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _SectionHeader(title: s.t('topOrganizers'), subtitle: s.t('topOrganizersHint')),
      const SizedBox(height: 12),
      for (final org in orgs.take(4))
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            onTap: () => openExplore(ref, context, query: org.key),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.covers[org.key.hashCode.abs() % c.covers.length], borderRadius: BorderRadius.circular(AppRadii.md)),
                child: Text(org.key.characters.first, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.onHero)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(org.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 2),
                  Row(children: [
                    Icon(Icons.star, size: 14, color: c.warning),
                    const SizedBox(width: 3),
                    Text(rating(org.value).toStringAsFixed(1), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.body)),
                    Flexible(child: Text(' · ${s.t('eventsCountN', {'n': org.value.length})}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.muted))),
                  ]),
                ]),
              ),
              AppButton(
                key: ValueKey('follow-${org.key}'),
                label: followed.contains(org.key) ? s.t('following') : s.t('follow'),
                size: AppButtonSize.sm,
                variant: followed.contains(org.key) ? AppButtonVariant.dark : AppButtonVariant.outline,
                icon: followed.contains(org.key) ? Icons.check : null,
                onPressed: () {
                  final wasFollowing = followed.contains(org.key);
                  ref.read(followedOrganizersProvider.notifier).toggle(org.key);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(wasFollowing ? s.t('unfollowed') : '${s.t('following')} ${org.key}')));
                },
              ),
            ]),
          ),
        ),
    ]);
  }
}
