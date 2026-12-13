import 'package:go_router/go_router.dart';

import '../../core/l10n.dart';
import '../../core/material.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

/// The card layout of the website's auth pages (forgot password, verify email,
/// reset password): an icon tile, a badge, a title, a short text, the form, and
/// a "back to sign in" link.
class AuthPage extends StatelessWidget {
  const AuthPage({
    super.key,
    required this.icon,
    required this.badge,
    required this.title,
    this.subtitle,
    required this.child,
    this.tone = Tone.info,
    this.showBack = true,
  });

  final IconData icon;
  final String badge;
  final String title;
  final String? subtitle;
  final Widget child;
  final Tone tone;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final (bg, fg) = switch (tone) {
      Tone.success => (c.successBg, c.success),
      Tone.ai => (c.aiSoft, c.ai),
      _ => (c.primarySoft, c.primary),
    };
    return Scaffold(
      backgroundColor: c.surface,
      appBar: AppBar(backgroundColor: c.surface),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: AppCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadii.lg)),
                        child: Icon(icon, size: 28, color: fg),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Center(child: StatusChip(badge, tone: tone)),
                    const SizedBox(height: 10),
                    Text(title, textAlign: TextAlign.center, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w900, color: c.ink)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 8),
                      Text(subtitle!, textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: c.muted, height: 1.5)),
                    ],
                    const SizedBox(height: 24),
                    child,
                    if (showBack) ...[
                      const SizedBox(height: 16),
                      Divider(color: c.border),
                      Center(
                        child: AppButton(
                          key: const Key('back-to-sign-in'),
                          label: context.tr('backToSignIn'),
                          icon: Icons.arrow_back,
                          variant: AppButtonVariant.link,
                          size: AppButtonSize.sm,
                          onPressed: () => context.go('/sign-in'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The server's `INVALID_CODE` as a friendly message; anything else as sent.
String authErrorText(BuildContext context, Object error) {
  final text = '$error';
  return text.contains('INVALID_CODE') || text.contains('wrong or has expired') ? context.tr('codeInvalid') : text;
}
