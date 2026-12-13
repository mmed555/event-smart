import '../../core/category_style.dart';
import '../../core/l10n.dart';
import '../../core/material.dart';
import '../../core/theme.dart';
import '../../models/platform.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Super Admin: Categories & Taxonomy (website AD08). Event categories and
/// B2B service categories, each with its icon, color, linked count and an
/// active switch; a sheet adds a new one.
class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  CategoryKind _kind = CategoryKind.event;

  Future<void> _add() async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _NewCategorySheet(kind: _kind),
    );
    if (added == true) ref.invalidate(adminCategoriesProvider);
  }

  Future<void> _toggle(PlatformCategory c) async {
    try {
      await ref.read(adminRepositoryProvider).setCategoryActive(c.id, !c.active);
      ref.invalidate(adminCategoriesProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final arabic = s.isArabic;
    final async = ref.watch(adminCategoriesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('navCategories')),
        actions: [IconButton(key: const ValueKey('add-category'), tooltip: s.t('catAdd'), icon: const Icon(Icons.add), onPressed: _add)],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(adminCategoriesProvider)),
        data: (all) {
          int count(CategoryKind k) => all.where((c) => c.kind == k).length;
          final shown = all.where((c) => c.kind == _kind).toList();
          return RefreshIndicator(
            onRefresh: () => ref.refresh(adminCategoriesProvider.future),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 80),
              children: [
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final k in CategoryKind.values)
                    ChoiceChip(
                      key: ValueKey('category-tab-${k.name}'),
                      label: Text('${s.t(k == CategoryKind.event ? 'catEventTab' : 'catServiceTab')} · ${count(k)}'),
                      selected: _kind == k,
                      onSelected: (_) => setState(() => _kind = k),
                    ),
                ]),
                const SizedBox(height: 14),
                if (shown.isEmpty)
                  MessageView(icon: Icons.sell_outlined, title: s.t('catEmpty'), body: '', actionLabel: s.t('catAdd'), onAction: _add)
                else
                  for (final c in shown)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _CategoryCard(category: c, arabic: arabic, onToggle: () => _toggle(c)),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category, required this.arabic, required this.onToggle});
  final PlatformCategory category;
  final bool arabic;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final color = parseHexColor(category.color);
    return AppCard(
      key: ValueKey('category-${category.id}'),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadii.md)),
          child: Icon(categoryIcon(category.icon), color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(category.label(arabic), style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
            Text(category.slug, style: AppTheme.mono(size: 11, color: c.muted)),
            const SizedBox(height: 4),
            Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text('${category.count}', style: AppTheme.mono(size: 15)),
              Text(s.t(category.kind == CategoryKind.event ? 'catEventsLinked' : 'catVendorsLinked'),
                  style: TextStyle(fontSize: 12, color: c.muted)),
            ]),
          ]),
        ),
        const SizedBox(width: 8),
        InkWell(
          key: ValueKey('category-toggle-${category.id}'),
          borderRadius: BorderRadius.circular(AppRadii.pill),
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: StatusChip(s.t(category.active ? 'catActive' : 'catDisabled'), tone: category.active ? Tone.success : Tone.neutral),
          ),
        ),
      ]),
    );
  }
}

class _NewCategorySheet extends ConsumerStatefulWidget {
  const _NewCategorySheet({required this.kind});
  final CategoryKind kind;

  @override
  ConsumerState<_NewCategorySheet> createState() => _NewCategorySheetState();
}

class _NewCategorySheetState extends ConsumerState<_NewCategorySheet> {
  final _name = TextEditingController();
  final _nameAr = TextEditingController();
  final _slug = TextEditingController();
  String _color = categoryColors.first;
  String _icon = 'Tag';
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _nameAr.dispose();
    _slug.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = context.s;
    if (_name.text.trim().isEmpty || _nameAr.text.trim().isEmpty) {
      showError(context, s.t('required'));
      return;
    }
    setState(() => _busy = true);
    try {
      final created = await ref.read(adminRepositoryProvider).addCategory(PlatformCategory(
            id: '',
            name: _name.text,
            nameAr: _nameAr.text,
            kind: widget.kind,
            slug: _slug.text,
            icon: _icon,
            color: _color,
            count: 0,
            active: true,
          ));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.t('catAdded', {'name': created.label(s.isArabic)})), behavior: SnackBarBehavior.floating));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(22, 0, 22, 22 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('catCreateTitle'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(s.t(widget.kind == CategoryKind.event ? 'catEventTab' : 'catServiceTab'), style: TextStyle(color: c.muted)),
        const SizedBox(height: 14),
        TextField(
          key: const ValueKey('category-name'),
          controller: _name,
          autofocus: true,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: s.t('catNameEn')),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('category-name-ar'),
          controller: _nameAr,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: s.t('catNameAr')),
        ),
        const SizedBox(height: 12),
        TextField(controller: _slug, decoration: InputDecoration(labelText: s.t('catSlug'))),
        const SizedBox(height: 14),
        Text(s.t('catColor'), style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final hex in categoryColors)
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => setState(() => _color = hex),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: parseHexColor(hex),
                  shape: BoxShape.circle,
                  border: Border.all(color: _color == hex ? c.ink : c.border, width: _color == hex ? 3 : 1),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 14),
        Text(s.t('catIcon'), style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in categoryIcons.entries)
            ChoiceChip(
              showCheckmark: false,
              label: Icon(e.value, size: 20),
              selected: _icon == e.key,
              onSelected: (_) => setState(() => _icon = e.key),
            ),
        ]),
        const SizedBox(height: 18),
        AppButton(key: const ValueKey('create-category'), label: s.t('catCreate'), onPressed: _busy ? null : _submit, loading: _busy, expand: true),
      ]),
    );
  }
}
