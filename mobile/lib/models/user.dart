import 'json.dart';
import 'vendor.dart';

/// `attendee | organizer | vendor | admin` in the team API and data
/// (frontend/src/types/index.ts `Role`). The UI calls `admin` "Super Admin".
enum UserRole { attendee, organizer, vendor, superAdmin }

/// The role always comes from the server (inside the login response / JWT),
/// never from a choice the user makes on the sign-in screen.
UserRole roleFromString(String? value) {
  switch ((value ?? '').toUpperCase()) {
    case 'ORGANIZER':
      return UserRole.organizer;
    case 'VENDOR':
    case 'EXECUTION_COMPANY':
      return UserRole.vendor;
    case 'ADMIN':
    case 'SUPER_ADMIN':
    case 'SUPERADMIN':
      return UserRole.superAdmin;
    default:
      return UserRole.attendee;
  }
}

/// First segment of every route of the role's area: `/a/...`, `/o/...`, `/v/...`, `/s/...`.
String areaOf(UserRole role) => switch (role) {
      UserRole.attendee => 'a',
      UserRole.organizer => 'o',
      UserRole.vendor => 'v',
      UserRole.superAdmin => 's',
    };

/// The role as the team API writes it.
String roleToString(UserRole role) => switch (role) {
      UserRole.attendee => 'attendee',
      UserRole.organizer => 'organizer',
      UserRole.vendor => 'vendor',
      UserRole.superAdmin => 'admin',
    };

/// What an attendee likes (schema: CUSTOMERS.preferences_json; the web keeps
/// the categories as `UserProfile.interests`). The recommendation service
/// (AI-03) uses it; every field is optional.
class AttendeePreferences {
  const AttendeePreferences({this.categories = const [], this.city, this.maxBudget, this.format});

  final List<String> categories;
  final String? city;

  /// Highest ticket price they want to see, in EGP.
  final int? maxBudget;

  /// IN_PERSON, ONLINE or HYBRID.
  final String? format;

  bool get isEmpty => categories.isEmpty && city == null && maxBudget == null && format == null;

  factory AttendeePreferences.fromJson(Map<String, dynamic> j) => AttendeePreferences(
        categories: strList(j, ['categories', 'interests']),
        city: optStr(j, ['city']),
        maxBudget: pick(j, ['maxBudget', 'budgetMax']) == null ? null : integer(j, ['maxBudget', 'budgetMax']),
        format: pick(j, ['format']) == null ? null : apiState(j['format']),
      );

  Map<String, dynamic> toJson() => {
        'categories': categories,
        if (city != null) 'city': city,
        if (maxBudget != null) 'maxBudget': maxBudget,
        if (format != null) 'format': format,
      };
}

/// The signed-in account (`GET /users/me`). Schema: USERS plus the role's
/// own table (CUSTOMERS, ORGANIZERS or EXECUTION_COMPANIES).
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.nameAr,
    this.phone,
    this.organizationName,
    this.kycStatus,
    this.city,
    this.preferences,
    this.jobTitle,
    this.company,
    this.country,
    this.bio,
    this.avatarUrl,
  });

  final String id;
  final String name;
  final String? nameAr;
  final String email;
  final String? phone;
  final UserRole role;

  /// ORGANIZERS.organization_name or EXECUTION_COMPANIES.company_name.
  final String? organizationName;

  /// Vendors: EXECUTION_COMPANIES.verification_status.
  final KycStatus? kycStatus;

  /// Attendees: CUSTOMERS.city.
  final String? city;

  /// Attendees only.
  final AttendeePreferences? preferences;

  /// The website profile's personal fields. USERS has `phone` (and CUSTOMERS
  /// `city`); the rest is not in the schema yet (docs/TEAM_CONTRACT_GAPS.md).
  final String? jobTitle;
  final String? company;
  final String? country;
  final String? bio;

  /// An http(s) URL, or a path on this phone (mock mode).
  final String? avatarUrl;

  bool get kycVerified => kycStatus == KycStatus.verified;

  String get firstName => name.split(' ').first;

  AppUser copyWith({
    String? name,
    String? organizationName,
    AttendeePreferences? preferences,
    KycStatus? kycStatus,
    ProfileDetails? details,
    String? avatarUrl,
    bool clearAvatar = false,
  }) =>
      AppUser(
        id: id,
        name: name ?? this.name,
        nameAr: nameAr,
        email: email,
        phone: details != null ? details.phone : phone,
        role: role,
        organizationName: organizationName ?? this.organizationName,
        kycStatus: kycStatus ?? this.kycStatus,
        city: details != null ? details.city : city,
        preferences: preferences ?? this.preferences,
        jobTitle: details != null ? details.jobTitle : jobTitle,
        company: details != null ? details.company : company,
        country: details != null ? details.country : country,
        bio: details != null ? details.bio : bio,
        avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
      );

  /// The personal fields as the edit form shows them.
  ProfileDetails get details => ProfileDetails(phone: phone, jobTitle: jobTitle, company: company, city: city, country: country, bio: bio);

  factory AppUser.fromJson(Map<String, dynamic> j) {
    final prefs = obj(j, ['preferences', 'preferencesJson']);
    final interests = strList(j, ['interests']);
    final kyc = pick(j, ['kycStatus', 'verificationStatus']);
    return AppUser(
      id: '${j['id']}',
      name: str(j, ['name', 'fullName']),
      nameAr: optStr(j, ['nameAr']),
      email: str(j, ['email']),
      phone: optStr(j, ['phone']),
      role: roleFromString(optStr(j, ['role'])),
      organizationName: optStr(j, ['organizationName', 'companyName', 'organization', 'company']),
      kycStatus: kyc == null ? null : kycFromString(kyc),
      city: optStr(j, ['city']),
      jobTitle: optStr(j, ['jobTitle']),
      company: optStr(j, ['company']),
      country: optStr(j, ['country']),
      bio: optStr(j, ['bio']),
      avatarUrl: optStr(j, ['avatarUrl', 'avatar']),
      preferences: prefs.isNotEmpty
          ? AttendeePreferences.fromJson(prefs)
          : interests.isNotEmpty
              ? AttendeePreferences(categories: interests, city: optStr(j, ['city']))
              : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (nameAr != null) 'nameAr': nameAr,
        'email': email,
        if (phone != null) 'phone': phone,
        'role': roleToString(role),
        'organizationName': organizationName,
        if (kycStatus != null) 'kycStatus': kycToApi(kycStatus!),
        if (city != null) 'city': city,
        if (jobTitle != null) 'jobTitle': jobTitle,
        if (company != null) 'company': company,
        if (country != null) 'country': country,
        if (bio != null) 'bio': bio,
        if (avatarUrl != null) 'avatarUrl': avatarUrl,
        if (preferences != null) 'preferences': preferences!.toJson(),
      };
}

/// What the website's "Personal & Professional Info" form edits (empty = not set).
class ProfileDetails {
  const ProfileDetails({this.phone, this.jobTitle, this.company, this.city, this.country, this.bio});
  final String? phone;
  final String? jobTitle;
  final String? company;
  final String? city;
  final String? country;
  final String? bio;

  static String? _clean(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();

  /// The `PATCH /users/me` fields; an empty value is sent as null so it clears.
  Map<String, dynamic> toJson() => {
        'phone': _clean(phone),
        'jobTitle': _clean(jobTitle),
        'company': _clean(company),
        'city': _clean(city),
        'country': _clean(country),
        'bio': _clean(bio),
      };

  /// Same details with empty strings turned into null.
  ProfileDetails cleaned() =>
      ProfileDetails(phone: _clean(phone), jobTitle: _clean(jobTitle), company: _clean(company), city: _clean(city), country: _clean(country), bio: _clean(bio));
}

/// `GET/PATCH /users/me/notification-preferences` (schema NOTIFICATION_PREFERENCES:
/// `email_enabled`, `sms_enabled`, `booking_updates`, `marketing_alerts`).
class NotificationPreferences {
  const NotificationPreferences({this.emailEnabled = true, this.smsEnabled = false, this.bookingUpdates = true, this.marketingAlerts = false});
  final bool emailEnabled;
  final bool smsEnabled;
  final bool bookingUpdates;
  final bool marketingAlerts;

  NotificationPreferences copyWith({bool? emailEnabled, bool? smsEnabled, bool? bookingUpdates, bool? marketingAlerts}) => NotificationPreferences(
        emailEnabled: emailEnabled ?? this.emailEnabled,
        smsEnabled: smsEnabled ?? this.smsEnabled,
        bookingUpdates: bookingUpdates ?? this.bookingUpdates,
        marketingAlerts: marketingAlerts ?? this.marketingAlerts,
      );

  factory NotificationPreferences.fromJson(Map<String, dynamic> j) {
    bool flag(List<String> keys, bool fallback) {
      final v = pick(j, keys);
      if (v == null) return fallback;
      return v == true || v == 1 || '$v'.toLowerCase() == 'true';
    }

    return NotificationPreferences(
      emailEnabled: flag(['emailEnabled', 'email_enabled'], true),
      smsEnabled: flag(['smsEnabled', 'sms_enabled'], false),
      bookingUpdates: flag(['bookingUpdates', 'booking_updates'], true),
      marketingAlerts: flag(['marketingAlerts', 'marketing_alerts'], false),
    );
  }

  Map<String, dynamic> toJson() => {
        'emailEnabled': emailEnabled,
        'smsEnabled': smsEnabled,
        'bookingUpdates': bookingUpdates,
        'marketingAlerts': marketingAlerts,
      };

  @override
  bool operator ==(Object other) =>
      other is NotificationPreferences &&
      other.emailEnabled == emailEnabled &&
      other.smsEnabled == smsEnabled &&
      other.bookingUpdates == bookingUpdates &&
      other.marketingAlerts == marketingAlerts;

  @override
  int get hashCode => Object.hash(emailEnabled, smsEnabled, bookingUpdates, marketingAlerts);
}

/// `POST /auth/login` and `/auth/register` answer `{ user, token, refreshToken }`.
class AuthSession {
  const AuthSession({required this.token, required this.user, this.refreshToken});
  final String token;
  final String? refreshToken;
  final AppUser user;

  factory AuthSession.fromJson(Map<String, dynamic> j) => AuthSession(
        token: str(j, ['token', 'accessToken']),
        refreshToken: optStr(j, ['refreshToken']),
        user: AppUser.fromJson(obj(j, ['user'])),
      );
}
