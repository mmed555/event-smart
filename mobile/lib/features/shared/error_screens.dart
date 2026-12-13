import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n.dart';
import '../../core/material.dart';
import '../../core/theme.dart';
import '../../models/user.dart';
import '../../router.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// The layout shared by the website's error pages (S07, S08, S09): a big
/// icon tile, a badge, a title, a text and the actions.
class _ErrorPage extends StatelessWidget {
  const _ErrorPage(
      {required this.icon, required this.tone, required this.badge, required this.title, required this.body, required this.actions, this.extra});
  final IconData icon;
  final Tone tone;
  final String badge;
  final String title;
  final String body;
  final List<Widget> actions;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final (bg, fg) = switch (tone) {
      Tone.danger => (c.dangerBg, c.danger),
      Tone.warning => (c.warningBg, c.warning),
      _ => (c.primarySoft, c.primary),
    };
    return Scaffold(
      backgroundColor: c.surface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                        color: bg, borderRadius: BorderRadius.circular(AppRadii.xl), border: Border.all(color: fg.withValues(alpha: 0.2))),
                    child: Icon(icon, size: 48, color: fg),
                  ),
                ),
                const SizedBox(height: 20),
                Center(child: StatusChip(badge, tone: tone)),
                const SizedBox(height: 12),
                Text(title, textAlign: TextAlign.center, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w900, color: c.ink)),
                const SizedBox(height: 10),
                Text(body, textAlign: TextAlign.center, style: text.bodyMedium?.copyWith(color: c.muted, height: 1.6)),
                if (extra != null) ...[const SizedBox(height: 20), extra!],
                const SizedBox(height: 24),
                for (final a in actions) Padding(padding: const EdgeInsets.only(bottom: 10), child: a),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Where "home" is for whoever is looking at an error page.
String _homeRoute(WidgetRef ref) {
  final user = ref.read(authControllerProvider).user;
  return user == null ? '/sign-in' : homeFor(user.role);
}

String _roleKey(UserRole r) => switch (r) {
      UserRole.attendee => 'roleAttendee',
      UserRole.organizer => 'roleOrganizer',
      UserRole.vendor => 'roleVendor',
      UserRole.superAdmin => 'roleAdmin',
    };

/// S08: the server said 403 (or the app knows the role does not fit).
class ForbiddenScreen extends ConsumerWidget {
  const ForbiddenScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final user = ref.watch(authControllerProvider).user;
    return _ErrorPage(
      icon: Icons.gpp_bad_outlined,
      tone: Tone.danger,
      badge: s.t('err403Badge'),
      title: s.t('err403Title'),
      body: s.t('err403Body'),
      extra: user == null
          ? null
          : AppCard(
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: c.neutralBg, borderRadius: BorderRadius.circular(AppRadii.md)),
                  child: Icon(Icons.verified_user_outlined, color: c.body),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.t('activeAccount'), style: text.bodySmall?.copyWith(color: c.muted)),
                    Text(user.name, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                    Text(s.t(_roleKey(user.role)), style: text.bodySmall?.copyWith(color: c.body)),
                  ]),
                ),
              ]),
            ),
      actions: [
        AppButton(
            key: const Key('err-home'),
            label: s.t('goToDashboard'),
            icon: Icons.home_outlined,
            expand: true,
            onPressed: () => context.go(_homeRoute(ref))),
        AppButton(
          key: const Key('err-switch'),
          label: s.t('switchAccount'),
          icon: Icons.key_outlined,
          variant: AppButtonVariant.outline,
          expand: true,
          onPressed: () async {
            await ref.read(authControllerProvider.notifier).signOut();
            if (context.mounted) context.go('/sign-in');
          },
        ),
      ],
    );
  }
}

/// S09: the server failed (5xx). [onRetry] defaults to going back.
class ServerErrorScreen extends ConsumerWidget {
  const ServerErrorScreen({super.key, this.onRetry});
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    return _ErrorPage(
      icon: Icons.cloud_off_outlined,
      tone: Tone.danger,
      badge: s.t('err500Badge'),
      title: s.t('err500Title'),
      body: s.t('err500Body'),
      actions: [
        AppButton(
          key: const Key('err-retry'),
          label: s.t('retryRequest'),
          icon: Icons.refresh,
          variant: AppButtonVariant.danger,
          expand: true,
          onPressed: onRetry ?? () => context.canPop() ? context.pop() : context.go(_homeRoute(ref)),
        ),
        AppButton(
            key: const Key('err-home'),
            label: s.t('returnHome'),
            icon: Icons.home_outlined,
            variant: AppButtonVariant.outline,
            expand: true,
            onPressed: () => context.go(_homeRoute(ref))),
        AppButton(
            key: const Key('err-help'),
            label: s.t('helpCenter'),
            icon: Icons.help_outline,
            variant: AppButtonVariant.link,
            onPressed: () => context.push('/help')),
      ],
    );
  }
}

/// S07: no such route.
class NotFoundScreen extends ConsumerWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final user = ref.watch(authControllerProvider).user;
    return _ErrorPage(
      icon: Icons.explore_off_outlined,
      tone: Tone.warning,
      badge: s.t('err404Badge'),
      title: s.t('err404Title'),
      body: s.t('err404Body'),
      actions: [
        AppButton(
            key: const Key('err-home'),
            label: s.t('returnHome'),
            icon: Icons.home_outlined,
            variant: AppButtonVariant.dark,
            expand: true,
            onPressed: () => context.go(_homeRoute(ref))),
        if (user?.role == UserRole.attendee)
          AppButton(
              key: const Key('err-explore'),
              label: s.t('exploreEventsBtn'),
              icon: Icons.search,
              variant: AppButtonVariant.outline,
              expand: true,
              onPressed: () => context.go('/a/explore')),
        AppButton(
            key: const Key('err-help'),
            label: s.t('helpCenter'),
            icon: Icons.help_outline,
            variant: AppButtonVariant.outline,
            expand: true,
            onPressed: () => context.push('/help')),
      ],
    );
  }
}
