import 'dart:io';

import 'package:eviq_mobile/core/l10n.dart';
import 'package:eviq_mobile/core/material.dart';
import 'package:eviq_mobile/core/theme.dart';
import 'package:eviq_mobile/widgets/common.dart';
import 'package:flutter_test/flutter_test.dart';

/// The website's design tokens (mmed555/event-smart `frontend/tailwind.config.ts`)
/// and the shared components built on them (docs/DESIGN_SYSTEM.md).
void main() {
  group('tokens', () {
    const light = AppPalette.light;

    test('brand colors are the website tailwind.config.ts', () {
      expect(light.primary, const Color(0xFF2563EB)); // brand.primary
      expect(light.ai, const Color(0xFF4F46E5)); // brand.ai
      expect(light.surface, const Color(0xFFF8FAFC)); // brand.canvas
      expect(light.card, const Color(0xFFFFFFFF)); // brand.surface
      expect(light.hero, const Color(0xFF0F172A)); // brand.sidebar
      expect(light.heroRaised, const Color(0xFF1E293B)); // brand.header
    });

    test('status colors and their backgrounds are the website', () {
      expect(light.success, const Color(0xFF10B981));
      expect(light.successBg, const Color(0xFFDCFCE7));
      expect(light.warning, const Color(0xFFF59E0B)); // status.pending
      expect(light.warningBg, const Color(0xFFFEF3C7));
      expect(light.dangerBg, const Color(0xFFFEE2E2)); // status.errorBg
      expect(light.aiSoft, const Color(0xFFEEF2FF)); // status.aiMatchBg
      // Badge text colors and button fills.
      expect(light.successText, const Color(0xFF047857));
      expect(light.warningText, const Color(0xFFB45309));
      expect(light.dangerText, const Color(0xFFB91C1C));
      expect(light.successFill, const Color(0xFF059669));
      expect(light.dangerFill, const Color(0xFFDC2626));
    });

    test('radii are the website scale', () {
      expect([AppRadii.sm, AppRadii.md, AppRadii.lg, AppRadii.xl], [8, 12, 16, 24]);
    });

    test('shadows exist in both themes and are stronger on dark', () {
      for (final shadows in [AppShadows.soft, AppShadows.card, AppShadows.elevated]) {
        final l = shadows(AppPalette.light), d = shadows(AppPalette.dark);
        expect(l, isNotEmpty);
        expect(d.first.color.a, greaterThan(l.first.color.a));
      }
    });

    test('status text stays readable on its background', () {
      double contrast(Color a, Color b) {
        final la = a.computeLuminance(), lb = b.computeLuminance();
        return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
      }

      for (final c in [AppPalette.light, AppPalette.dark]) {
        expect(contrast(c.successText, c.successBg), greaterThan(4.5), reason: 'success ${c.brightness}');
        expect(contrast(c.warningText, c.warningBg), greaterThan(4.5), reason: 'warning ${c.brightness}');
        expect(contrast(c.dangerText, c.dangerBg), greaterThan(4.5), reason: 'danger ${c.brightness}');
        expect(contrast(c.aiText, c.aiSoft), greaterThan(4.5), reason: 'ai ${c.brightness}');
        expect(contrast(c.ink, c.card), greaterThan(7), reason: 'ink ${c.brightness}');
        expect(contrast(c.muted, c.card), greaterThan(4.5), reason: 'muted ${c.brightness}');
      }
    });
  });

  group('fonts', () {
    test("the website's three families are bundled and declared", () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final family in [AppFonts.latin, AppFonts.arabic, AppFonts.mono]) {
        expect(pubspec, contains('family: $family'));
      }
      final assets = RegExp(r'asset: (assets/fonts/[\w-]+\.ttf)').allMatches(pubspec).map((m) => m[1]!).toList();
      expect(assets.length, 13); // 5 Jakarta + 4 Plex Arabic + 4 JetBrains Mono
      for (final a in assets) {
        expect(File(a).existsSync(), isTrue, reason: a);
      }
      expect(File('assets/fonts/OFL.txt').existsSync(), isTrue);
    });

    test('Latin text uses Plus Jakarta Sans, Arabic uses IBM Plex Sans Arabic, each falling back to the other', () {
      final en = AppTheme.light(const Locale('en'));
      final ar = AppTheme.light(const Locale('ar'));
      expect(en.textTheme.bodyMedium?.fontFamily, AppFonts.latin);
      expect(en.textTheme.bodyMedium?.fontFamilyFallback, contains(AppFonts.arabic));
      expect(ar.textTheme.bodyMedium?.fontFamily, AppFonts.arabic);
      expect(ar.textTheme.bodyMedium?.fontFamilyFallback, contains(AppFonts.latin));
      expect(AppTheme.mono().fontFamily, AppFonts.mono);
    });

    // A button, tab or snackbar `textStyle` replaces the ambient style, so a
    // style built without the family silently falls back to the system font.
    testWidgets('buttons, tabs, snackbars and chips keep the theme font', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(const Locale('en')),
        home: DefaultTabController(
          length: 1,
          child: Scaffold(
            appBar: AppBar(title: const Text('Title'), bottom: const TabBar(tabs: [Tab(text: 'Tab')])),
            body: Column(children: [
              FilledButton(onPressed: () {}, child: const Text('Filled')),
              OutlinedButton(onPressed: () {}, child: const Text('Outlined')),
              TextButton(onPressed: () {}, child: const Text('TextBtn')),
              AppButton(label: 'AppBtn', onPressed: () {}),
              ChoiceChip(label: const Text('Chip'), selected: false, onSelected: (_) {}),
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Snack'))),
                  child: const Text('Show'),
                ),
              ),
            ]),
          ),
        ),
      ));
      await tester.tap(find.text('Show'));
      await tester.pump(const Duration(milliseconds: 400));
      for (final label in ['Title', 'Tab', 'Filled', 'Outlined', 'TextBtn', 'AppBtn', 'Chip', 'Snack']) {
        final style = DefaultTextStyle.of(tester.element(find.text(label))).style;
        final merged = style.fontFamily ?? '';
        expect(merged, AppFonts.latin, reason: '$label lost the font');
      }
    });
  });

  group('components', () {
    Future<void> pump(WidgetTester tester, Widget child, {ThemeMode mode = ThemeMode.light}) => tester.pumpWidget(MaterialApp(
          theme: AppTheme.light(const Locale('en')),
          darkTheme: AppTheme.dark(const Locale('en')),
          themeMode: mode,
          localizationsDelegates: const [S.delegate],
          supportedLocales: S.supportedLocales,
          home: Scaffold(body: Center(child: child)),
        ));

    testWidgets('AppButton: every variant and size shows its label and taps', (tester) async {
      var taps = 0;
      for (final v in AppButtonVariant.values) {
        for (final size in AppButtonSize.values) {
          await pump(tester, AppButton(label: 'Go ${v.name}', variant: v, size: size, onPressed: () => taps++));
          await tester.tap(find.text('Go ${v.name}'));
        }
      }
      expect(taps, AppButtonVariant.values.length * AppButtonSize.values.length);
    });

    testWidgets('AppButton: loading and disabled do not fire; loading shows a spinner; md is a 48px target', (tester) async {
      var taps = 0;
      await pump(tester, AppButton(label: 'Save', loading: true, onPressed: () => taps++));
      await tester.tap(find.text('Save'), warnIfMissed: false);
      expect(taps, 0);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await pump(tester, const AppButton(label: 'Save', onPressed: null));
      await tester.tap(find.text('Save'), warnIfMissed: false);
      expect(taps, 0);

      await pump(tester, AppButton(label: 'Save', onPressed: () => taps++));
      expect(tester.getSize(find.byType(TextButton)).height, 48);
      await pump(tester, AppButton(label: 'Wide', expand: true, icon: Icons.add, onPressed: () {}));
      expect(find.byIcon(Icons.add), findsOneWidget);
    });

    testWidgets('StatusChip: the website tones, with an optional dot', (tester) async {
      await pump(tester, Wrap(children: [
        for (final t in Tone.values) StatusChip(t.name, tone: t, dot: t == Tone.success),
      ]));
      for (final t in Tone.values) {
        expect(find.text(t.name), findsOneWidget);
      }
      // Only the success chip has a dot.
      final dots = find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration! as BoxDecoration).shape == BoxShape.circle);
      expect(dots, findsOneWidget);
    });

    testWidgets('AppCard: 16px corners, slate border, soft shadow; taps', (tester) async {
      var taps = 0;
      await pump(tester, AppCard(onTap: () => taps++, child: const Text('Card')));
      final decoration = tester.widget<DecoratedBox>(find.descendant(of: find.byType(AppCard), matching: find.byType(DecoratedBox)).first).decoration as BoxDecoration;
      expect(decoration.borderRadius, BorderRadius.circular(AppRadii.lg));
      expect(decoration.boxShadow, AppShadows.soft(AppPalette.light));
      final material = tester.widget<Material>(find.descendant(of: find.byType(AppCard), matching: find.byType(Material)).first);
      expect((material.shape! as RoundedRectangleBorder).side.color, AppPalette.light.border);
      await tester.tap(find.text('Card'));
      expect(taps, 1);
    });

    testWidgets('inputs, sheets and dialogs use the website shapes', (tester) async {
      final theme = AppTheme.light(const Locale('en'));
      expect(theme.bottomSheetTheme.shape, const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl))));
      expect((theme.dialogTheme.shape! as RoundedRectangleBorder).borderRadius, BorderRadius.circular(AppRadii.lg));
      final border = theme.inputDecorationTheme.border! as OutlineInputBorder;
      expect(border.borderRadius, BorderRadius.circular(AppRadii.md));
      expect((theme.inputDecorationTheme.focusedBorder! as OutlineInputBorder).borderSide.color, AppPalette.light.primary);
      expect(theme.snackBarTheme.backgroundColor, AppPalette.light.hero);
    });

    testWidgets('both themes build', (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        await pump(tester, const Column(children: [AppCard(child: Text('x')), StatusChip('y', tone: Tone.ai)]), mode: mode);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
