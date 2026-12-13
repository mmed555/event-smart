import 'json.dart';
import 'user.dart';

/// What a notification is about (schema NOTIFICATIONS.type). The app
/// writes the text itself from [type] + [AppNotification.data] in the user's
/// language; the server's `title` / `message` are the fallback for types this
/// app version does not know.
enum NotificationType {
  // Attendee
  bookingConfirmed,
  eventReminder,
  aiMatch,
  waitlistPromoted,
  eventCancelled,
  // Organizer
  eventApproved,
  eventRejected,
  quoteReceived,
  serviceOrderUpdated,
  // Vendor
  rfqReceived,
  quoteAccepted,
  quoteLost,
  serviceOrderCreated,
  kycVerified,
  kycRejected,
  reviewReceived,
  // Super Admin
  eventSubmitted,
  kycSubmitted,
  // Unknown to this app version
  other,
}

/// camelCase <-> SCREAMING_SNAKE_CASE (`bookingConfirmed` <-> `BOOKING_CONFIRMED`).
String notificationTypeToApi(NotificationType t) =>
    t.name.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]}').toUpperCase();

NotificationType notificationTypeFromApi(Object? v) {
  final api = '${v ?? ''}'.toUpperCase();
  return NotificationType.values.firstWhere((t) => notificationTypeToApi(t) == api, orElse: () => NotificationType.other);
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.createdAt,
    this.read = false,
    this.data = const {},
    this.title = '',
    this.message = '',
  });

  final String id;
  final NotificationType type;
  final DateTime createdAt;
  final bool read;

  /// Ids and values the text and the link need, e.g. `{eventId, eventTitle}`.
  final Map<String, String> data;

  /// Server text (ERD: NOTIFICATIONS.message), used when [type] is unknown.
  final String title;
  final String message;

  AppNotification copyWith({bool? read}) => AppNotification(
        id: id,
        type: type,
        createdAt: createdAt,
        read: read ?? this.read,
        data: data,
        title: title,
        message: message,
      );

  /// Schema: `{ id, type, title, message, actionUrl, isRead, createdAt }`;
  /// web: `{ id, title, body, read, timestamp }`. `data` (ids for the text and
  /// the link) is the app's addition, see docs/TEAM_CONTRACT_GAPS.md.
  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: '${j['id']}',
        type: notificationTypeFromApi(j['type']),
        createdAt: date(j, ['createdAt', 'timestamp']),
        read: flag(j, ['isRead', 'read']),
        data: {
          for (final e in obj(j, ['data']).entries)
            if (e.value != null) e.key: '${e.value}',
        },
        title: str(j, ['title']),
        message: str(j, ['message', 'body']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': notificationTypeToApi(type),
        'createdAt': createdAt.toIso8601String(),
        'isRead': read,
        'data': data,
        'title': title,
        'message': message,
      };

  /// Where tapping the notification goes, for the signed-in [role]; null when
  /// there is nothing to open.
  String? route(UserRole role) {
    final event = data['eventId'];
    final order = data['serviceOrderId'];
    return switch (type) {
      NotificationType.bookingConfirmed || NotificationType.eventCancelled => '/a/tickets',
      NotificationType.eventReminder ||
      NotificationType.aiMatch ||
      NotificationType.waitlistPromoted =>
        event == null ? null : '/a/event/$event',
      NotificationType.eventApproved || NotificationType.eventRejected => '/o/events',
      NotificationType.quoteReceived => '/o/vendors',
      NotificationType.serviceOrderUpdated ||
      NotificationType.serviceOrderCreated =>
        order == null ? null : (role == UserRole.vendor ? '/v/order/$order' : '/o/order/$order'),
      NotificationType.rfqReceived || NotificationType.quoteAccepted || NotificationType.quoteLost =>
        data['rfqId'] == null ? '/v/rfqs' : '/v/rfq/${data['rfqId']}',
      NotificationType.kycVerified || NotificationType.kycRejected => '/v/kyc',
      NotificationType.reviewReceived => '/v/reviews',
      NotificationType.eventSubmitted => event == null ? '/s/approvals' : '/s/event/$event',
      NotificationType.kycSubmitted => data['vendorId'] == null ? '/s/kyc' : '/s/vendor/${data['vendorId']}',
      NotificationType.other => null,
    };
  }
}

/// The signed-in user's notifications, newest first, plus the unread count
/// (the server's, which may cover more than the page it sent).
class NotificationFeed {
  const NotificationFeed({required this.items, required this.unread});
  final List<AppNotification> items;
  final int unread;

  static const empty = NotificationFeed(items: [], unread: 0);

  /// `{ items, unread }`; a bare list counts its unread items.
  factory NotificationFeed.fromJson(Object? body) {
    if (body is List) {
      final items = body.whereType<Map>().map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e))).toList();
      return NotificationFeed(items: items, unread: items.where((n) => !n.read).length);
    }
    final j = body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};
    final items = objList(j, ['items', 'notifications']).map(AppNotification.fromJson).toList();
    return NotificationFeed(items: items, unread: integer(j, ['unread', 'unreadCount'], items.where((n) => !n.read).length));
  }
}
