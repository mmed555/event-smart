import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config.dart';
import '../../core/l10n.dart';
import '../../core/material.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'auth_widgets.dart';

/// S05 on the website: the 6-digit code. `purpose` is `verify` (activates the
/// account, then sign in) or `reset` (the code goes on to the new-password
/// screen; the server checks it when the password is saved).
///
/// Against the team backend the email carries a long token instead of a
/// 6-digit code: one text field takes it (pasted).
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, required this.email, this.purpose = 'verify'});
  final String email;
  final String purpose;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  static const _resendSeconds = 60;
  final _controllers = List.generate(6, (_) => TextEditingController());
  final _nodes = List.generate(6, (_) => FocusNode());
  Timer? _timer;
  int _left = _resendSeconds;
  bool _busy = false;
  bool _done = false;
  String? _error;

  final _token = TextEditingController();

  bool get _reset => widget.purpose == 'reset';

  /// The team backend emails a token, not a 6-digit code.
  bool get _tokenMode => !AppConfig.useMock;
  String get _code => _tokenMode ? _token.text.trim() : _controllers.map((c) => c.text).join();
  bool get _complete => _tokenMode ? _code.isNotEmpty : _code.length >= 6;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _left = _resendSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _token.dispose();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  void _onChanged(int i, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    setState(() => _error = null);
    if (digits.length > 1) {
      // Pasted code: spread it over the boxes.
      for (var k = 0; k < 6; k++) {
        _controllers[k].text = k < digits.length ? digits[k] : '';
      }
      _nodes[digits.length >= 6 ? 5 : digits.length].requestFocus();
      return;
    }
    _controllers[i].text = digits;
    if (digits.isNotEmpty && i < 5) _nodes[i + 1].requestFocus();
    if (digits.isEmpty && i > 0 && value.isEmpty) _nodes[i - 1].requestFocus();
  }

  Future<void> _verify() async {
    final code = _code;
    if (!_complete) return;
    if (_reset) {
      context.go('/reset-password?email=${Uri.encodeQueryComponent(widget.email)}&code=${Uri.encodeQueryComponent(code)}');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).verifyEmail(email: widget.email, code: code);
      if (!mounted) return;
      setState(() => _done = true);
    } catch (e) {
      if (mounted) setState(() => _error = authErrorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      final repo = ref.read(authRepositoryProvider);
      await (_reset ? repo.requestPasswordReset(widget.email) : repo.resendVerification(widget.email));
      if (!mounted) return;
      _startTimer();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('newCodeSent'))));
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final mm = '00:${_left.toString().padLeft(2, '0')}';
    return AuthPage(
      icon: _done ? Icons.check_circle_outline : Icons.mark_email_read_outlined,
      badge: s.t('verifyBadge'),
      title: s.t('verifyTitle'),
      tone: Tone.success,
      child: _done
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.t('verifiedOk'),
                    textAlign: TextAlign.center, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: c.success)),
                const SizedBox(height: 6),
                Text(s.t('verifiedRedirect'), textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: c.muted)),
                const SizedBox(height: 16),
                AppButton(key: const Key('verified-continue'), label: s.t('signIn'), expand: true, onPressed: () => context.go('/sign-in')),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.t(_tokenMode ? 'verifyBodyToken' : 'verifyBody'), textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: c.muted)),
                const SizedBox(height: 4),
                Text(widget.email,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.ltr,
                    style: text.bodySmall?.copyWith(fontWeight: FontWeight.w700, color: c.ink)),
                const SizedBox(height: 20),
                if (_tokenMode)
                  TextField(
                    key: const Key('token-field'),
                    controller: _token,
                    autofocus: true,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(labelText: s.t('tokenLabel'), hintText: s.t('tokenHint')),
                    onChanged: (_) => setState(() => _error = null),
                  )
                else
                  Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < 6; i++)
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 44, minHeight: 52, maxHeight: 52),
                              child: TextField(
                                key: Key('otp-$i'),
                                controller: _controllers[i],
                                focusNode: _nodes[i],
                                autofocus: i == 0,
                                textAlign: TextAlign.center,
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                style: text.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                                decoration: InputDecoration(
                                  counterText: '',
                                  contentPadding: EdgeInsets.zero,
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(AppRadii.md),
                                    borderSide: BorderSide(
                                        color: _controllers[i].text.isEmpty ? c.border : c.success, width: _controllers[i].text.isEmpty ? 1 : 2),
                                  ),
                                ),
                                onChanged: (v) => _onChanged(i, v),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!,
                      key: const Key('otp-error'),
                      textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(color: c.danger, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: 20),
                AppButton(
                  key: const Key('verify-continue'),
                  label: s.t('verifyContinue'),
                  icon: Icons.arrow_forward,
                  variant: AppButtonVariant.success,
                  expand: true,
                  loading: _busy,
                  onPressed: _complete ? _verify : null,
                ),
                const SizedBox(height: 12),
                Center(
                  child: _left <= 0
                      ? AppButton(
                          key: const Key('resend-code'),
                          label: s.t('resendNow'),
                          icon: Icons.refresh,
                          variant: AppButtonVariant.link,
                          size: AppButtonSize.sm,
                          onPressed: _resend,
                        )
                      : Text(s.t('resendIn', {'time': mm}), style: text.bodySmall?.copyWith(color: c.muted)),
                ),
              ],
            ),
    );
  }
}
