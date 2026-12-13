import '../core/material.dart';

import 'dart:io';

import '../core/api_client.dart';
import '../core/l10n.dart';
import '../core/theme.dart';

/// The website's card: white surface, 1px slate border, 16px corners and the
/// `soft` shadow. [elevated] uses the `card` shadow (lists that lift on tap).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    this.borderColor,
    this.elevated = false,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? borderColor;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        boxShadow: elevated ? AppShadows.card(c) : AppShadows.soft(c),
      ),
      child: Material(
        color: c.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          side: BorderSide(color: borderColor ?? c.border, width: borderColor == null ? 1 : 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// The website's Badge tones: gray, blue, ai, green, amber, red, dark.
/// (`success`, `warning`, `danger`, `neutral` and `info` are the old names
/// of green, amber, red, gray and blue.)
enum Tone { success, warning, danger, neutral, info, ai, dark }

/// The website's `Badge`: a pill with a tinted background, a hairline border
/// and an optional status dot.
class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, this.tone = Tone.neutral, this.dot = false});
  final String label;
  final Tone tone;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (bg, fg, dotColor) = switch (tone) {
      Tone.success => (c.successBg, c.successText, c.success),
      Tone.warning => (c.warningBg, c.warningText, c.warning),
      Tone.danger => (c.dangerBg, c.dangerText, c.danger),
      Tone.info => (c.primarySoft, c.link, c.primary),
      Tone.ai => (c.aiSoft, c.aiText, c.ai),
      Tone.dark => (c.hero, c.onHero, c.onHero),
      Tone.neutral => (c.neutralBg, c.body, c.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: tone == Tone.dark ? Colors.transparent : fg.withValues(alpha: 0.22)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (dot) ...[
          Container(width: 6, height: 6, decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle)),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: fg, fontSize: 12, fontWeight: tone == Tone.ai ? FontWeight.w600 : FontWeight.w500),
          ),
        ),
      ]),
    );
  }
}

/// The website's `Button` variants.
enum AppButtonVariant { primary, ai, outline, ghost, success, danger, link, dark }

/// The website's `Button` sizes: sm (small actions), md (default), lg (hero
/// actions). Heights are the phone adaptation: md keeps a 48px touch target.
enum AppButtonSize { sm, md, lg }

/// The website's `Button`: a variant, a size, an optional leading icon and a
/// loading state that shows a spinner and blocks taps.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.md,
    this.icon,
    this.loading = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  final bool loading;

  /// Fill the available width.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (bg, fg, side) = switch (variant) {
      AppButtonVariant.primary => (c.primaryFill, c.onPrimary, BorderSide.none),
      AppButtonVariant.ai => (c.aiFill, c.onPrimary, BorderSide.none),
      AppButtonVariant.success => (c.successFill, c.onPrimary, BorderSide.none),
      AppButtonVariant.danger => (c.dangerFill, c.onPrimary, BorderSide.none),
      AppButtonVariant.dark => (c.hero, c.onHero, BorderSide(color: c.hero)),
      AppButtonVariant.outline => (c.card, c.body, BorderSide(color: c.border)),
      AppButtonVariant.ghost => (Colors.transparent, c.body, BorderSide.none),
      AppButtonVariant.link => (Colors.transparent, c.link, BorderSide.none),
    };
    final (height, fontSize, radius, hPad) = switch (size) {
      AppButtonSize.sm => (38.0, 12.5, AppRadii.sm, 12.0),
      AppButtonSize.md => (48.0, 14.5, AppRadii.md, 16.0),
      AppButtonSize.lg => (54.0, 16.0, AppRadii.md, 20.0),
    };
    final disabled = onPressed == null || loading;
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: side);
    final style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(expand ? double.infinity : 0, height)),
      padding: variant == AppButtonVariant.link
          ? const WidgetStatePropertyAll(EdgeInsets.zero)
          : WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: hPad)),
      backgroundColor: WidgetStatePropertyAll(disabled ? bg.withValues(alpha: bg.a * 0.5) : bg),
      foregroundColor: WidgetStatePropertyAll(disabled ? fg.withValues(alpha: 0.6) : fg),
      overlayColor: WidgetStatePropertyAll(fg.withValues(alpha: 0.08)),
      elevation: const WidgetStatePropertyAll(0),
      shape: WidgetStatePropertyAll(shape),
      // From the theme's text style, which carries the font family.
      textStyle: WidgetStatePropertyAll(Theme.of(context)
          .textTheme
          .labelLarge
          ?.copyWith(fontSize: fontSize, fontWeight: size == AppButtonSize.lg ? FontWeight.w700 : FontWeight.w600)),
    );
    final lead = loading
        ? SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
        : icon == null
            ? null
            : Icon(icon, size: 18);
    final text = Text(label, overflow: TextOverflow.ellipsis);
    return TextButton(
      style: style,
      onPressed: disabled ? null : onPressed,
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (lead != null) ...[lead, const SizedBox(width: 8)],
          Flexible(child: text),
        ],
      ),
    );
  }
}

/// Empty / error placeholder used by every list screen.
class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool danger;

  factory MessageView.error(BuildContext context, Object error, VoidCallback onRetry) {
    // A server failure (5xx) reads like the website's 500 page (S09).
    final serverError = error is ApiException && (error.statusCode ?? 0) >= 500;
    return MessageView(
      icon: serverError ? Icons.cloud_off_outlined : Icons.error_outline,
      danger: true,
      title: context.tr(serverError ? 'err500Title' : 'couldNotLoad'),
      body: serverError ? context.tr('err500Body') : '${context.tr('couldNotLoadBody')}\n($error)',
      actionLabel: context.tr('tryAgain'),
      onAction: onRetry,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: danger ? context.colors.dangerBg : context.colors.primarySoft,
                borderRadius: BorderRadius.circular(AppRadii.xl),
              ),
              child: Icon(icon, size: 36, color: danger ? context.colors.danger : context.colors.primary),
            ),
            const SizedBox(height: 16),
            Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(body, style: TextStyle(color: context.colors.muted, height: 1.5), textAlign: TextAlign.center),
            if (actionLabel != null) ...[
              const SizedBox(height: 18),
              FilledButton(
                onPressed: onAction,
                style: FilledButton.styleFrom(minimumSize: const Size(160, 46)),
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: context.colors.hero,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Row(
        children: [
          Icon(Icons.wifi_off, size: 16, color: context.colors.onHeroWarning),
          const SizedBox(width: 10),
          Expanded(
            child: Text(context.tr('offline'), style: TextStyle(color: context.colors.onHero, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}

/// Small square standing in for an event cover image.
class EventThumb extends StatelessWidget {
  const EventThumb({super.key, this.size = 52, this.height, this.imageUrl, required this.seed, this.radius});
  final double size;

  /// Corner radius; the default is [AppRadii.md].
  final double? radius;
  final double? height;
  final String? imageUrl;
  final String seed;

  @override
  Widget build(BuildContext context) {
    final covers = context.colors.covers;
    final color = covers[seed.hashCode.abs() % covers.length];
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius ?? AppRadii.md),
      child: SizedBox(
        width: size,
        height: height ?? size,
        child: imageUrl == null
            ? ColoredBox(color: color, child: Icon(Icons.event, color: context.colors.onHero.withValues(alpha: 0.54)))
            : Image.network(imageUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => ColoredBox(color: color)),
      ),
    );
  }
}

void showError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error'), behavior: SnackBarBehavior.floating));
}

/// A user's photo, or their initial when there is none (or it cannot load).
/// [avatarUrl] is an http(s) address, or a file on this phone in mock mode.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.name, this.avatarUrl, this.radius = 26});
  final String name;
  final String? avatarUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final initial = Center(
      child: Text(name.trim().isEmpty ? '?' : name.trim()[0],
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: c.primary, fontSize: radius * 0.8)),
    );
    final url = avatarUrl;
    Widget image() => url!.startsWith('http')
        ? Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => initial)
        : Image.file(File(url), fit: BoxFit.cover, errorBuilder: (_, __, ___) => initial);
    return Container(
      width: radius * 2,
      height: radius * 2,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: c.primarySoft, shape: BoxShape.circle),
      child: url == null || url.isEmpty ? initial : image(),
    );
  }
}

/// The website's thin progress bar (completion of an order).
class ProgressLine extends StatelessWidget {
  const ProgressLine({super.key, required this.percent});
  final int percent;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: LinearProgressIndicator(
          value: percent.clamp(0, 100) / 100,
          minHeight: 8,
          color: context.colors.primary,
          backgroundColor: context.colors.neutralBg,
        ),
      );
}
