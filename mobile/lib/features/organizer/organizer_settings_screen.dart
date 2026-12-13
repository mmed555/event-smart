import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/user.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// Organizer: organization profile and gate security (website
/// `OrganizerSettingsView`). Email and role never change here; the role
/// always comes from the server.
class OrganizerSettingsScreen extends ConsumerStatefulWidget {
  const OrganizerSettingsScreen({super.key});

  @override
  ConsumerState<OrganizerSettingsScreen> createState() => _OrganizerSettingsScreenState();
}

class _OrganizerSettingsScreenState extends ConsumerState<OrganizerSettingsScreen> {
  final _form = GlobalKey<FormState>();
  late final AppUser _user = ref.read(authControllerProvider).user!;
  late final _org = TextEditingController(text: _user.organizationName ?? '');
  late final _lead = TextEditingController(text: _user.name);
  late final _phone = TextEditingController(text: _user.phone ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _org.dispose();
    _lead.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = context.s;
    setState(() => _busy = true);
    try {
      final updated = await ref.read(accountRepositoryProvider).updateProfile(
            name: _lead.text.trim(),
            organizationName: _org.text.trim(),
            // The fields this screen does not show stay as they are.
            details: ProfileDetails(
                phone: _phone.text, bio: _user.bio, jobTitle: _user.jobTitle, company: _user.company, city: _user.city, country: _user.country),
          );
      await ref.read(authControllerProvider.notifier).replaceUser(updated);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('settingsSaved'))));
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
    String? required(String? v) => (v ?? '').trim().isEmpty ? s.t('required') : null;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('settingsSecurity'))),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text(s.t('settingsSecurityBody'), style: TextStyle(color: c.muted, fontSize: 12.5)),
            const SizedBox(height: 14),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('organizationProfile'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 14),
                TextFormField(
                  key: const ValueKey('settings-org'),
                  controller: _org,
                  validator: required,
                  decoration: InputDecoration(labelText: s.t('organizationName')),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey('settings-lead'),
                  controller: _lead,
                  validator: required,
                  decoration: InputDecoration(labelText: s.t('organizerLead')),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey('settings-email'),
                  initialValue: _user.email,
                  enabled: false,
                  decoration: InputDecoration(labelText: s.t('officialEmail')),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey('settings-phone'),
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(labelText: s.t('contactPhone')),
                ),
              ]),
            ),
            const SizedBox(height: 14),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('gateSecurity'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 10),
                Row(children: [
                  Icon(Icons.verified_user_outlined, size: 20, color: c.success),
                  const SizedBox(width: 8),
                  Expanded(child: Text(s.t('gateSecretLabel'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                ]),
                const SizedBox(height: 6),
                Text('HMAC-SHA256 · ${s.t('active').toUpperCase()}', style: AppTheme.mono(size: 12, color: c.successText)),
                const SizedBox(height: 8),
                Text(s.t('gateSecurityBody'), style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.5)),
              ]),
            ),
            const SizedBox(height: 14),
            AppButton(
              key: const ValueKey('settings-save'),
              label: s.t('saveSettings'),
              icon: Icons.save_outlined,
              expand: true,
              loading: _busy,
              onPressed: _save,
            ),
            const SizedBox(height: 8),
            AppButton(
              label: s.t('account'),
              icon: Icons.person_outline,
              variant: AppButtonVariant.ghost,
              expand: true,
              onPressed: () => context.go('/o/account'),
            ),
          ],
        ),
      ),
    );
  }
}
