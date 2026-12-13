import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// UR-01: change the password. The server checks the current one.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _show = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = context.s;
    setState(() => _busy = true);
    try {
      await ref.read(accountRepositoryProvider).changePassword(current: _current.text, next: _next.text);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      context.pop();
      messenger.showSnackBar(SnackBar(content: Text(s.t('passwordChanged'))));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    InputDecoration deco(String label) => InputDecoration(
          labelText: label,
          suffixIcon: IconButton(
            tooltip: s.t(_show ? 'hidePassword' : 'showPassword'),
            icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            onPressed: () => setState(() => _show = !_show),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(s.t('changePassword'))),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            TextFormField(
              key: const ValueKey('pw-current'),
              controller: _current,
              obscureText: !_show,
              validator: (v) => (v ?? '').isEmpty ? s.t('required') : null,
              decoration: deco(s.t('currentPassword')),
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const ValueKey('pw-new'),
              controller: _next,
              obscureText: !_show,
              validator: (v) {
                final p = v ?? '';
                if (p.length < 8 || !RegExp('[0-9]').hasMatch(p)) return s.t('passwordRule');
                if (p == _current.text) return s.t('passwordSame');
                return null;
              },
              decoration: deco(s.t('newPassword')).copyWith(helperText: s.t('passwordRule')),
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const ValueKey('pw-confirm'),
              controller: _confirm,
              obscureText: !_show,
              validator: (v) => v != _next.text ? s.t('passwordMismatch') : null,
              decoration: deco(s.t('confirmPassword')),
            ),
            const SizedBox(height: 24),
            FilledButton(
              key: const ValueKey('pw-save'),
              onPressed: _busy ? null : _save,
              child: _busy
                  ? SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: context.colors.onPrimary))
                  : Text(s.t('changePassword')),
            ),
          ],
        ),
      ),
    );
  }
}
