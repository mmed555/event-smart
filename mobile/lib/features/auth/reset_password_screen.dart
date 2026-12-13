import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n.dart';
import '../../core/material.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'auth_widgets.dart';

/// S04 on the website: the new password, with the strength meter and the
/// criteria checklist. [email] and [code] come from the previous steps; the
/// server checks the code when the password is saved.
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, required this.email, required this.code});
  final String email;
  final String code;

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _showPass = false;
  bool _showConfirm = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String get _p => _password.text;
  bool get _len => _p.length >= 8;
  bool get _case => RegExp('[A-Z]').hasMatch(_p) && RegExp('[a-z]').hasMatch(_p);
  bool get _num => RegExp('[0-9]').hasMatch(_p);
  bool get _special => RegExp('[^A-Za-z0-9]').hasMatch(_p);
  int get _count => [_len, _case, _num, _special].where((b) => b).length;
  bool get _ok => _count >= 3 && _len && _p == _confirm.text;

  Future<void> _save() async {
    if (_count < 3 || !_len) {
      setState(() => _error = context.tr('passwordTooWeak'));
      return;
    }
    if (_p != _confirm.text) {
      setState(() => _error = context.tr('passwordsMismatch'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).resetPassword(email: widget.email, code: widget.code, newPassword: _p);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('passwordResetDone'))));
      context.go('/sign-in');
    } catch (e) {
      if (mounted) setState(() => _error = authErrorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final (tierLabel, tierColor, tierFill) = _count <= 2
        ? (s.t('strengthWeak'), c.danger, 1 / 3)
        : _count == 3
            ? (s.t('strengthMedium'), c.warning, 2 / 3)
            : (s.t('strengthStrong'), c.success, 1.0);
    Widget crit(String label, bool met) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Icon(met ? Icons.check : Icons.close, size: 16, color: met ? c.success : c.border),
            const SizedBox(width: 8),
            Expanded(
                child:
                    Text(label, style: text.bodySmall?.copyWith(color: met ? c.body : c.muted, fontWeight: met ? FontWeight.w700 : FontWeight.w400))),
          ]),
        );
    return AuthPage(
      icon: Icons.shield_outlined,
      badge: s.t('securityReset'),
      title: s.t('newPasswordTitle'),
      subtitle: s.t('newPasswordBody'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('new-password'),
            controller: _password,
            obscureText: !_showPass,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: s.t('newPassword'),
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                  icon: Icon(_showPass ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _showPass = !_showPass)),
            ),
            onChanged: (_) => setState(() => _error = null),
          ),
          if (_p.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                  child: Text('${s.t('passwordStrength')}:',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall?.copyWith(color: c.muted))),
              Text(tierLabel, style: text.bodySmall?.copyWith(color: tierColor, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: tierFill, minHeight: 6, color: tierColor, backgroundColor: c.neutralBg),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(AppRadii.md), border: Border.all(color: c.border)),
            child: Column(children: [
              crit(s.t('critLength'), _len),
              crit(s.t('critCase'), _case),
              crit(s.t('critNumber'), _num),
              crit(s.t('critSpecial'), _special),
            ]),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('confirm-password'),
            controller: _confirm,
            obscureText: !_showConfirm,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: s.t('confirmPassword'),
              prefixIcon: const Icon(Icons.lock_outline),
              errorText: _confirm.text.isNotEmpty && _p != _confirm.text ? s.t('passwordsMismatch') : null,
              suffixIcon: IconButton(
                  icon: Icon(_showConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _showConfirm = !_showConfirm)),
            ),
            onChanged: (_) => setState(() => _error = null),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: c.dangerBg, borderRadius: BorderRadius.circular(AppRadii.md)),
              child: Text(_error!, key: const Key('reset-error'), style: text.bodySmall?.copyWith(color: c.dangerText, fontWeight: FontWeight.w600)),
            ),
          ],
          const SizedBox(height: 16),
          AppButton(
              key: const Key('save-password'),
              label: s.t('savePassword'),
              icon: Icons.arrow_forward,
              expand: true,
              loading: _busy,
              onPressed: _ok ? _save : null),
        ],
      ),
    );
  }
}
