import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n.dart';
import '../../core/material.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'auth_widgets.dart';

/// S03 on the website: asks for the email, then moves on to the 6-digit code.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _email = TextEditingController();
  bool _busy = false;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      showError(context, context.tr('invalidEmail'));
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).requestPasswordReset(email);
      if (mounted) setState(() => _sent = true);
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
    return AuthPage(
      icon: _sent ? Icons.mark_email_read_outlined : Icons.mail_outline,
      badge: s.t('accountRecovery'),
      title: s.t('forgotTitle'),
      subtitle: s.t('forgotBody'),
      tone: _sent ? Tone.success : Tone.info,
      child: _sent
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.t('codeSentTitle'),
                    textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(s.t('codeSentBody', {'email': _email.text.trim()}),
                    textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted)),
                const SizedBox(height: 16),
                AppButton(
                  key: const Key('enter-code'),
                  label: s.t('enterCodeNow'),
                  icon: Icons.arrow_forward,
                  expand: true,
                  onPressed: () => context.push('/verify-email?email=${Uri.encodeQueryComponent(_email.text.trim())}&purpose=reset'),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const Key('forgot-email'),
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(labelText: s.t('email'), prefixIcon: const Icon(Icons.mail_outline)),
                  onSubmitted: (_) => _send(),
                ),
                const SizedBox(height: 16),
                AppButton(key: const Key('send-code'), label: s.t('sendResetCode'), expand: true, loading: _busy, onPressed: _send),
              ],
            ),
    );
  }
}
