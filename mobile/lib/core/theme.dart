import 'material.dart';

/// Every color a screen may use. Widgets read it with `context.colors`.
///
/// The light set is the team website's design tokens
/// (mmed555/event-smart `frontend/tailwind.config.ts` and the Tailwind slate
/// scale it uses); the dark set is the app's own extra. docs/DESIGN_SYSTEM.md
/// maps each token to its website name.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.brightness,
    required this.primary,
    required this.primaryFill,
    required this.primaryDark,
    required this.primarySoft,
    required this.onPrimary,
    required this.link,
    required this.ai,
    required this.aiFill,
    required this.aiSoft,
    required this.aiText,
    required this.aiBorder,
    required this.hero,
    required this.heroRaised,
    required this.onHero,
    required this.onHeroMuted,
    required this.onHeroAccent,
    required this.ink,
    required this.body,
    required this.muted,
    required this.border,
    required this.surface,
    required this.card,
    required this.field,
    required this.neutralBg,
    required this.success,
    required this.successBg,
    required this.successText,
    required this.warning,
    required this.warningBg,
    required this.warningText,
    required this.danger,
    required this.successFill,
    required this.dangerFill,
    required this.warningFill,
    required this.dangerBg,
    required this.dangerText,
    required this.onHeroSuccess,
    required this.onHeroWarning,
    required this.onHeroDanger,
    required this.heroTop,
    required this.qrBackground,
    required this.covers,
  });

  final Brightness brightness;

  /// Brand blue for icons, borders, selection and progress.
  final Color primary;

  /// Brand blue behind white text (buttons, my chat bubbles).
  final Color primaryFill;

  /// Strong blue text on [primarySoft].
  final Color primaryDark;
  final Color primarySoft;

  /// Text and icons on [primaryFill], [aiFill] and the status fills.
  final Color onPrimary;

  /// Blue text on [card] / [surface] (links, "Inspect ›").
  final Color link;

  /// AI accent (icons, borders) and its fill behind white text.
  final Color ai;
  final Color aiFill;
  final Color aiSoft;
  final Color aiText;
  final Color aiBorder;

  /// Dark "hero" surfaces in both themes: ticket pass, scanner, event header.
  final Color hero;
  final Color heroRaised;
  final Color onHero;
  final Color onHeroMuted;

  /// Light blue for a highlighted word on [hero] (blue-300).
  final Color onHeroAccent;

  /// Text: headings, body copy, secondary.
  final Color ink;
  final Color body;
  final Color muted;

  final Color border;

  /// Scaffold background.
  final Color surface;

  /// Cards, app bar, navigation bar, sheets.
  final Color card;

  /// Text field fill.
  final Color field;

  /// Neutral chip / track background.
  final Color neutralBg;

  final Color success;
  final Color successBg;
  final Color successText;
  final Color warning;
  final Color warningBg;
  final Color warningText;
  final Color danger;

  /// Success / danger / warning behind white text (approve, reject, delete buttons).
  final Color successFill;
  final Color dangerFill;
  final Color warningFill;
  final Color dangerBg;
  final Color dangerText;

  /// Status colors readable on [hero].
  final Color onHeroSuccess;
  final Color onHeroWarning;
  final Color onHeroDanger;

  /// Top of the event header gradient (over [hero]).
  final Color heroTop;

  /// Behind QR codes: always white so scanners read them in dark mode too.
  final Color qrBackground;

  /// Placeholder event covers (stand-ins for images, so dark in both themes).
  final List<Color> covers;

  bool get isDark => brightness == Brightness.dark;

  static const light = AppPalette(
    brightness: Brightness.light,
    primary: Color(0xFF2563EB), // brand.primary
    primaryFill: Color(0xFF2563EB),
    primaryDark: Color(0xFF1D4ED8), // blue-700: active nav text
    primarySoft: Color(0xFFEFF6FF), // blue-50
    onPrimary: Color(0xFFFFFFFF),
    link: Color(0xFF2563EB),
    ai: Color(0xFF4F46E5), // brand.ai, status.aiMatch
    aiFill: Color(0xFF4F46E5),
    aiSoft: Color(0xFFEEF2FF), // status.aiMatchBg
    aiText: Color(0xFF4F46E5),
    aiBorder: Color(0xFFC7D2FE), // indigo-200
    hero: Color(0xFF0F172A), // brand.sidebar (slate-900)
    heroRaised: Color(0xFF1E293B), // brand.header (slate-800)
    onHero: Color(0xFFFFFFFF),
    onHeroMuted: Color(0xFF94A3B8),
    onHeroAccent: Color(0xFF93C5FD),
    ink: Color(0xFF0F172A), // slate-900
    body: Color(0xFF334155), // slate-700
    muted: Color(0xFF64748B), // slate-500
    border: Color(0xFFE2E8F0), // slate-200
    surface: Color(0xFFF8FAFC), // brand.canvas
    card: Color(0xFFFFFFFF), // brand.surface
    field: Color(0xFFFFFFFF),
    neutralBg: Color(0xFFF1F5F9), // slate-100
    success: Color(0xFF10B981), // status.success
    successBg: Color(0xFFDCFCE7), // status.successBg
    successText: Color(0xFF047857), // Badge "green" text
    warning: Color(0xFFF59E0B), // status.pending
    warningBg: Color(0xFFFEF3C7), // status.pendingBg
    warningText: Color(0xFFB45309), // Badge "amber" text
    danger: Color(0xFFDC2626), // Button "danger" (status.error EF4444 is for dots)
    successFill: Color(0xFF059669), // Button "success"
    dangerFill: Color(0xFFDC2626),
    warningFill: Color(0xFFD97706),
    dangerBg: Color(0xFFFEE2E2), // status.errorBg
    dangerText: Color(0xFFB91C1C), // Badge "red" text
    onHeroSuccess: Color(0xFF34D399),
    onHeroWarning: Color(0xFFFBBF24),
    onHeroDanger: Color(0xFFFCA5A5),
    heroTop: Color(0xFF1E1B4B),
    qrBackground: Color(0xFFFFFFFF),
    covers: [Color(0xFF1E1B4B), Color(0xFF134E4A), Color(0xFF7C2D12), Color(0xFF1E3A8A), Color(0xFF3F3F46)],
  );

  static const dark = AppPalette(
    brightness: Brightness.dark,
    primary: Color(0xFF3B82F6),
    primaryFill: Color(0xFF2563EB),
    primaryDark: Color(0xFF93C5FD),
    primarySoft: Color(0xFF1C2B4D),
    onPrimary: Color(0xFFFFFFFF),
    link: Color(0xFF60A5FA),
    ai: Color(0xFF818CF8),
    aiFill: Color(0xFF4F46E5),
    aiSoft: Color(0xFF25244A),
    aiText: Color(0xFFC7D2FE),
    aiBorder: Color(0xFF3F3D7A),
    hero: Color(0xFF0B0E1D),
    heroRaised: Color(0xFF1A2033),
    onHero: Color(0xFFFFFFFF),
    onHeroMuted: Color(0xFF94A3B8),
    onHeroAccent: Color(0xFF93C5FD),
    ink: Color(0xFFF1F5F9),
    body: Color(0xFFCBD5E1),
    muted: Color(0xFF94A3B8),
    border: Color(0xFF3B3E45),
    surface: Color(0xFF1E1F23),
    card: Color(0xFF26282D),
    field: Color(0xFF2E3035),
    neutralBg: Color(0xFF34373D),
    success: Color(0xFF34D399),
    successBg: Color(0xFF0F3D2E),
    successText: Color(0xFF6EE7B7),
    warning: Color(0xFFFBBF24),
    warningBg: Color(0xFF3F2E0A),
    warningText: Color(0xFFFCD34D),
    danger: Color(0xFFF87171),
    successFill: Color(0xFF047857),
    dangerFill: Color(0xFFDC2626),
    warningFill: Color(0xFFD97706),
    dangerBg: Color(0xFF3F1518),
    dangerText: Color(0xFFFCA5A5),
    onHeroSuccess: Color(0xFF34D399),
    onHeroWarning: Color(0xFFFBBF24),
    onHeroDanger: Color(0xFFFCA5A5),
    heroTop: Color(0xFF1E1B4B),
    qrBackground: Color(0xFFFFFFFF),
    covers: [Color(0xFF1E1B4B), Color(0xFF134E4A), Color(0xFF7C2D12), Color(0xFF1E3A8A), Color(0xFF3F3F46)],
  );

  @override
  AppPalette copyWith() => this;

  /// Theme switches are instant (no cross-fade of every token).
  @override
  AppPalette lerp(AppPalette? other, double t) => t < 0.5 ? this : (other ?? this);
}

extension AppPaletteContext on BuildContext {
  /// The current light or dark palette.
  AppPalette get colors => Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

/// Corner radii of the website (`tailwind.config.ts`: lg 8, xl 12, 2xl 16, 3xl 24).
class AppRadii {
  static const sm = 8.0; // rounded-lg: small buttons
  static const md = 12.0; // rounded-xl: buttons, inputs, menus
  static const lg = 16.0; // rounded-2xl: cards, dialogs
  static const xl = 24.0; // rounded-3xl: sheets, hero panels
  static const pill = 999.0;
}

/// The website's three shadows (`soft`, `card`, `elevated`). In the dark
/// theme they are black and stronger, because slate shadows vanish on dark.
class AppShadows {
  static List<BoxShadow> soft(AppPalette c) => [
        BoxShadow(color: _tint(c, 0.05), blurRadius: 2, offset: const Offset(0, 1)),
        BoxShadow(color: _tint(c, 0.03), blurRadius: 1, offset: const Offset(0, 1)),
      ];

  static List<BoxShadow> card(AppPalette c) => [
        BoxShadow(color: _tint(c, 0.05), blurRadius: 6, spreadRadius: -1, offset: const Offset(0, 4)),
        BoxShadow(color: _tint(c, 0.05), blurRadius: 4, spreadRadius: -2, offset: const Offset(0, 2)),
      ];

  static List<BoxShadow> elevated(AppPalette c) => [
        BoxShadow(color: _tint(c, 0.08), blurRadius: 25, spreadRadius: -5, offset: const Offset(0, 20)),
        BoxShadow(color: _tint(c, 0.05), blurRadius: 10, spreadRadius: -6, offset: const Offset(0, 8)),
      ];

  static Color _tint(AppPalette c, double alpha) =>
      c.isDark ? c.hero.withValues(alpha: (alpha * 5).clamp(0, 1)) : c.hero.withValues(alpha: alpha);
}

/// Font families of the website (`tailwind.config.ts` `fontFamily`), bundled
/// in assets/fonts (see pubspec.yaml).
class AppFonts {
  static const latin = 'PlusJakartaSans';
  static const arabic = 'IBMPlexSansArabic';
  static const mono = 'JetBrainsMono';
}

class AppTheme {
  static ThemeData light(Locale locale) => build(AppPalette.light, locale);
  static ThemeData dark(Locale locale) => build(AppPalette.dark, locale);

  static ThemeData build(AppPalette c, Locale locale) {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppPalette.light.primary,
      brightness: c.brightness,
    ).copyWith(
      primary: c.primary,
      onPrimary: c.onPrimary,
      secondary: c.ai,
      error: c.danger,
      surface: c.card,
      onSurface: c.ink,
      onSurfaceVariant: c.muted,
      outline: c.muted,
      outlineVariant: c.border,
      surfaceContainerLowest: c.card,
      surfaceContainerLow: c.card,
      surfaceContainer: c.card,
      surfaceContainerHigh: c.card,
      surfaceContainerHighest: c.field,
    );

    // Same stack as the website: Plus Jakarta Sans for Latin text, IBM Plex
    // Sans Arabic for Arabic (and first in Arabic, as on the website's
    // `html[dir=rtl]`). Each covers what the other lacks.
    final arabic = locale.languageCode == 'ar';
    final family = arabic ? AppFonts.arabic : AppFonts.latin;
    final fallback = [arabic ? AppFonts.latin : AppFonts.arabic];

    final base = ThemeData(
      useMaterial3: true,
      brightness: c.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.surface,
      fontFamily: family,
      fontFamilyFallback: fallback,
      extensions: [c],
    );
    final text = base.textTheme.apply(bodyColor: c.ink, displayColor: c.ink);

    OutlineInputBorder border(Color color, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: BorderSide(color: color, width: w),
        );

    // Buttons dim to half opacity when disabled, as on the website.
    WidgetStateProperty<Color?> dimmed(Color color) =>
        WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? color.withValues(alpha: 0.5) : color);
    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.md));
    // Built from the theme's text style: a button's `textStyle` replaces the
    // ambient one instead of merging, so a bare TextStyle would lose the font.
    final buttonText = text.labelLarge!.copyWith(fontWeight: FontWeight.w600, fontSize: 14.5);

    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: c.card,
        foregroundColor: c.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        shape: Border(bottom: BorderSide(color: c.border)),
        titleTextStyle: text.titleLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w700, color: c.ink),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.field,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: border(c.border),
        enabledBorder: border(c.border),
        focusedBorder: border(c.primary, 1.5),
        errorBorder: border(c.danger),
        focusedErrorBorder: border(c.danger, 1.5),
        hintStyle: TextStyle(color: c.isDark ? c.muted : const Color(0xFF94A3B8)), // slate-400 placeholders
        labelStyle: TextStyle(color: c.muted),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          foregroundColor: c.onPrimary,
          minimumSize: const Size.fromHeight(48),
          shape: buttonShape,
          textStyle: buttonText,
        ).copyWith(backgroundColor: dimmed(c.primaryFill), foregroundColor: dimmed(c.onPrimary)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          foregroundColor: c.body,
          backgroundColor: c.card,
          side: BorderSide(color: c.border),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: c.link, shape: buttonShape, textStyle: buttonText),
      ),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: c.muted)),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.aiFill,
        foregroundColor: c.onPrimary,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.lg)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: c.primarySoft,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(text.labelSmall?.copyWith(fontWeight: FontWeight.w600)),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: c.link,
        unselectedLabelColor: c.muted,
        indicatorColor: c.primary,
        dividerColor: c.border,
        labelStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w700, fontSize: 13.5),
        unselectedLabelStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w500, fontSize: 13.5),
      ),
      cardTheme: CardThemeData(
        color: c.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          side: BorderSide(color: c.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        barrierColor: c.hero.withValues(alpha: 0.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.lg)),
        titleTextStyle: text.titleLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w700, color: c.ink),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: c.card,
        modalBarrierColor: c.hero.withValues(alpha: 0.6),
        showDragHandle: false,
        dragHandleColor: c.border,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl))),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          side: BorderSide(color: c.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.hero,
        contentTextStyle: text.bodyMedium?.copyWith(color: c.onHero, fontWeight: FontWeight.w500, fontSize: 13.5),
        actionTextColor: c.onHeroWarning,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.md)),
      ),
      // Filter pills: white with a slate border; the selected one is solid blue.
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: c.card,
        selectedColor: c.primaryFill,
        checkmarkColor: c.onPrimary,
        side: BorderSide(color: c.border),
        shape: const StadiumBorder(),
        labelStyle: text.labelLarge?.copyWith(color: c.body, fontWeight: FontWeight.w600, fontSize: 13),
        secondaryLabelStyle: text.labelLarge?.copyWith(color: c.onPrimary, fontWeight: FontWeight.w600, fontSize: 13),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.onPrimary : c.muted),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.primaryFill : c.neutralBg),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.primaryFill : c.border),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.primary, linearTrackColor: c.neutralBg),
      listTileTheme: ListTileThemeData(iconColor: c.muted, textColor: c.ink),
      dividerColor: c.border,
      dividerTheme: DividerThemeData(color: c.border, space: 1, thickness: 1),
    );
  }

  /// Monospace style for prices, ticket codes and counters (the website's
  /// JetBrains Mono). Without [color] it inherits the surrounding text color,
  /// so it follows the theme.
  static TextStyle mono({double size = 14, FontWeight weight = FontWeight.w600, Color? color}) => TextStyle(
        fontFamily: AppFonts.mono,
        fontFamilyFallback: const [AppFonts.arabic],
        fontSize: size,
        fontWeight: weight,
        color: color,
      );
}
