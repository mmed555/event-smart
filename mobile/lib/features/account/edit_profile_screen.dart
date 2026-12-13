import '../../core/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../models/user.dart';
import '../../models/vendor.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// UR-01: the signed-in user's own profile. Email and role are shown, never
/// edited (the role always comes from the server).
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  static final categories = eventCategories;
  static const cities = ['Cairo', 'Giza', 'Alexandria'];
  static const formats = ['IN_PERSON', 'ONLINE', 'HYBRID'];

  final _form = GlobalKey<FormState>();
  late final AppUser _user = ref.read(authControllerProvider).user!;
  late final _name = TextEditingController(text: _user.name);
  late final _org = TextEditingController(text: _user.organizationName ?? '');
  late final _phone = TextEditingController(text: _user.phone ?? '');
  late final _jobTitle = TextEditingController(text: _user.jobTitle ?? '');
  late final _company = TextEditingController(text: _user.company ?? '');
  late final _city = TextEditingController(text: _user.city ?? '');
  late final _country = TextEditingController(text: _user.country ?? '');
  late final _bio = TextEditingController(text: _user.bio ?? '');
  late final _budget = TextEditingController(text: _user.preferences?.maxBudget?.toString() ?? '');
  late final Set<String> _categories = {...?_user.preferences?.categories};
  late String? _prefCity = _user.preferences?.city;
  late String? _format = _user.preferences?.format;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _org.dispose();
    for (final c in [_phone, _jobTitle, _company, _city, _country, _bio]) {
      c.dispose();
    }
    _budget.dispose();
    super.dispose();
  }

  Future<void> _save(bool companyLocked) async {
    if (!_form.currentState!.validate()) return;
    final s = context.s;
    setState(() => _busy = true);
    try {
      final role = _user.role;
      final updated = await ref.read(accountRepositoryProvider).updateProfile(
            name: _name.text.trim(),
            organizationName: role == UserRole.organizer || (role == UserRole.vendor && !companyLocked) ? _org.text.trim() : null,
            preferences: role == UserRole.attendee
                ? AttendeePreferences(
                    categories: _categories.toList(),
                    city: _prefCity,
                    maxBudget: int.tryParse(_budget.text),
                    format: _format,
                  )
                : null,
            details: _details(),
          );
      await ref.read(authControllerProvider.notifier).replaceUser(updated);
      ref.invalidate(recommendedProvider);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      context.pop();
      messenger.showSnackBar(SnackBar(content: Text(s.t('profileSaved'))));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The personal fields of this role. Job title, company, city and country are the attendee's.
  ProfileDetails _details() {
    final attendee = _user.role == UserRole.attendee;
    return ProfileDetails(
      phone: _phone.text,
      bio: _bio.text,
      jobTitle: attendee ? _jobTitle.text : _user.jobTitle,
      company: attendee ? _company.text : _user.company,
      city: attendee ? _city.text : _user.city,
      country: attendee ? _country.text : _user.country,
    );
  }

  Future<void> _pickPhoto() async {
    final s = context.s;
    const types = XTypeGroup(label: 'images', extensions: ['jpg', 'jpeg', 'png', 'webp'], mimeTypes: ['image/jpeg', 'image/png', 'image/webp']);
    final file = await openFile(acceptedTypeGroups: const [types]);
    if (file == null) return;
    setState(() => _busy = true);
    try {
      final updated = await ref.read(accountRepositoryProvider).uploadAvatar(filePath: file.path, fileName: file.name);
      await ref.read(authControllerProvider.notifier).replaceUser(updated);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('photoUpdated'))));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removePhoto() async {
    final s = context.s;
    setState(() => _busy = true);
    try {
      final updated = await ref.read(accountRepositoryProvider).removeAvatar();
      await ref.read(authControllerProvider.notifier).replaceUser(updated);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('photoRemoved'))));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final role = _user.role;
    // The photo may change while this screen is open.
    final avatarUrl = ref.watch(authControllerProvider).user?.avatarUrl;
    // The Super Admin checks the company name against the KYC documents.
    final kyc = role == UserRole.vendor ? ref.watch(vendorKycProvider).valueOrNull?.status : null;
    final companyLocked = kyc == KycStatus.pending || kyc == KycStatus.verified;
    String? required(String? v) => (v ?? '').trim().length < 2 ? s.t('required') : null;

    return Scaffold(
      appBar: AppBar(title: Text(s.t('editProfile'))),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Row(children: [
              UserAvatar(name: _user.name, avatarUrl: avatarUrl, radius: 36),
              const SizedBox(width: 16),
              Expanded(
                child: Wrap(spacing: 8, runSpacing: 4, children: [
                  AppButton(
                    key: const ValueKey('profile-photo'),
                    label: s.t(avatarUrl == null ? 'uploadPhoto' : 'changePhoto'),
                    icon: Icons.photo_camera_outlined,
                    size: AppButtonSize.sm,
                    variant: AppButtonVariant.outline,
                    onPressed: _busy ? null : _pickPhoto,
                  ),
                  if (avatarUrl != null)
                    AppButton(
                      key: const ValueKey('profile-photo-remove'),
                      label: s.t('removePhoto'),
                      size: AppButtonSize.sm,
                      variant: AppButtonVariant.ghost,
                      onPressed: _busy ? null : _removePhoto,
                    ),
                ]),
              ),
            ]),
            const SizedBox(height: 20),
            Text(s.t('personalInfo'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('profile-name'),
              controller: _name,
              textCapitalization: TextCapitalization.words,
              validator: required,
              decoration: InputDecoration(labelText: '${s.t('fullName')} *'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              initialValue: _user.email,
              enabled: false,
              decoration: InputDecoration(labelText: s.t('email'), helperText: s.t('emailFixed')),
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const ValueKey('profile-phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-() ]'))],
              decoration: InputDecoration(labelText: s.t('phoneNumber'), prefixIcon: const Icon(Icons.phone_outlined)),
            ),
            if (role == UserRole.attendee) ...[
              const SizedBox(height: 14),
              TextFormField(
                key: const ValueKey('profile-job'),
                controller: _jobTitle,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: s.t('jobTitle')),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const ValueKey('profile-company'),
                controller: _company,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: s.t('companyOrg')),
              ),
              const SizedBox(height: 14),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: TextFormField(
                    key: const ValueKey('profile-city'),
                    controller: _city,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(labelText: s.t('cityField')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    key: const ValueKey('profile-country'),
                    controller: _country,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(labelText: s.t('countryField')),
                  ),
                ),
              ]),
            ],
            const SizedBox(height: 14),
            TextFormField(
              key: const ValueKey('profile-bio'),
              controller: _bio,
              maxLines: 4,
              maxLength: 300,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: s.t('bioField'), alignLabelWithHint: true),
            ),
            if (role == UserRole.organizer || role == UserRole.vendor) ...[
              const SizedBox(height: 14),
              TextFormField(
                key: const ValueKey('profile-org'),
                controller: _org,
                enabled: !companyLocked,
                validator: companyLocked ? null : required,
                decoration: InputDecoration(
                  labelText: '${s.t(role == UserRole.vendor ? 'companyName' : 'organizationName')} *',
                  helperText: companyLocked ? s.t('companyLocked') : null,
                  helperMaxLines: 3,
                ),
              ),
            ],
            if (role == UserRole.attendee) ...[
              const SizedBox(height: 22),
              Text(s.t('preferences'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 4),
              Text(s.t('preferencesBody'), style: TextStyle(fontSize: 12.5, color: c.muted)),
              _label(s.t('slot_domain')),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final cat in categories)
                  FilterChip(
                    label: Text(categoryLabel(cat, s.locale.languageCode)),
                    selected: _categories.contains(cat),
                    onSelected: (on) => setState(() => on ? _categories.add(cat) : _categories.remove(cat)),
                  ),
              ]),
              _label(s.t('slot_city')),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final city in [null, ...cities])
                  ChoiceChip(
                    label: Text(city ?? s.t('anyOption')),
                    selected: _prefCity == city,
                    onSelected: (_) => setState(() => _prefCity = city),
                  ),
              ]),
              _label(s.t('slot_format')),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final f in [null, ...formats])
                  ChoiceChip(
                    label: Text(f == null ? s.t('anyOption') : s.t(_formatKey(f))),
                    selected: _format == f,
                    onSelected: (_) => setState(() => _format = f),
                  ),
              ]),
              const SizedBox(height: 16),
              TextFormField(
                controller: _budget,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(labelText: s.t('maxBudget'), hintText: s.t('noLimit'), suffixText: 'EGP'),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              key: const ValueKey('profile-save'),
              onPressed: _busy ? null : () => _save(companyLocked),
              child: _busy
                  ? SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: c.onPrimary))
                  : Text(s.t('saveChanges')),
            ),
          ],
        ),
      ),
    );
  }

  static String _formatKey(String f) => switch (f) {
        'ONLINE' => 'online',
        'HYBRID' => 'hybrid',
        _ => 'inPerson',
      };

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
      );
}
