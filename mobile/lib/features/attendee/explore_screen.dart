import 'dart:async';

import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../models/event.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'event_card.dart';

/// Opens Explore with these filters (the home screen's search and tiles).
void openExplore(WidgetRef ref, BuildContext context, {String? query, String? category, String? city, String? date, bool savedOnly = false}) {
  resetExploreFilters(ref);
  ref.read(exploreQueryProvider.notifier).state = query ?? '';
  ref.read(exploreCategoryProvider.notifier).state = category;
  ref.read(exploreCityProvider.notifier).state = city;
  ref.read(exploreDateProvider.notifier).state = date;
  ref.read(exploreFavoritesOnlyProvider.notifier).state = savedOnly;
  context.go('/a/explore');
}

/// The website's Search / Discovery: search box, filters (category, city,
/// price), saved-only and the sort order, over the event cards.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  late final _search = TextEditingController(text: ref.read(exploreQueryProvider));
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => ref.read(exploreQueryProvider.notifier).state = value);
  }

  int _activeFilters() =>
      (ref.watch(exploreCategoryProvider) != null ? 1 : 0) +
      (ref.watch(exploreCityProvider) != null ? 1 : 0) +
      (ref.watch(explorePriceProvider) != 'all' ? 1 : 0) +
      (ref.watch(exploreDateProvider) != null ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final results = ref.watch(exploreEventsProvider);
    final savedOnly = ref.watch(exploreFavoritesOnlyProvider);
    final sort = ref.watch(exploreSortProvider);
    final active = _activeFilters();

    // Filters set from elsewhere (the home screen) show in the box.
    ref.listen(exploreQueryProvider, (_, next) {
      if (_search.text != next) _search.text = next;
    });

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(savedOnly ? s.t('savedEvents') : s.t('exploreEvents'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Text(
            s.t('showingActive', {'n': results.valueOrNull?.length ?? 0}),
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: c.muted),
          ),
        ]),
        toolbarHeight: 64,
      ),
      body: Column(children: [
        Container(
          color: c.card,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(children: [
            TextField(
              key: const ValueKey('explore-search'),
              controller: _search,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: s.t('searchEvents')),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Flexible(
                child: _ToolButton(
                  key: const ValueKey('explore-filters'),
                  icon: Icons.tune,
                  label: s.t('filters'),
                  badge: active,
                  onTap: () => _showFilters(context),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: _ToolButton(
                  key: const ValueKey('explore-saved'),
                  icon: savedOnly ? Icons.favorite : Icons.favorite_border,
                  label: s.t('savedEvents'),
                  selected: savedOnly,
                  selectedColor: c.dangerText,
                  selectedBg: c.dangerBg,
                  onTap: () => ref.read(exploreFavoritesOnlyProvider.notifier).state = !savedOnly,
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: PopupMenuButton<ExploreSort>(
                    key: const ValueKey('explore-sort'),
                    tooltip: s.t('sortBy'),
                    initialValue: sort,
                    onSelected: (v) => ref.read(exploreSortProvider.notifier).state = v,
                    itemBuilder: (_) => [for (final o in ExploreSort.values) PopupMenuItem(value: o, child: Text(_sortLabel(s, o)))],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.swap_vert, size: 18, color: c.muted),
                        const SizedBox(width: 4),
                        Flexible(
                            child: Text(_sortLabel(s, sort),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.body))),
                      ]),
                    ),
                  ),
                ),
              ),
            ]),
          ]),
        ),
        Expanded(
          child: results.when(
            data: (items) => items.isEmpty
                ? MessageView(
                    icon: Icons.search_off,
                    title: s.t('noEventsMatch'),
                    body: s.t('tryAdjusting'),
                    actionLabel: s.t('resetFilters'),
                    onAction: () {
                      resetExploreFilters(ref);
                      _search.clear();
                    },
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(exploreEventsProvider);
                      ref.invalidate(favoritesProvider);
                    },
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, i) => EventCard(event: items[i]),
                    ),
                  ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => MessageView.error(context, e, () => ref.invalidate(exploreEventsProvider)),
          ),
        ),
      ]),
    );
  }

  static String _sortLabel(S s, ExploreSort o) => s.t(switch (o) {
        ExploreSort.match => 'sortMatch',
        ExploreSort.priceAsc => 'sortPriceAsc',
        ExploreSort.priceDesc => 'sortPriceDesc',
        ExploreSort.date => 'sortDate',
      });

  void _showFilters(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => const _FilterSheet(),
      );
}

class _ToolButton extends StatelessWidget {
  const _ToolButton(
      {super.key,
      required this.icon,
      required this.label,
      required this.onTap,
      this.badge = 0,
      this.selected = false,
      this.selectedColor,
      this.selectedBg});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;
  final bool selected;
  final Color? selectedColor;
  final Color? selectedBg;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? (selectedColor ?? c.primaryDark) : c.body;
    return Material(
      color: selected ? (selectedBg ?? c.primarySoft) : c.card,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md), side: BorderSide(color: selected ? fg.withValues(alpha: 0.3) : c.border)),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
            Flexible(
                child: Text(label,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fg))),
            if (badge > 0) ...[
              const SizedBox(width: 6),
              Container(
                width: 18,
                height: 18,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.primaryFill, shape: BoxShape.circle),
                child: Text('$badge', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c.onPrimary)),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// The website's filter panel: category (with counts), location, price range.
class _FilterSheet extends ConsumerWidget {
  const _FilterSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final c = context.colors;
    final lang = s.locale.languageCode;
    final category = ref.watch(exploreCategoryProvider);
    final city = ref.watch(exploreCityProvider);
    final price = ref.watch(explorePriceProvider);
    final events = ref.watch(allEventsProvider).valueOrNull ?? const <EventItem>[];

    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 8),
          child: Text(text.toUpperCase(), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: c.muted)),
        );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(s.t('filterEvents'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            TextButton.icon(
              key: const ValueKey('filters-reset'),
              onPressed: () => resetExploreFilters(ref),
              icon: const Icon(Icons.restart_alt, size: 18),
              label: Text(s.t('resetFilters')),
              style: TextButton.styleFrom(minimumSize: const Size(0, 36)),
            ),
          ]),
          label(s.t('categoryLabel')),
          _OptionRow(label: s.t('allCategories'), selected: category == null, onTap: () => ref.read(exploreCategoryProvider.notifier).state = null),
          for (final cat in eventCategoryList)
            _OptionRow(
              label: categoryLabel(cat.name, lang),
              trailing: '${events.where((e) => e.category == cat.name).length}',
              selected: category == cat.name,
              onTap: () => ref.read(exploreCategoryProvider.notifier).state = cat.name,
            ),
          label(s.t('locationLabel')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(label: Text(s.t('allCities')), selected: city == null, onSelected: (_) => ref.read(exploreCityProvider.notifier).state = null),
            for (final name in cities)
              ChoiceChip(
                  label: Text(cityLabel(name, lang)), selected: city == name, onSelected: (_) => ref.read(exploreCityProvider.notifier).state = name),
          ]),
          label(s.t('priceRange')),
          for (final (id, key) in const [
            ('all', 'allPrices'),
            ('free', 'freeEvents'),
            ('under200', 'under200'),
            ('200to500', 'range200to500'),
            ('over500', 'over500')
          ])
            _OptionRow(label: s.t(key), selected: price == id, onTap: () => ref.read(explorePriceProvider.notifier).state = id),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => Navigator.pop(context), child: Text(s.t('showResults'))),
        ]),
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({required this.label, required this.selected, required this.onTap, this.trailing});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: selected ? c.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.sm),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              Expanded(
                  child: Text(label,
                      style: TextStyle(fontSize: 13.5, fontWeight: selected ? FontWeight.w700 : FontWeight.w600, color: selected ? c.link : c.body))),
              if (trailing != null) Text(trailing!, style: TextStyle(fontSize: 12, color: c.muted)),
              if (selected) ...[const SizedBox(width: 8), Icon(Icons.check, size: 16, color: c.link)],
            ]),
          ),
        ),
      ),
    );
  }
}
