import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/mock_repositories.dart';
import '../../models/user.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// Sign in and Create account, both with role cards as in the design.
/// On Sign in the card is only checked against the role the server returns
/// (picking "Super Admin" does not make anyone an admin). On Create account
/// the card is the requested role; Super Admin cannot self-register.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _org = TextEditingController();
  bool _creating = false;
  bool _hidden = true;
  bool _busy = false;
  bool _terms = false;
  UserRole _role = UserRole.attendee;

  static const _signInRoles = [
    (UserRole.attendee, Icons.confirmation_number_outlined, 'roleAttendee', 'roleAttendeeSub'),
    (UserRole.organizer, Icons.event_note_outlined, 'roleOrganizer', 'roleOrganizerSub'),
    (UserRole.vendor, Icons.storefront_outlined, 'roleVendor', 'roleVendorSub'),
    (UserRole.superAdmin, Icons.shield_outlined, 'roleAdmin', 'roleAdminSub'),
  ];

  /// Super Admin accounts are created by the platform team, not here.
  static final _createRoles = _signInRoles.where((r) => r.$1 != UserRole.superAdmin).toList();

  bool get _needsOrg => _role == UserRole.organizer || _role == UserRole.vendor;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _org]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final s = context.s;
    if (!_form.currentState!.validate()) return;
    if (_creating && !_terms) {
      showError(context, s.t('acceptTerms'));
      return;
    }
    setState(() => _busy = true);
    try {
      final auth = ref.read(authControllerProvider.notifier);
      if (_creating) {
        final signedIn = await auth.register(
          name: _name.text,
          email: _email.text,
          password: _password.text,
          role: _role,
          organizationName: _needsOrg ? _org.text : null,
        );
        if (!signedIn && mounted) {
          // The team backend: verify the email with the token it sent, then sign in.
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('checkEmailToVerify'))));
          context.push('/verify-email?email=${Uri.encodeQueryComponent(_email.text.trim())}');
        }
      } else {
        await auth.signIn(_email.text, _password.text, asRole: _role);
      }
      // The router redirect takes over from here.
    } on WrongRoleException catch (e) {
      if (mounted) showError(context, s.t('wrongRole', {'role': s.t(_labelOf(e.picked))}));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _labelOf(UserRole role) => _signInRoles.firstWhere((r) => r.$1 == role).$3;

  void _fillDemo(AppUser user) {
    setState(() {
      _creating = false;
      _role = user.role;
    });
    _email.text = user.email;
    _password.text = MockStore.demoPassword;
  }

  /// 0..4 rough strength for the bar under the password field.
  int get _strength {
    final p = _password.text;
    var score = 0;
    if (p.length >= 8) score++;
    if (RegExp(r'[0-9]').hasMatch(p)) score++;
    if (RegExp(r'[A-Z]').hasMatch(p)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) score++;
    return score;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final title = _creating ? s.t('createYourAccount') : s.t('welcomeBack');
    final subtitle = _creating ? s.t('chooseRole') : s.t('signInSubtitle');

    return Scaffold(
      backgroundColor: context.colors.card,
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
            children: [
              Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: context.colors.aiFill, borderRadius: BorderRadius.circular(12)),
                  child: Icon(Icons.auto_awesome, color: context.colors.onPrimary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Eviq', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                    Text(s.t('tagline'), style: TextStyle(color: context.colors.muted, fontSize: 12)),
                  ]),
                ),
                OutlinedButton(
                  onPressed: () => ref.read(localeProvider.notifier).toggle(),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(48, 40), shape: const StadiumBorder()),
                  child: Text(s.isArabic ? 'EN' : 'ع'),
                ),
              ]),
              const SizedBox(height: 32),
              Text(title, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(subtitle, style: TextStyle(color: context.colors.muted)),
              const SizedBox(height: 22),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: false, label: Text(s.t('signIn'))),
                  ButtonSegment(value: true, label: Text(s.t('createAccount'))),
                ],
                selected: {_creating},
                onSelectionChanged: (v) => setState(() {
                  _creating = v.first;
                  if (_creating && _role == UserRole.superAdmin) _role = UserRole.attendee;
                }),
              ),
              const SizedBox(height: 20),
              Text(s.t(_creating ? 'iAmA' : 'signInAs'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 8),
              _RoleGrid(
                roles: _creating ? _createRoles : _signInRoles,
                selected: _role,
                onSelect: (r) => setState(() => _role = r),
              ),
              const SizedBox(height: 16),
              if (_creating) ...[
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(labelText: s.t('fullName')),
                  validator: (v) => (v == null || v.trim().length < 2) ? s.t('required') : null,
                ),
                if (_needsOrg) ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _org,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(labelText: s.t(_role == UserRole.vendor ? 'companyName' : 'organizationName')),
                    validator: (v) => (v == null || v.trim().isEmpty) ? s.t('required') : null,
                  ),
                ],
                const SizedBox(height: 14),
              ],
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: s.t('email')),
                validator: (v) => (v == null || !v.contains('@')) ? s.t('invalidEmail') : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                obscureText: _hidden,
                autofillHints: [_creating ? AutofillHints.newPassword : AutofillHints.password],
                onChanged: _creating ? (_) => setState(() {}) : null,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: s.t('password'),
                  suffixIcon: IconButton(
                    tooltip: s.t('password'),
                    icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  ),
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) return s.t('required');
                  if (_creating && (v.length < 8 || !RegExp(r'[0-9]').hasMatch(v))) return s.t('passwordRule');
                  return null;
                },
              ),
              if (_creating) ...[
                const SizedBox(height: 8),
                Row(children: [
                  for (var i = 0; i < 4; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: i < _strength
                              ? (_strength <= 1 ? context.colors.danger : (_strength == 2 ? context.colors.warning : context.colors.success))
                              : context.colors.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ],
                ]),
                const SizedBox(height: 10),
                CheckboxListTile(
                  value: _terms,
                  onChanged: (v) => setState(() => _terms = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(s.t('agreeTerms'), style: const TextStyle(fontSize: 13)),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppButton(
                    key: const Key('read-terms'),
                    label: s.t('agreeTermsLink'),
                    variant: AppButtonVariant.link,
                    size: AppButtonSize.sm,
                    onPressed: () => context.push('/terms'),
                  ),
                ),
              ] else
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(onPressed: () => context.push('/forgot-password'), child: Text(s.t('forgotPassword'))),
                ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: context.colors.onPrimary))
                    : Text(_creating ? s.t('createAccount') : s.t('signIn')),
              ),
              if (!_creating) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: context.colors.primarySoft, borderRadius: BorderRadius.circular(12)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.info_outline, size: 16, color: context.colors.primaryDark),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(s.t('roleHint'), style: TextStyle(fontSize: 12.5, color: context.colors.primaryDark, height: 1.45)),
                    ),
                  ]),
                ),
              ],
              if (AppConfig.useMock && !_creating) ...[
                const SizedBox(height: 20),
                Text(s.t('demoAccounts'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.colors.muted)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final u in MockStore.demoUsers)
                    ActionChip(
                      label: Text(s.t('role_${u.role.name}')),
                      onPressed: () => _fillDemo(u),
                    ),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Role cards: all the same size (an odd last card is centred), and a short
/// blue flash + glow when a card is picked.
class _RoleGrid extends StatelessWidget {
  const _RoleGrid({required this.roles, required this.selected, required this.onSelect});
  final List<(UserRole, IconData, String, String)> roles;
  final UserRole selected;
  final ValueChanged<UserRole> onSelect;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    // One height for every card, from the font size the phone uses, so a
    // two-line subtitle never makes one card taller than the others.
    final height = 24 + 24 + 10 + scaler.scale(15) * 1.4 + 2 + scaler.scale(11.5) * 1.45 * 2 + 4;
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - 10) / 2;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        alignment: WrapAlignment.center,
        children: [
          for (final (role, icon, title, sub) in roles)
            SizedBox(
              width: w,
              height: height,
              child: _RoleCard(
                icon: icon,
                title: context.tr(title),
                subtitle: context.tr(sub),
                selected: role == selected,
                onTap: () => onSelect(role),
              ),
            ),
        ],
      );
    });
  }
}

class _RoleCard extends StatefulWidget {
  const _RoleCard({required this.icon, required this.title, required this.subtitle, required this.selected, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_RoleCard> createState() => _RoleCardState();
}

class _RoleCardState extends State<_RoleCard> with SingleTickerProviderStateMixin {
  // 0 -> 1 right after the card is picked: drives the blue flash.
  late final _flash = AnimationController(vsync: this, duration: const Duration(milliseconds: 550), value: 1);
  bool _pressed = false;

  @override
  void didUpdateWidget(_RoleCard old) {
    super.didUpdateWidget(old);
    if (widget.selected && !old.selected) _flash.forward(from: 0);
  }

  @override
  void dispose() {
    _flash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    return AnimatedScale(
      scale: _pressed ? 0.96 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: AnimatedBuilder(
        animation: _flash,
        builder: (context, child) {
          final burst = sel ? Curves.easeOut.transform(1 - _flash.value) : 0.0;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              color: sel
                  ? Color.lerp(
                      context.colors.primarySoft,
                      Color.alphaBlend(context.colors.primary.withValues(alpha: 0.3), context.colors.card),
                      burst,
                    )
                  : context.colors.card,
              borderRadius: BorderRadius.circular(16),
              // Same border width selected or not: a thicker border shrinks the space
              // inside the card and made a word wrap to the next line.
              border: Border.all(color: sel ? context.colors.primary : context.colors.border, width: 1.6),
              boxShadow: sel
                  ? [
                      BoxShadow(
                        color: context.colors.primary.withValues(alpha: 0.18 + 0.27 * burst),
                        blurRadius: 10 + 16 * burst,
                        spreadRadius: 4 * burst,
                      ),
                    ]
                  : const [],
            ),
            child: child,
          );
        },
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            splashColor: context.colors.primary.withValues(alpha: 0.22),
            highlightColor: context.colors.primary.withValues(alpha: 0.08),
            onTapDown: (_) => setState(() => _pressed = true),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: () {
              setState(() => _pressed = false);
              widget.onTap();
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Icon(widget.icon,
                        key: ValueKey(sel), color: sel ? context.colors.primary : context.colors.muted, size: 24),
                  ),
                  const Spacer(),
                  AnimatedScale(
                    scale: sel ? 1 : 0,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutBack,
                    child: Icon(Icons.check_circle, size: 20, color: context.colors.primary),
                  ),
                ]),
                const SizedBox(height: 10),
                Text(widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: sel ? context.colors.primaryDark : context.colors.ink)),
                const SizedBox(height: 2),
                Text(widget.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, height: 1.3, color: context.colors.muted)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
