import 'dart:io';

import 'package:eviq_mobile/core/l10n.dart';
import 'package:eviq_mobile/core/material.dart';
import 'package:eviq_mobile/core/theme.dart';
import 'package:eviq_mobile/core/token_storage.dart';
import 'package:eviq_mobile/features/attendee/profile_screen.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:eviq_mobile/state/providers.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SignedIn extends TokenStorage {
  static const user = AppUser(id: 'u1', name: 'Ahmed Hassan', email: 'a@b.eg', role: UserRole.attendee);
  @override
  Future<String?> readToken() async => 'demo';
  @override
  Future<AuthSession?> readSession() async => const AuthSession(token: 'demo', user: user);
}

void main() {
  test('light and dark palettes differ where it matters', () {
    expect(AppPalette.light.isDark, isFalse);
    expect(AppPalette.dark.isDark, isTrue);
    expect(AppPalette.dark.surface, isNot(AppPalette.light.surface));
    expect(AppPalette.dark.ink, isNot(AppPalette.light.ink));
    // QR passes stay scannable: always dark modules on white.
    expect(AppPalette.dark.qrBackground, AppPalette.light.qrBackground);
  });

  test('screens take colors from the theme, never hard-coded', () {
    final offenders = <String>[];
    for (final dir in ['lib/features', 'lib/widgets']) {
      for (final f in Directory(dir).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final l = lines[i];
          if (RegExp(r'\bColors\.(?!transparent\b)\w+|Color\(0x|AppColors\.').hasMatch(l)) {
            offenders.add('${f.path}:${i + 1}: ${l.trim()}');
          }
        }
      }
    }
    expect(offenders, isEmpty, reason: 'Use context.colors (lib/core/theme.dart) instead.');
  });

  testWidgets('Account screen switches System / Light / Dark', (tester) async {
    final container = ProviderContainer(overrides: [tokenStorageProvider.overrideWithValue(_SignedIn())]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: Consumer(
        builder: (context, ref, _) => MaterialApp(
          theme: ThemeData(extensions: const [AppPalette.light]),
          darkTheme: ThemeData(brightness: Brightness.dark, extensions: const [AppPalette.dark]),
          themeMode: ref.watch(themeModeProvider),
          localizationsDelegates: const [S.delegate, GlobalWidgetsLocalizations.delegate],
          supportedLocales: S.supportedLocales,
          home: const ProfileScreen(),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(container.read(themeModeProvider), ThemeMode.system);
    BuildContext ctx() => tester.element(find.byType(ProfileScreen));

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(container.read(themeModeProvider), ThemeMode.dark);
    expect(ctx().colors.isDark, isTrue);

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(container.read(themeModeProvider), ThemeMode.light);
    expect(ctx().colors.isDark, isFalse);
  });
}
