import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../models/user.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../notifications/notifications_screen.dart';

/// Shared by every role: account card, language and theme switches, sign out.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final user = ref.watch(authControllerProvider).user;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('profile'))),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          if (user != null) AccountCard(user: user),
          if (user?.role == UserRole.attendee) ...[const SizedBox(height: 14), const _AttendeeStats()],
          const SizedBox(height: 14),
          const SettingsTiles(),
          const SizedBox(height: 14),
          const NotificationSettings(),
        ],
      ),
    );
  }
}

/// The website profile's three counters: active tickets, events booked, saved favorites.
class _AttendeeStats extends ConsumerWidget {
  const _AttendeeStats();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final c = context.colors;
    final bookings = ref.watch(myBookingsProvider).valueOrNull?.bookings ?? const [];
    final saved = ref.watch(favoritesProvider).valueOrNull?.length ?? 0;
    final active = bookings.fold<int>(0, (n, b) => n + b.activeTickets);
    final booked = {for (final b in bookings) if (b.status != BookingStatus.cancelled) b.eventId}.length;
    Widget stat(String key, IconData icon, int value) => Expanded(
          child: Column(children: [
            Icon(icon, size: 20, color: c.primary),
            const SizedBox(height: 6),
            Text('$value', key: ValueKey('stat-$key'), style: AppTheme.mono(size: 20, weight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(s.t(key), textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: c.muted)),
          ]),
        );
    return AppCard(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        stat('statActiveTickets', Icons.confirmation_number_outlined, active),
        stat('statEventsBooked', Icons.event_available_outlined, booked),
        stat('statSaved', Icons.favorite_border, saved),
      ]),
    );
  }
}

class AccountCard extends StatelessWidget {
  const AccountCard({super.key, required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: () => context.push('/${areaOf(user.role)}/profile/edit'),
        child: Row(children: [
          UserAvatar(name: user.name, avatarUrl: user.avatarUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(user.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
              Text(user.email, style: TextStyle(color: context.colors.muted, fontSize: 12.5)),
              const SizedBox(height: 4),
              if (user.jobTitle != null || user.company != null)
                Text([user.jobTitle, user.company].whereType<String>().join(' · '),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: context.colors.body, fontSize: 12.5)),
              const SizedBox(height: 4),
              StatusChip(context.tr('role_${user.role.name}'), tone: Tone.info),
            ]),
          ),
          IconButton(
            key: const ValueKey('edit-profile'),
            tooltip: context.tr('editProfile'),
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/${areaOf(user.role)}/profile/edit'),
          ),
        ]),
      );
}

/// The website's "Notifications" switches, saved at once through
/// `PATCH /users/me/notification-preferences`.
class NotificationSettings extends ConsumerWidget {
  const NotificationSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(notificationPrefsProvider);
    final prefs = async.valueOrNull;
    Future<void> change(NotificationPreferences next) async {
      try {
        await ref.read(notificationPrefsProvider.notifier).save(next);
      } catch (_) {
        if (context.mounted) showError(context, s.t('notifSaveFailed'));
      }
    }

    Widget tile(String key, String titleKey, bool value, NotificationPreferences Function(bool) update) => SwitchListTile(
          key: ValueKey('notif-$key'),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          title: Text(s.t(titleKey)),
          subtitle: Text(s.t('${titleKey}Sub'), style: TextStyle(fontSize: 12, color: context.colors.muted)),
          value: value,
          onChanged: prefs == null ? null : (v) => change(update(v)),
        );

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(s.t('notificationsTitle'), style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          ),
        ),
        if (async.hasError && prefs == null)
          Padding(padding: const EdgeInsets.all(16), child: Text('${async.error}', style: TextStyle(color: context.colors.danger)))
        else ...[
          tile('email', 'notifEmail', prefs?.emailEnabled ?? false, (v) => prefs!.copyWith(emailEnabled: v)),
          tile('sms', 'notifSms', prefs?.smsEnabled ?? false, (v) => prefs!.copyWith(smsEnabled: v)),
          tile('booking', 'notifBooking', prefs?.bookingUpdates ?? false, (v) => prefs!.copyWith(bookingUpdates: v)),
          tile('marketing', 'notifMarketing', prefs?.marketingAlerts ?? false, (v) => prefs!.copyWith(marketingAlerts: v)),
        ],
      ]),
    );
  }
}

class SettingsTiles extends ConsumerWidget {
  const SettingsTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(children: [
        ListTile(
          leading: const Icon(Icons.translate),
          title: Text(s.t('language')),
          trailing: Text(s.isArabic ? 'العربية' : 'English', style: TextStyle(color: context.colors.muted)),
          onTap: () => ref.read(localeProvider.notifier).toggle(),
        ),
        const Divider(height: 1),
        const _ThemeModeTile(),
        const Divider(height: 1),
        const NotificationsTile(),
        const Divider(height: 1),
        ListTile(
          leading: const Icon(Icons.lock_outline),
          title: Text(s.t('changePassword')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            final role = ref.read(authControllerProvider).user?.role;
            if (role != null) context.push('/${areaOf(role)}/profile/password');
          },
        ),
        const Divider(height: 1),
        ListTile(
          leading: Icon(Icons.logout, color: context.colors.danger),
          title: Text(s.t('signOut'), style: TextStyle(color: context.colors.danger)),
          onTap: () => ref.read(authControllerProvider.notifier).signOut(),
        ),
      ]),
    );
  }
}

/// System / Light / Dark. "System" follows the phone; the choice is remembered.
class _ThemeModeTile extends ConsumerWidget {
  const _ThemeModeTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final mode = ref.watch(themeModeProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.contrast, color: context.colors.body),
          const SizedBox(width: 16),
          Text(s.t('appearance'), style: Theme.of(context).textTheme.bodyLarge),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<ThemeMode>(
            key: const ValueKey('theme-mode'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: ThemeMode.system, icon: const Icon(Icons.brightness_auto_outlined, size: 18), label: Text(s.t('themeSystem'))),
              ButtonSegment(value: ThemeMode.light, icon: const Icon(Icons.light_mode_outlined, size: 18), label: Text(s.t('themeLight'))),
              ButtonSegment(value: ThemeMode.dark, icon: const Icon(Icons.dark_mode_outlined, size: 18), label: Text(s.t('themeDark'))),
            ],
            selected: {mode},
            onSelectionChanged: (v) => ref.read(themeModeProvider.notifier).set(v.first),
          ),
        ),
      ]),
    );
  }
}
