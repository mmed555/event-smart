import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../models/notification.dart';
import '../../models/service_order.dart';
import '../../models/user.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// `/a/notifications`, `/o/notifications`, ... — each role's area.
String notificationsRoute(UserRole role) => switch (role) {
      UserRole.attendee => '/a/notifications',
      UserRole.organizer => '/o/notifications',
      UserRole.vendor => '/v/notifications',
      UserRole.superAdmin => '/s/notifications',
    };

/// Title and one line of detail, in the user's language, from the type and
/// its data. Falls back to the server's text for unknown types or when data
/// the template needs is missing.
({String title, String body}) notificationText(S s, AppNotification n) {
  if (n.type == NotificationType.other) return (title: n.title, body: n.message);
  final args = <String, Object>{...n.data};
  final startsAt = DateTime.tryParse(n.data['startsAt'] ?? '');
  if (startsAt != null) args['when'] = stamp(startsAt, s.locale.languageCode);
  final score = double.tryParse(n.data['matchScore'] ?? '');
  if (score != null) args['percent'] = (score * 100).round();
  final total = int.tryParse(n.data['total'] ?? '');
  if (total != null) args['total'] = money(total);
  final status = n.data['status'];
  if (status != null) args['statusLabel'] = s.t('so_${serviceOrderStatusFromApi(status).name}');

  String fill(String key, String fallback) {
    // An empty value (e.g. no target for a platform issue) leaves no dangling "·".
    final text = s.t(key, args).replaceAll(RegExp(r'(\s*·\s*)+$'), '').replaceAll(RegExp(r'^(\s*·\s*)+'), '');
    if (!text.contains('{')) return text;
    return fallback.isNotEmpty ? fallback : text.replaceAll(RegExp(r'\s*\{\w+\}'), '').trim();
  }

  return (title: fill('nt_${n.type.name}', n.title), body: fill('nb_${n.type.name}', n.message));
}

/// "now", "5m", "3h", "2d", then the date.
String timeAgo(S s, DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return s.t('agoNow');
  if (d.inHours < 1) return s.t('agoMin', {'n': d.inMinutes});
  if (d.inDays < 1) return s.t('agoHour', {'n': d.inHours});
  if (d.inDays < 7) return s.t('agoDay', {'n': d.inDays});
  return eventDate(t, t, s.locale.languageCode);
}

/// Bell with the unread count, for each role's home app bar.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authControllerProvider).user?.role;
    final unread = ref.watch(unreadNotificationsProvider);
    if (role == null) return const SizedBox.shrink();
    return IconButton(
      key: const ValueKey('notification-bell'),
      tooltip: context.tr('notifications'),
      onPressed: () => context.push(notificationsRoute(role)),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread > 99 ? '99+' : '$unread'),
        backgroundColor: context.colors.dangerFill,
        textColor: context.colors.onPrimary,
        child: Icon(unread > 0 ? Icons.notifications : Icons.notifications_none),
      ),
    );
  }
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(notificationsProvider);
    final role = ref.watch(authControllerProvider).user?.role ?? UserRole.attendee;
    final controller = ref.read(notificationsProvider.notifier);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('notifications')),
        actions: [
          if ((async.valueOrNull?.unread ?? 0) > 0)
            TextButton(onPressed: controller.markAllRead, child: Text(s.t('markAllRead'))),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView.error(context, e, () => ref.invalidate(notificationsProvider)),
        data: (feed) => RefreshIndicator(
          onRefresh: controller.refresh,
          child: feed.items.isEmpty
              ? ListView(children: [
                  MessageView(icon: Icons.notifications_none, title: s.t('noNotifications'), body: s.t('noNotificationsBody')),
                ])
              : ListView.separated(
                  padding: const EdgeInsets.all(18),
                  itemCount: feed.items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final n = feed.items[i];
                    return _NotificationTile(
                      notification: n,
                      onTap: () {
                        controller.markRead(n.id);
                        final route = n.route(role);
                        if (route != null) context.push(route);
                      },
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});
  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.colors;
    final n = notification;
    final text = notificationText(s, n);
    return Material(
      color: n.read ? c.card : c.primarySoft,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: n.read ? c.border : c.primary.withValues(alpha: 0.25)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(shape: BoxShape.circle, color: n.read ? c.border : c.primary),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(text.title, style: TextStyle(fontWeight: n.read ? FontWeight.w500 : FontWeight.w700)),
                if (text.body.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(text.body, style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.35)),
                  ),
              ]),
            ),
            const SizedBox(width: 8),
            Text(timeAgo(s, n.createdAt), style: TextStyle(fontSize: 11.5, color: c.muted)),
          ]),
        ),
      ),
    );
  }
}

/// Row in the Account screen: "Notifications · 2 new".
class NotificationsTile extends ConsumerWidget {
  const NotificationsTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final role = ref.watch(authControllerProvider).user?.role;
    final unread = ref.watch(unreadNotificationsProvider);
    return ListTile(
      leading: const Icon(Icons.notifications_none),
      title: Text(s.t('notifications')),
      trailing: unread == 0
          ? null
          : Text(s.t('newCount', {'n': unread}), style: TextStyle(color: context.colors.link, fontWeight: FontWeight.w600)),
      onTap: role == null ? null : () => context.push(notificationsRoute(role)),
    );
  }
}
