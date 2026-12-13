import '../core/material.dart';
import 'package:go_router/go_router.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../models/user.dart';
import 'nav_config.dart';
import 'sheet_observer.dart';

/// Colors of a role's navigation: icon, soft background and text of the
/// active item (the website's `activeItemBg` / `activeIconColor`).
({Color icon, Color bg, Color text}) navAccent(AppPalette c, NavAccent accent) => switch (accent) {
      NavAccent.blue => (icon: c.primary, bg: c.primarySoft, text: c.primaryDark),
      NavAccent.indigo => (icon: c.ai, bg: c.aiSoft, text: c.aiText),
      NavAccent.emerald => (icon: c.successFill, bg: c.successBg, text: c.successText),
    };

/// The app's navigation for every role: a bottom bar with the main tabs and a
/// "More" tab that opens the rest, grouped as on the website's sidebar. What
/// is where comes from `nav_config.dart`; the AI assistant button floats above
/// the bar for the roles that have no AI tab.
class RoleShell extends StatelessWidget {
  const RoleShell({super.key, required this.shell, required this.role});
  final StatefulNavigationShell shell;
  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final nav = navFor(role);
    final c = context.colors;
    final accent = navAccent(c, nav.accent);
    final branches = nav.branches;
    assert(branches.length == shell.route.branches.length, 'nav_config.dart and router.dart disagree on the tabs of $role');

    final bar = nav.bar;
    final more = nav.more;
    final current = branches[shell.currentIndex];
    // The More tab is selected while one of its destinations is open.
    final moreIndex = more.isEmpty ? -1 : bar.length;
    final selected = current.inBar ? bar.indexOf(current) : moreIndex;

    void open(NavDestination d) {
      if (d.pushed) {
        context.push(d.route);
      } else {
        final branch = branches.indexOf(d);
        shell.goBranch(branch, initialLocation: branch == shell.currentIndex);
      }
    }

    final theme = Theme.of(context);
    return Scaffold(
      body: shell,
      // Hidden while a bottom sheet is open: it would cover the sheet's fields.
      floatingActionButton: nav.aiRoute == null
          ? null
          : ValueListenableBuilder<bool>(
              valueListenable: sheetTracker.isOpen,
              builder: (_, sheetOpen, __) => sheetOpen
                  ? const SizedBox.shrink()
                  : FloatingActionButton.small(
                      heroTag: 'ai-assistant',
                      tooltip: context.tr('aiTitle'),
                      onPressed: () => context.push(nav.aiRoute!),
                      child: const Icon(Icons.auto_awesome),
                    ),
            ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.border))),
        child: Theme(
          // The active item uses the role's accent, as in the website's sidebar.
          data: theme.copyWith(
            navigationBarTheme: theme.navigationBarTheme.copyWith(
              indicatorColor: accent.bg,
              indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadii.md)),
              iconTheme: WidgetStateProperty.resolveWith(
                  (s) => IconThemeData(color: s.contains(WidgetState.selected) ? accent.icon : c.muted, size: 24)),
              labelTextStyle: WidgetStateProperty.resolveWith((s) => theme.textTheme.labelSmall?.copyWith(
                    fontSize: 11,
                    fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
                    color: s.contains(WidgetState.selected) ? accent.text : c.muted,
                  )),
            ),
          ),
          child: NavigationBar(
            selectedIndex: selected < 0 ? 0 : selected,
            onDestinationSelected: (i) => i == moreIndex ? showMoreSheet(context, nav, current, open) : open(bar[i]),
            destinations: [
              for (final d in bar)
                NavigationDestination(
                  key: ValueKey('nav-${d.id}'),
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.selectedIcon),
                  label: context.tr(d.labelKey),
                ),
              if (more.isNotEmpty)
                NavigationDestination(
                  key: const ValueKey('nav-more'),
                  icon: const Icon(Icons.more_horiz),
                  selectedIcon: const Icon(Icons.more_horiz),
                  label: context.tr('more'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The "More" sheet: the destinations that are not in the bar, under the
/// website's section headings. [open] navigates (it is called after the sheet
/// has closed).
Future<void> showMoreSheet(BuildContext context, RoleNav nav, NavDestination current, void Function(NavDestination) open) async {
  final picked = await showModalBottomSheet<NavDestination>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _MoreSheet(nav: nav, current: current),
  );
  if (picked != null && context.mounted) open(picked);
}

class _MoreSheet extends StatelessWidget {
  const _MoreSheet({required this.nav, required this.current});
  final RoleNav nav;
  final NavDestination current;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = navAccent(c, nav.accent);
    // Ungrouped first, then each section in the order it first appears.
    final sections = <String?, List<NavDestination>>{};
    for (final d in [...nav.more.where((d) => d.sectionKey == null), ...nav.more.where((d) => d.sectionKey != null)]) {
      sections.putIfAbsent(d.sectionKey, () => []).add(d);
    }
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          key: const ValueKey('more-sheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(context.tr('more'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            for (final entry in sections.entries) ...[
              if (entry.key != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
                  child: Text(
                    context.tr(entry.key!).toUpperCase(),
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: c.muted),
                  ),
                ),
              for (final d in entry.value) _MoreRow(destination: d, active: d == current, accent: accent),
            ],
          ],
        ),
      ),
    );
  }
}

class _MoreRow extends StatelessWidget {
  const _MoreRow({required this.destination, required this.active, required this.accent});
  final NavDestination destination;
  final bool active;
  final ({Color icon, Color bg, Color text}) accent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: active ? accent.bg : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          side: BorderSide(color: active ? accent.icon.withValues(alpha: 0.25) : Colors.transparent),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('more-${destination.id}'),
          onTap: () => Navigator.pop(context, destination),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(children: [
              Icon(active ? destination.selectedIcon : destination.icon, size: 22, color: active ? accent.icon : c.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  context.tr(destination.labelKey),
                  style: TextStyle(fontSize: 14.5, fontWeight: active ? FontWeight.w700 : FontWeight.w500, color: active ? accent.text : c.ink),
                ),
              ),
              Icon(Icons.chevron_right, size: 20, color: c.muted),
            ]),
          ),
        ),
      ),
    );
  }
}
