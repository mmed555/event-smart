import '../../core/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../models/vendor.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'vendor_widgets.dart';

String _pmKey(PricingModel m) => switch (m) {
      PricingModel.daily => 'pmDaily',
      PricingModel.fixed => 'pmFixed',
      PricingModel.perUnit => 'pmPerUnit',
      PricingModel.hourly => 'pmHourly',
      PricingModel.custom => 'pmCustom',
    };

/// "35,000 EGP / m²", "35,000 – 65,000 ج.م / يوم": the price range and the
/// unit of the service's pricing model.
String servicePrice(S s, VendorService v) {
  final n = NumberFormat.decimalPattern('en');
  final range = v.maxPrice == null || v.maxPrice == v.fromPrice ? n.format(v.fromPrice) : '${n.format(v.fromPrice)} – ${n.format(v.maxPrice)}';
  return '$range ${s.t('currencyEgp')} ${s.t('pmUnit_${v.pricingModel.name}')}';
}

/// The vendor's services catalog (website `ServicesCatalogView`). Active
/// services (and their "from" price) are what organizers see in the
/// marketplace and pick when sending an RFQ.
class ServicesScreen extends ConsumerStatefulWidget {
  const ServicesScreen({super.key});

  @override
  ConsumerState<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends ConsumerState<ServicesScreen> {
  String _query = '';
  String? _category;

  Future<void> _add([VendorService? edit]) async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ServiceSheet(service: edit),
    );
    if (added == true) ref.invalidate(vendorServicesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final async = ref.watch(vendorServicesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('servicesCatalog')),
        actions: [
          IconButton(key: const ValueKey('add-service'), tooltip: s.t('newService'), icon: const Icon(Icons.add), onPressed: _add),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(vendorServicesProvider)),
        data: (items) {
          if (items.isEmpty) {
            return MessageView(
              icon: Icons.inventory_2_outlined,
              title: s.t('noServices'),
              body: s.t('noServicesBody'),
              actionLabel: s.t('newService'),
              onAction: _add,
            );
          }
          final categories = {for (final i in items) if (i.category.isNotEmpty) i.category}.toList();
          final q = _query.trim().toLowerCase();
          final shown = [
            for (final i in items)
              if ((_category == null || i.category == _category) &&
                  (q.isEmpty || i.name.toLowerCase().contains(q) || i.category.toLowerCase().contains(q) || i.description.toLowerCase().contains(q)))
                i,
          ];
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 80),
            children: [
              SearchBox(fieldKey: const ValueKey('services-search'), hint: s.t('searchServices'), onChanged: (v) => setState(() => _query = v)),
              if (categories.length > 1) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 40,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final cat in [null, ...categories])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          label: Text(cat == null ? s.t('allCategories') : categoryLabel(cat, s.locale.languageCode)),
                          selected: _category == cat,
                          onSelected: (_) => setState(() => _category = cat),
                        ),
                      ),
                  ]),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                '${s.t('listedCount', {'n': items.where((i) => i.active).length, 'total': items.length})} · ${s.t('fromPriceHint')}',
                style: TextStyle(fontSize: 12.5, color: context.colors.muted),
              ),
              const SizedBox(height: 12),
              if (shown.isEmpty)
                MessageView(icon: Icons.inventory_2_outlined, title: s.t('noMatchingServices'), body: s.t('tryAdjusting'))
              else
                for (final item in shown)
                  Padding(
                    key: ValueKey(item.id),
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ServiceCard(service: item, onEdit: () => _add(item)),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _ServiceCard extends ConsumerStatefulWidget {
  const _ServiceCard({required this.service, required this.onEdit});
  final VendorService service;
  final VoidCallback onEdit;

  @override
  ConsumerState<_ServiceCard> createState() => _ServiceCardState();
}

class _ServiceCardState extends ConsumerState<_ServiceCard> {
  late final _price = TextEditingController(text: '${widget.service.fromPrice}');
  bool _busy = false;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(vendorServicesProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _savePrice() {
    final price = int.tryParse(_price.text) ?? 0;
    if (price <= 0) {
      _price.text = '${widget.service.fromPrice}';
      return;
    }
    if (price == widget.service.fromPrice) return;
    final repo = ref.read(vendorRepositoryProvider);
    _run(() => repo.updateService(widget.service.id, fromPrice: price));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final svc = widget.service;
    final repo = ref.read(vendorRepositoryProvider);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(8, 6, 6, 12),
      child: Column(children: [
        Row(children: [
          Switch(
            value: svc.active,
            onChanged: _busy ? null : (v) => _run(() => repo.updateService(svc.id, active: v)),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(svc.title(s.isArabic),
                style: TextStyle(fontWeight: FontWeight.w600, color: svc.active ? context.colors.ink : context.colors.muted)),
          ),
          IconButton(
            key: ValueKey('edit-${svc.id}'),
            tooltip: s.t('svEdit'),
            icon: const Icon(Icons.edit_outlined),
            onPressed: _busy ? null : widget.onEdit,
          ),
          IconButton(
            tooltip: s.t('delete'),
            icon: const Icon(Icons.delete_outline),
            onPressed: _busy ? null : () => _run(() => repo.deleteService(svc.id)),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (svc.imageUrl.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ClipRRect(borderRadius: BorderRadius.circular(AppRadii.md), child: NetImage(svc.imageUrl, height: 120, width: double.infinity)),
              ),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (svc.category.isNotEmpty) StatusChip(categoryLabel(svc.category, s.locale.languageCode), tone: Tone.info),
              StatusChip(s.t(svc.active ? 'active' : 'serviceInactive'), tone: svc.active ? Tone.success : Tone.neutral, dot: true),
              if (svc.turnaroundDays != null) StatusChip(s.t('setupDays', {'n': svc.turnaroundDays!}), tone: Tone.neutral),
            ]),
            if (svc.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(svc.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: context.colors.body, height: 1.4)),
            ],
            if (svc.features.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final f in svc.features.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(children: [
                    Icon(Icons.check, size: 14, color: context.colors.success),
                    const SizedBox(width: 6),
                    Expanded(child: Text(f, style: TextStyle(fontSize: 12, color: context.colors.body))),
                  ]),
                ),
              if (svc.features.length > 3) Text(s.t('moreFeatures', {'n': svc.features.length - 3}), style: TextStyle(fontSize: 11.5, color: context.colors.muted)),
            ],
            const SizedBox(height: 8),
            Text(s.t('referencePricing'), style: TextStyle(fontSize: 11.5, color: context.colors.muted)),
            Text(servicePrice(s, svc), key: ValueKey('price-${svc.id}'), style: AppTheme.mono(size: 13.5)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: TextField(
            controller: _price,
            enabled: svc.active,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _savePrice(),
            onTapOutside: (_) {
              FocusManager.instance.primaryFocus?.unfocus();
              _savePrice();
            },
            style: AppTheme.mono(size: 15),
            decoration: InputDecoration(labelText: s.t('fromPrice'), suffixText: 'EGP', isDense: true),
          ),
        ),
      ]),
    );
  }
}

/// The website's AddEditServiceModal: titles in both languages, category,
/// pricing model, price range, turnaround, description, features and image.
class _ServiceSheet extends ConsumerStatefulWidget {
  const _ServiceSheet({this.service});
  final VendorService? service;

  @override
  ConsumerState<_ServiceSheet> createState() => _ServiceSheetState();
}

class _ServiceSheetState extends ConsumerState<_ServiceSheet> {
  late final VendorService? _old = widget.service;
  late final _name = TextEditingController(text: _old?.name ?? '');
  late final _nameAr = TextEditingController(text: _old?.nameAr ?? '');
  late final _price = TextEditingController(text: _old == null ? '' : '${_old.fromPrice}');
  late final _max = TextEditingController(text: _old?.maxPrice == null ? '' : '${_old!.maxPrice}');
  late final _days = TextEditingController(text: '${_old?.turnaroundDays ?? 2}');
  late final _description = TextEditingController(text: _old?.description ?? '');
  late final _feature = TextEditingController();
  late final _imageUrl = TextEditingController(text: _old?.imageUrl ?? serviceImagePresets.first.url);
  late String? _category = _old == null || _old.category.isEmpty ? null : _old.category;
  late PricingModel _model = _old?.pricingModel ?? PricingModel.daily;
  late final List<String> _features = [...?_old?.features];
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _nameAr, _price, _max, _days, _description, _feature, _imageUrl]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _isPreset => serviceImagePresets.any((p) => p.url == _imageUrl.text);

  void _addFeature() {
    final f = _feature.text.trim();
    if (f.isEmpty) return;
    setState(() {
      _features.add(f);
      _feature.clear();
    });
  }

  Future<void> _submit() async {
    final price = int.tryParse(_price.text) ?? 0;
    if (_name.text.trim().isEmpty || price <= 0) {
      showError(context, context.tr('fillService'));
      return;
    }
    final max = int.tryParse(_max.text);
    final days = int.tryParse(_days.text);
    final features = [..._features, if (_feature.text.trim().isNotEmpty) _feature.text.trim()];
    setState(() => _busy = true);
    try {
      final repo = ref.read(vendorRepositoryProvider);
      if (_old == null) {
        await repo.addService(_name.text, price,
            nameAr: _nameAr.text,
            category: _category ?? '',
            description: _description.text,
            maxPrice: max,
            pricingModel: _model,
            turnaroundDays: days,
            features: features,
            imageUrl: _imageUrl.text);
      } else {
        await repo.updateService(_old.id,
            name: _name.text,
            nameAr: _nameAr.text,
            category: _category,
            description: _description.text,
            fromPrice: price,
            maxPrice: max,
            pricingModel: _model,
            turnaroundDays: days,
            features: features,
            imageUrl: _imageUrl.text);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final arabic = s.isArabic;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(22, 0, 22, 22 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t(_old == null ? 'newService' : 'svEdit'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        TextField(
          key: const ValueKey('service-name-ar'),
          controller: _nameAr,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: '${s.t('svNameAr')} *'),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('service-name'),
          controller: _name,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: '${s.t('svNameEn')} *', hintText: s.t('serviceNameHint')),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: const ValueKey('service-category'),
          initialValue: _category,
          isExpanded: true,
          decoration: InputDecoration(labelText: s.t('categoryField')),
          // A service saved under another name (the website's seed data) keeps it.
          items: [
            for (final cat in {...serviceCategories, if (_category != null) _category!})
              DropdownMenuItem(value: cat, child: Text(categoryLabel(cat, s.locale.languageCode))),
          ],
          onChanged: (v) => setState(() => _category = v),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<PricingModel>(
          key: const ValueKey('service-model'),
          initialValue: _model,
          isExpanded: true,
          decoration: InputDecoration(labelText: '${s.t('svPricing')} *'),
          items: [for (final m in PricingModel.values) DropdownMenuItem(value: m, child: Text(s.t(_pmKey(m))))],
          onChanged: (v) => setState(() => _model = v ?? _model),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
              key: const ValueKey('service-price'),
              controller: _price,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: s.t('fromPriceEgp'), hintText: '5000'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              key: const ValueKey('service-max'),
              controller: _max,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: s.t('maxPriceEgp')),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('service-days'),
          controller: _days,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(labelText: s.t('svTurnaround')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _description,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(labelText: s.t('serviceDescription'), alignLabelWithHint: true),
        ),
        const SizedBox(height: 14),
        Text(s.t('svFeatures'), style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: TextField(
              key: const ValueKey('service-feature'),
              controller: _feature,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _addFeature(),
              decoration: InputDecoration(hintText: s.t('svAddFeature'), isDense: true),
            ),
          ),
          IconButton.filled(key: const ValueKey('add-feature'), onPressed: _addFeature, icon: const Icon(Icons.add)),
        ]),
        if (_features.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (var i = 0; i < _features.length; i++)
              InputChip(
                key: ValueKey('feature-$i'),
                avatar: Icon(Icons.check, size: 16, color: c.success),
                label: Text(_features[i]),
                onDeleted: () => setState(() => _features.removeAt(i)),
              ),
          ]),
        ],
        const SizedBox(height: 14),
        Text(s.t('svImage'), style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          key: const ValueKey('service-image'),
          initialValue: _isPreset ? _imageUrl.text : 'custom',
          isExpanded: true,
          items: [
            for (final p in serviceImagePresets) DropdownMenuItem(value: p.url, child: Text(arabic ? p.titleAr : p.titleEn, overflow: TextOverflow.ellipsis)),
            DropdownMenuItem(value: 'custom', child: Text(s.t('svCustomImage'))),
          ],
          onChanged: (v) => setState(() {
            if (v == 'custom') {
              _imageUrl.clear();
            } else if (v != null) {
              _imageUrl.text = v;
            }
          }),
        ),
        if (!_isPreset) ...[
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('service-image-url'),
            controller: _imageUrl,
            keyboardType: TextInputType.url,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: s.t('svImageUrl')),
          ),
        ],
        if (_imageUrl.text.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          ClipRRect(borderRadius: BorderRadius.circular(AppRadii.md), child: NetImage(_imageUrl.text.trim(), height: 120, width: double.infinity)),
        ],
        const SizedBox(height: 18),
        AppButton(
          key: const ValueKey('save-service'),
          label: s.t(_old == null ? 'addService' : 'svSave'),
          loading: _busy,
          expand: true,
          onPressed: _busy ? null : _submit,
        ),
      ]),
    );
  }
}
