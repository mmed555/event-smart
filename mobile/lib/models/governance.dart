import 'json.dart';
import 'user.dart';

/// USERS.status (ACTIVE, SUSPENDED, PENDING_VERIFICATION). The web's
/// `AdminUserItem.active` maps to ACTIVE / SUSPENDED.
enum AccountStatus { active, suspended, pendingVerification }

AccountStatus accountStatusFromApi(Object? v) => switch (apiState(v)) {
      'SUSPENDED' => AccountStatus.suspended,
      'PENDING_VERIFICATION' => AccountStatus.pendingVerification,
      _ => AccountStatus.active,
    };

String accountStatusToApi(AccountStatus s) => switch (s) {
      AccountStatus.active => 'ACTIVE',
      AccountStatus.suspended => 'SUSPENDED',
      AccountStatus.pendingVerification => 'PENDING_VERIFICATION',
    };

/// `420000`, or the website's `EGP 420,000`.
int? _egp(Object? v) {
  if (v == null) return null;
  if (v is num) return v.round();
  return int.tryParse('$v'.replaceAll(RegExp(r'[^0-9]'), ''));
}

/// One line of a user's "Audit & Security Trail" (web `AdminAuditLogEntry`).
class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.action,
    required this.at,
    required this.details,
    required this.actor,
    this.actionAr = '',
    this.detailsAr = '',
    this.ipAddress,
  });

  final String id;
  final String action;
  final String actionAr;
  final DateTime at;
  final String details;
  final String detailsAr;
  final String actor;
  final String? ipAddress;

  String actionFor(bool arabic) => arabic && actionAr.isNotEmpty ? actionAr : action;
  String detailsFor(bool arabic) => arabic && detailsAr.isNotEmpty ? detailsAr : details;

  factory AuditEntry.fromJson(Map<String, dynamic> j) => AuditEntry(
        id: '${j['id']}',
        action: str(j, ['action']),
        actionAr: str(j, ['actionAr']),
        at: date(j, ['timestamp', 'createdAt']),
        details: str(j, ['details']),
        detailsAr: str(j, ['detailsAr']),
        actor: str(j, ['actor'], 'Self'),
        ipAddress: optStr(j, ['ipAddress']),
      );
}

/// A user as the Super Admin sees them (`GET /admin/users`; web `AdminUserItem`).
class AdminUser {
  const AdminUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
    required this.createdAt,
    this.organizationName,
    this.suspendReason,
    this.phone,
    this.lastLogin,
    this.nameAr,
    this.eventsCount,
    this.bookingsCount,
    this.rfqsCount,
    this.volumeEgp,
    this.auditLog = const [],
  });

  final String id;
  final String name;
  final String? nameAr;

  /// The dossier's counters: events (organizer), tickets (attendee) or
  /// quotes (vendor), and the money moved (EGP).
  final int? eventsCount;
  final int? bookingsCount;
  final int? rfqsCount;
  final int? volumeEgp;
  final List<AuditEntry> auditLog;
  final String email;
  final String? phone;
  final UserRole role;
  final AccountStatus status;
  final DateTime createdAt;
  final DateTime? lastLogin;
  final String? organizationName;

  /// Why the account was suspended (shown to the user when they try to sign in).
  final String? suspendReason;

  bool get suspended => status == AccountStatus.suspended;

  /// Super Admin accounts are managed by the platform team, not suspended here.
  bool get canBeSuspended => role != UserRole.superAdmin;

  String nameFor(bool arabic) => arabic && (nameAr ?? '').isNotEmpty ? nameAr! : name;

  AdminUser withStatus(AccountStatus s, {String? reason}) => AdminUser(
        id: id,
        name: name,
        nameAr: nameAr,
        eventsCount: eventsCount,
        bookingsCount: bookingsCount,
        rfqsCount: rfqsCount,
        volumeEgp: volumeEgp,
        auditLog: auditLog,
        email: email,
        phone: phone,
        role: role,
        status: s,
        createdAt: createdAt,
        lastLogin: lastLogin,
        organizationName: organizationName,
        suspendReason: s == AccountStatus.suspended ? reason : null,
      );

  factory AdminUser.fromJson(Map<String, dynamic> j) => AdminUser(
        id: '${j['id']}',
        name: str(j, ['name']),
        nameAr: optStr(j, ['nameAr']),
        eventsCount: pick(j, ['eventsCount']) == null ? null : integer(j, ['eventsCount']),
        bookingsCount: pick(j, ['bookingsCount']) == null ? null : integer(j, ['bookingsCount']),
        rfqsCount: pick(j, ['rfqsCount']) == null ? null : integer(j, ['rfqsCount']),
        volumeEgp: _egp(pick(j, ['volumeEgp', 'spentOrEarned'])),
        auditLog: objList(j, ['auditLog']).map(AuditEntry.fromJson).toList(),
        email: str(j, ['email']),
        phone: optStr(j, ['phone']),
        role: roleFromString(optStr(j, ['role'])),
        status: pick(j, ['status']) != null
            ? accountStatusFromApi(j['status'])
            : (flag(j, ['active'], true) ? AccountStatus.active : AccountStatus.suspended),
        createdAt: date(j, ['createdAt', 'joinedDate']),
        lastLogin: optDate(j, ['lastLogin']),
        organizationName: optStr(j, ['organizationName', 'companyName']),
        suspendReason: optStr(j, ['suspendReason', 'suspendedReason']),
      );
}

/// What a dispute is about (web `AdminDisputeItem.type`).
enum DisputeType { event, rfq, refund, behavior }

/// Open -> In Progress -> Resolved (web `AdminDisputeItem.status`).
enum DisputeStatus { open, inProgress, resolved }

enum DisputePriority { low, medium, high, critical }

DisputeStatus disputeStatusFromApi(Object? v) => switch (apiState(v)) {
      // The team backend: OPEN, UNDER_REVIEW, RESOLVED, DISMISSED.
      'IN_PROGRESS' || 'UNDER_REVIEW' => DisputeStatus.inProgress,
      'RESOLVED' || 'CLOSED' || 'DISMISSED' => DisputeStatus.resolved,
      _ => DisputeStatus.open,
    };

String disputeStatusToApi(DisputeStatus s) => switch (s) {
      DisputeStatus.open => 'OPEN',
      DisputeStatus.inProgress => 'IN_PROGRESS',
      DisputeStatus.resolved => 'RESOLVED',
    };

/// One side of a dispute.
class DisputeParty {
  const DisputeParty({required this.name, required this.role, required this.email});
  final String name;
  final UserRole role;
  final String email;

  factory DisputeParty.fromJson(Map<String, dynamic> j) =>
      DisputeParty(name: str(j, ['name']), role: roleFromString(optStr(j, ['role'])), email: str(j, ['email']));

  Map<String, dynamic> toJson() => {'name': name, 'role': roleToString(role), 'email': email};
}

/// One message on the dispute's timeline.
class DisputeEntry {
  const DisputeEntry({required this.id, required this.author, required this.role, required this.message, required this.at});
  final String id;
  final String author;
  final UserRole role;
  final String message;
  final DateTime at;

  factory DisputeEntry.fromJson(Map<String, dynamic> j) => DisputeEntry(
        id: '${j['id']}',
        author: str(j, ['author']),
        role: roleFromString(optStr(j, ['role'])),
        message: str(j, ['message']),
        at: date(j, ['timestamp', 'createdAt']),
      );
}

/// A complaint between two parties, handled by the Super Admin (website
/// "Disputes", AD09; web `AdminDisputeItem`). The team schema has no table
/// for it yet; see docs/TEAM_CONTRACT_GAPS.md.
class Dispute {
  const Dispute({
    required this.id,
    required this.title,
    required this.type,
    required this.status,
    required this.priority,
    required this.complainant,
    required this.respondent,
    required this.createdAt,
    required this.updatedAt,
    required this.description,
    this.titleAr,
    this.resolutionNotes,
    this.timeline = const [],
  });

  final String id;
  final String title;
  final String? titleAr;
  final DisputeType type;
  final DisputeStatus status;
  final DisputePriority priority;
  final DisputeParty complainant;
  final DisputeParty respondent;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String description;
  final String? resolutionNotes;

  /// Oldest first.
  final List<DisputeEntry> timeline;

  bool get isOpen => status != DisputeStatus.resolved;

  Dispute moved(DisputeStatus next, {DisputeEntry? note, DateTime? at}) => Dispute(
        id: id,
        title: title,
        titleAr: titleAr,
        type: type,
        status: next,
        priority: priority,
        complainant: complainant,
        respondent: respondent,
        createdAt: createdAt,
        updatedAt: at ?? DateTime.now(),
        description: description,
        resolutionNotes: next == DisputeStatus.resolved && note != null ? note.message : resolutionNotes,
        timeline: [...timeline, if (note != null) note],
      );

  factory Dispute.fromJson(Map<String, dynamic> j) {
    final type = apiState(j['type']).toLowerCase();
    final priority = apiState(j['priority']).toLowerCase();
    return Dispute(
      id: '${j['id']}',
      title: str(j, ['title']),
      titleAr: optStr(j, ['titleAr']),
      type: DisputeType.values.firstWhere((t) => t.name == type, orElse: () => DisputeType.event),
      status: disputeStatusFromApi(j['status']),
      priority: DisputePriority.values.firstWhere((p) => p.name == priority, orElse: () => DisputePriority.medium),
      complainant: DisputeParty.fromJson(obj(j, ['complainant'])),
      respondent: DisputeParty.fromJson(obj(j, ['respondent'])),
      createdAt: date(j, ['createdAt']),
      updatedAt: date(j, ['updatedAt', 'createdAt']),
      description: str(j, ['description']),
      resolutionNotes: optStr(j, ['resolutionNotes']),
      timeline: objList(j, ['timeline']).map(DisputeEntry.fromJson).toList(),
    );
  }
}

/// The body of `POST /admin/users` (web `AddUserModal`).
class NewUser {
  const NewUser({required this.role, required this.name, required this.email, this.nameAr = '', this.phone = '', this.active = true});
  final UserRole role;
  final String name;
  final String nameAr;
  final String email;
  final String phone;
  final bool active;

  Map<String, dynamic> toJson() => {
        'role': roleToString(role),
        'name': name,
        if (nameAr.trim().isNotEmpty) 'nameAr': nameAr,
        'email': email,
        if (phone.trim().isNotEmpty) 'phone': phone,
        'status': accountStatusToApi(active ? AccountStatus.active : AccountStatus.suspended),
      };
}
