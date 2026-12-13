import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../core/links.dart';
import '../../core/theme.dart';
import '../../models/vendor.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/review_widgets.dart';
import 'vendor_widgets.dart';

/// Vendor: the company's public profile and portfolio (website
/// `VendorProfileView`): cover and logo, rating and delivered projects,
/// specialties, bio, contact details and the past-work gallery.
class VendorProfileScreen extends ConsumerWidget {
  const VendorProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(vendorProfileProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('companyProfile')),
        actions: [
          if (async.valueOrNull != null)
            IconButton(
              key: const ValueKey('edit-company-profile'),
              tooltip: s.t('editProfile'),
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _edit(context, ref, async.valueOrNull!),
            ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(vendorProfileProvider)),
        data: (p) => RefreshIndicator(
          onRefresh: () => ref.refresh(vendorProfileProvider.future),
          child: ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 24), children: [_ProfileBody(profile: p)]),
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, VendorProfile p) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EditSheet(profile: p),
    );
    if (saved == true) ref.invalidate(vendorProfileProvider);
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({required this.profile});
  final VendorProfile profile;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final p = profile;
    final lang = s.locale.languageCode;
    String t(String en, String ar) => VendorProfile.localized(lang, en, ar);
    final categories = lang == 'ar' && p.categoriesAr.isNotEmpty ? p.categoriesAr : p.categories;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(clipBehavior: Clip.none, children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.lg)),
              child: NetImage(p.coverUrl, height: 150, width: double.infinity),
            ),
            PositionedDirectional(
              start: 16,
              bottom: -44,
              child: Container(
                key: const ValueKey('company-logo'),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                  border: Border.all(color: c.card, width: 4),
                  boxShadow: AppShadows.card(c),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  child: NetImage(p.logoUrl, width: 88, height: 88, icon: Icons.business),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 52),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t(p.name, p.nameAr), key: const ValueKey('company-name'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                StatusChip(s.t('verifiedVendorBadge'), tone: Tone.success, dot: true),
                StatusChip('★ ${p.averageRating.toStringAsFixed(1)} (${p.totalReviews})', tone: Tone.warning),
                StatusChip(s.t('deliveredCount', {'n': p.completedOrders}), tone: Tone.info),
                if (p.establishedYear != null) StatusChip(s.t('establishedYear', {'year': p.establishedYear!}), tone: Tone.neutral),
              ]),
              if (t(p.tagline, p.taglineAr).isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(t(p.tagline, p.taglineAr), style: TextStyle(color: c.body, height: 1.45, fontWeight: FontWeight.w500)),
              ],
              if (categories.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(s.t('specialties'), style: TextStyle(fontSize: 11.5, color: c.muted)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [for (final cat in categories) StatusChip(cat, tone: Tone.neutral)]),
              ],
              if (p.cities.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(s.t('serviceAreas'), style: TextStyle(fontSize: 11.5, color: c.muted)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [for (final city in p.cities) StatusChip(city, tone: Tone.info)]),
              ],
              if (t(p.bio, p.bioAr).isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(s.t('aboutCompany'), style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(t(p.bio, p.bioAr), style: TextStyle(color: c.body, height: 1.55, fontSize: 13)),
              ],
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      KpiGrid(children: [
        KpiTile(icon: Icons.reply_outlined, label: s.t('responseRate'), value: '${p.responseRate}%', color: c.primary),
        KpiTile(icon: Icons.schedule, label: s.t('onTimeDelivery'), value: '${p.onTimeRate}%', color: c.success),
      ]),
      const SizedBox(height: 12),
      _Contact(icon: Icons.place_outlined, label: s.t('headquarters'), value: t(p.address, p.addressAr)),
      _Contact(icon: Icons.phone_outlined, label: s.t('commercialPhone'), value: p.phone, mono: true, link: p.phone),
      _Contact(icon: Icons.mail_outline, label: s.t('officialEmail'), value: p.email, link: p.email),
      _Contact(
        icon: Icons.public,
        label: s.t('websiteLabel'),
        value: p.website.isEmpty ? '—' : p.website.replaceFirst(RegExp(r'^https?://'), ''),
        link: p.website.isEmpty ? null : p.website,
      ),
      const SizedBox(height: 14),
      Row(children: [
        Icon(Icons.photo_library_outlined, color: c.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(s.t('portfolioTitle'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
      ]),
      const SizedBox(height: 2),
      Text(s.t('portfolioBody'), style: TextStyle(fontSize: 12, color: c.muted)),
      const SizedBox(height: 10),
      if (p.gallery.isEmpty)
        MessageView(icon: Icons.photo_library_outlined, title: s.t('noPortfolio'), body: '')
      else
        LayoutBuilder(builder: (context, box) {
          final w = (box.maxWidth - 10) / 2;
          return Wrap(spacing: 10, runSpacing: 10, children: [
            for (final g in p.gallery)
              SizedBox(
                width: w,
                child: AppCard(
                  key: ValueKey('gallery-${g.id}'),
                  padding: EdgeInsets.zero,
                  onTap: () => _lightbox(context, g, t(g.title, g.titleAr)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    NetImage(g.imageUrl, height: 110, width: double.infinity),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        StatusChip(g.category, tone: Tone.info),
                        const SizedBox(height: 6),
                        Text(t(g.title, g.titleAr), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                      ]),
                    ),
                  ]),
                ),
              ),
          ]);
        }),
    ]);
  }

  void _lightbox(BuildContext context, GalleryItem g, String title) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: InteractiveViewer(child: NetImage(g.imageUrl, fit: BoxFit.contain))),
          Padding(padding: const EdgeInsets.all(12), child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600))),
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.s.t('close'))),
        ]),
      ),
    );
  }
}

class _Contact extends StatelessWidget {
  const _Contact({required this.icon, required this.label, required this.value, this.mono = false, this.link});
  final IconData icon;
  final String label;
  final String value;
  final bool mono;
  final String? link;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        onTap: link == null || link!.isEmpty ? null : () => openLink(context, link!),
        child: Row(children: [
          Icon(icon, size: 20, color: c.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: 11.5, color: c.muted)),
              Text(value.isEmpty ? '—' : value,
                  textDirection: mono ? TextDirection.ltr : null,
                  style: mono ? AppTheme.mono(size: 13.5) : TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: link == null ? null : c.link)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// "Edit company public profile": both languages side by side, as on the
/// website's form. Images are set by link.
class _EditSheet extends ConsumerStatefulWidget {
  const _EditSheet({required this.profile});
  final VendorProfile profile;

  @override
  ConsumerState<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends ConsumerState<_EditSheet> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.name);
  late final _nameAr = TextEditingController(text: widget.profile.nameAr);
  late final _tagline = TextEditingController(text: widget.profile.tagline);
  late final _taglineAr = TextEditingController(text: widget.profile.taglineAr);
  late final _bio = TextEditingController(text: widget.profile.bio);
  late final _bioAr = TextEditingController(text: widget.profile.bioAr);
  late final _phone = TextEditingController(text: widget.profile.phone);
  late final _email = TextEditingController(text: widget.profile.email);
  late final _website = TextEditingController(text: widget.profile.website);
  late final _address = TextEditingController(text: widget.profile.address);
  late final _addressAr = TextEditingController(text: widget.profile.addressAr);
  late final _logo = TextEditingController(text: widget.profile.logoUrl);
  late final _cover = TextEditingController(text: widget.profile.coverUrl);
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _nameAr, _tagline, _taglineAr, _bio, _bioAr, _phone, _email, _website, _address, _addressAr, _logo, _cover]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = context.s;
    setState(() => _busy = true);
    try {
      await ref.read(vendorRepositoryProvider).updateProfile(widget.profile.copyWith(
            name: _name.text,
            nameAr: _nameAr.text,
            tagline: _tagline.text,
            taglineAr: _taglineAr.text,
            bio: _bio.text,
            bioAr: _bioAr.text,
            phone: _phone.text,
            email: _email.text,
            website: _website.text,
            address: _address.text,
            addressAr: _addressAr.text,
            logoUrl: _logo.text,
            coverUrl: _cover.text,
          ));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('companyProfileSaved'))));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        showError(context, e);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    String? required(String? v) => (v ?? '').trim().isEmpty ? s.t('required') : null;
    Widget field(String key, TextEditingController c, String label, {String? Function(String?)? validator, int lines = 1, TextInputType? type}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextFormField(
            key: ValueKey(key),
            controller: c,
            validator: validator,
            minLines: lines,
            maxLines: lines == 1 ? 1 : lines + 2,
            keyboardType: type,
            decoration: InputDecoration(labelText: label, alignLabelWithHint: lines > 1),
          ),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: ListView(shrinkWrap: true, children: [
          Text(s.t('editCompanyProfile'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
          const SizedBox(height: 2),
          Text(s.t('editProfileBody'), style: TextStyle(fontSize: 12.5, color: context.colors.muted)),
          const SizedBox(height: 14),
          field('edit-logo', _logo, s.t('logoUrl'), type: TextInputType.url),
          field('edit-cover', _cover, s.t('coverUrl'), type: TextInputType.url),
          field('edit-name-ar', _nameAr, s.t('companyNameAr'), validator: required),
          field('edit-name', _name, s.t('companyNameEn'), validator: required),
          field('edit-tagline', _tagline, '${s.t('taglineLabel')} (EN)'),
          field('edit-tagline-ar', _taglineAr, '${s.t('taglineLabel')} (AR)'),
          field('edit-bio-ar', _bioAr, s.t('bioAr'), lines: 3),
          field('edit-bio', _bio, s.t('bioEn'), lines: 3),
          field('edit-phone', _phone, s.t('commercialPhone'), type: TextInputType.phone),
          field('edit-email', _email, s.t('officialEmail'), type: TextInputType.emailAddress),
          field('edit-website', _website, s.t('websiteLabel'), type: TextInputType.url),
          field('edit-address-ar', _addressAr, s.t('addressAr')),
          field('edit-address', _address, s.t('addressEn')),
          const SizedBox(height: 4),
          AppButton(key: const ValueKey('edit-profile-save'), label: s.t('save'), icon: Icons.check, expand: true, loading: _busy, onPressed: _save),
        ]),
      ),
    );
  }
}
