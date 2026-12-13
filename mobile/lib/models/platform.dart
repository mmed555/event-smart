import 'json.dart';

/// The website's Super Admin "platform" screens: Categories (AD08), System
/// Health (AD10), Broadcast (AD11) and Settings (AD12).

/// Which list a category belongs to (`AdminCategoryItem.type`).
enum CategoryKind { event, service }

/// A taxonomy entry (`CRUD /admin/categories`; web `AdminCategoryItem`).
class PlatformCategory {
  const PlatformCategory({
    required this.id,
    required this.name,
    required this.nameAr,
    required this.kind,
    required this.slug,
    required this.icon,
    required this.color,
    required this.count,
    required this.active,
  });

  final String id;
  final String name;
  final String nameAr;
  final CategoryKind kind;
  final String slug;

  /// The website's lucide icon name (`Cpu`, `Briefcase`, ...).
  final String icon;

  /// `#RRGGBB`, the dot and tint of the card.
  final String color;

  /// Events (event kind) or vendors (service kind) linked to it.
  final int count;
  final bool active;

  String label(bool arabic) => arabic && nameAr.isNotEmpty ? nameAr : name;

  PlatformCategory withActive(bool v) => PlatformCategory(
      id: id, name: name, nameAr: nameAr, kind: kind, slug: slug, icon: icon, color: color, count: count, active: v);

  factory PlatformCategory.fromJson(Map<String, dynamic> j) => PlatformCategory(
        id: '${j['id']}',
        name: str(j, ['name']),
        nameAr: str(j, ['nameAr']),
        kind: apiState(pick(j, ['type', 'kind'])) == 'SERVICE' ? CategoryKind.service : CategoryKind.event,
        slug: str(j, ['slug']),
        icon: str(j, ['iconName', 'icon'], 'Tag'),
        color: str(j, ['color'], '#2563EB'),
        count: integer(j, ['count', 'linkedCount']),
        active: flag(j, ['active', 'isActive'], true),
      );

  /// The body of `POST /admin/categories`.
  Map<String, dynamic> toJson() => {
        'name': name,
        'nameAr': nameAr,
        'type': kind.name,
        'slug': slug,
        'iconName': icon,
        'color': color,
        'active': active,
      };
}

/// One row of the "Subsystem Matrix" (web `SystemHealthView`).
class ServiceHealth {
  const ServiceHealth({
    required this.name,
    required this.nameAr,
    required this.endpoint,
    required this.tech,
    required this.latency,
    required this.status,
    required this.badge,
  });

  final String name;
  final String nameAr;
  final String endpoint;
  final String tech;

  /// As printed: `42 ms`.
  final String latency;

  /// HEALTHY, READY or SECURE (anything else is shown as a problem).
  final String status;
  final String badge;

  bool get ok => const {'HEALTHY', 'READY', 'SECURE'}.contains(status);

  factory ServiceHealth.fromJson(Map<String, dynamic> j) => ServiceHealth(
        name: str(j, ['name', 'nameEn']),
        nameAr: str(j, ['nameAr']),
        endpoint: str(j, ['endpoint', 'port']),
        tech: str(j, ['tech']),
        latency: str(j, ['latency']),
        status: apiState(j['status'], 'HEALTHY'),
        badge: str(j, ['badge', 'roleBadge']),
      );
}

/// One line of the "Live Operational Event Stream".
class TelemetryEvent {
  const TelemetryEvent({
    required this.id,
    required this.time,
    required this.type,
    required this.title,
    required this.titleAr,
    required this.latency,
    required this.detail,
    required this.detailAr,
    this.success = true,
  });

  final String id;
  final String time;

  /// gate, ai, db, cache or security.
  final String type;
  final String title;
  final String titleAr;
  final String latency;
  final String detail;
  final String detailAr;
  final bool success;

  factory TelemetryEvent.fromJson(Map<String, dynamic> j) => TelemetryEvent(
        id: '${j['id']}',
        time: str(j, ['time']),
        type: str(j, ['type']),
        title: str(j, ['title', 'titleEn']),
        titleAr: str(j, ['titleAr']),
        latency: str(j, ['latency']),
        detail: str(j, ['detail', 'detailEn']),
        detailAr: str(j, ['detailAr']),
        success: apiState(j['status'], 'SUCCESS') == 'SUCCESS',
      );
}

/// `GET /admin/system-health`: everything on the website's System Health tab
/// (web `AdminSystemHealthMetrics` plus the figures printed beside it).
class SystemHealth {
  const SystemHealth({
    required this.apiLatencyMs,
    required this.apiSuccessRate,
    required this.aiLatencyMs,
    required this.aiUptimePercent,
    required this.aiExtractionAccuracy,
    required this.gateCheckinAvgMs,
    required this.gateThroughputPerMin,
    required this.activeGateSockets,
    required this.totalCheckinsToday,
    required this.dbPoolUsagePercent,
    required this.memoryUsagePercent,
    this.redisHitPercent = 0,
    this.redisRetrievalMs = 0,
    this.cpuLoadPercent = 0,
    this.kycVaultPercent = 0,
    this.dbConnections = 0,
    this.dbMaxConnections = 0,
    this.replaysRejected = 0,
    this.avgTokensPerQuery = 0,
    this.gateSlaSeconds = 1,
    this.services = const [],
    this.events = const [],
  });

  final int apiLatencyMs;
  final double apiSuccessRate;
  final int aiLatencyMs;
  final double aiUptimePercent;
  final double aiExtractionAccuracy;

  /// Average QR verification time.
  final int gateCheckinAvgMs;
  final int gateThroughputPerMin;
  final int activeGateSockets;
  final int totalCheckinsToday;
  final int dbPoolUsagePercent;
  final int memoryUsagePercent;
  final double redisHitPercent;
  final double redisRetrievalMs;
  final double cpuLoadPercent;
  final double kycVaultPercent;
  final int dbConnections;
  final int dbMaxConnections;
  final int replaysRejected;
  final int avgTokensPerQuery;

  /// The check-in SLA (< 1 s).
  final double gateSlaSeconds;
  final List<ServiceHealth> services;
  final List<TelemetryEvent> events;

  int get healthyCount => services.where((s) => s.ok).length;
  bool get allHealthy => services.isNotEmpty && healthyCount == services.length;

  factory SystemHealth.fromJson(Map<String, dynamic> j) => SystemHealth(
        apiLatencyMs: integer(j, ['apiLatencyMs']),
        apiSuccessRate: dbl(j, ['apiSuccessRate']),
        aiLatencyMs: integer(j, ['aiLatencyMs']),
        aiUptimePercent: dbl(j, ['aiUptimePercent']),
        aiExtractionAccuracy: dbl(j, ['aiExtractionAccuracy']),
        gateCheckinAvgMs: integer(j, ['gateCheckinAvgMs']),
        gateThroughputPerMin: integer(j, ['gateThroughputPerMin']),
        activeGateSockets: integer(j, ['activeGateSockets']),
        totalCheckinsToday: integer(j, ['totalCheckinsToday']),
        dbPoolUsagePercent: integer(j, ['dbPoolUsagePercent']),
        memoryUsagePercent: integer(j, ['memoryUsagePercent']),
        redisHitPercent: dbl(j, ['redisHitPercent']),
        redisRetrievalMs: dbl(j, ['redisRetrievalMs']),
        cpuLoadPercent: dbl(j, ['cpuLoadPercent']),
        kycVaultPercent: dbl(j, ['kycVaultPercent']),
        dbConnections: integer(j, ['dbConnections']),
        dbMaxConnections: integer(j, ['dbMaxConnections']),
        replaysRejected: integer(j, ['replaysRejected']),
        avgTokensPerQuery: integer(j, ['avgTokensPerQuery']),
        gateSlaSeconds: dbl(j, ['gateSlaSeconds'], 1),
        services: objList(j, ['services']).map(ServiceHealth.fromJson).toList(),
        events: objList(j, ['events']).map(TelemetryEvent.fromJson).toList(),
      );
}

/// Who a broadcast goes to (`targetRole`).
enum BroadcastAudience { all, attendee, organizer, vendor }

enum BroadcastPriority { normal, urgent, critical }

enum BroadcastChannel { inApp, email, push }

String broadcastChannelToApi(BroadcastChannel c) => switch (c) {
      BroadcastChannel.inApp => 'in_app',
      BroadcastChannel.email => 'email',
      BroadcastChannel.push => 'push',
    };

BroadcastChannel? _channelFrom(Object? v) => switch ('$v') {
      'in_app' || 'IN_APP' => BroadcastChannel.inApp,
      'email' || 'EMAIL' => BroadcastChannel.email,
      'push' || 'PUSH' => BroadcastChannel.push,
      _ => null,
    };

/// `GET /admin/broadcasts` (web `AdminBroadcastItem`).
class Broadcast {
  const Broadcast({
    required this.id,
    required this.title,
    required this.titleAr,
    required this.body,
    required this.bodyAr,
    required this.audience,
    required this.priority,
    required this.sentAt,
    required this.sentBy,
    required this.recipients,
    required this.channels,
  });

  final String id;
  final String title;
  final String titleAr;
  final String body;
  final String bodyAr;
  final BroadcastAudience audience;
  final BroadcastPriority priority;
  final DateTime sentAt;
  final String sentBy;
  final int recipients;
  final List<BroadcastChannel> channels;

  String titleFor(bool arabic) => arabic && titleAr.isNotEmpty ? titleAr : title;
  String bodyFor(bool arabic) => arabic && bodyAr.isNotEmpty ? bodyAr : body;

  factory Broadcast.fromJson(Map<String, dynamic> j) => Broadcast(
        id: '${j['id']}',
        title: str(j, ['title']),
        titleAr: str(j, ['titleAr']),
        body: str(j, ['body', 'message']),
        bodyAr: str(j, ['bodyAr']),
        audience: BroadcastAudience.values.firstWhere(
          (a) => a.name == '${pick(j, ['targetRole', 'audience']) ?? 'all'}'.toLowerCase(),
          orElse: () => BroadcastAudience.all,
        ),
        priority: BroadcastPriority.values.firstWhere(
          (p) => p.name == '${j['priority'] ?? 'normal'}'.toLowerCase(),
          orElse: () => BroadcastPriority.normal,
        ),
        sentAt: date(j, ['sentAt', 'createdAt']),
        sentBy: str(j, ['sentBy'], 'Super Admin'),
        recipients: integer(j, ['recipientsCount', 'recipients']),
        channels: [
          for (final c in (pick(j, ['channels']) as List? ?? const []))
            if (_channelFrom(c) != null) _channelFrom(c)!,
        ],
      );
}

/// The body of `POST /admin/broadcasts`. The server counts the recipients.
class BroadcastDraft {
  const BroadcastDraft({
    required this.title,
    this.titleAr = '',
    required this.body,
    this.bodyAr = '',
    this.audience = BroadcastAudience.all,
    this.priority = BroadcastPriority.normal,
    this.channels = const [BroadcastChannel.inApp, BroadcastChannel.email],
  });

  final String title;
  final String titleAr;
  final String body;
  final String bodyAr;
  final BroadcastAudience audience;
  final BroadcastPriority priority;
  final List<BroadcastChannel> channels;

  Map<String, dynamic> toJson() => {
        'title': title,
        'titleAr': titleAr.isEmpty ? title : titleAr,
        'body': body,
        'bodyAr': bodyAr.isEmpty ? body : bodyAr,
        'targetRole': audience.name,
        'priority': priority.name,
        'channels': [for (final c in channels) broadcastChannelToApi(c)],
      };
}

/// The AI providers of the settings tab.
enum AiProvider { gemini, openai, anthropic, fastapiLocal }

String aiProviderToApi(AiProvider p) => switch (p) {
      AiProvider.gemini => 'gemini',
      AiProvider.openai => 'openai',
      AiProvider.anthropic => 'anthropic',
      AiProvider.fastapiLocal => 'fastapi_local',
    };

AiProvider aiProviderFromApi(Object? v) => switch ('$v'.toLowerCase()) {
      'openai' => AiProvider.openai,
      'anthropic' => AiProvider.anthropic,
      'fastapi_local' => AiProvider.fastapiLocal,
      _ => AiProvider.gemini,
    };

/// A model the Super Admin can pick (`modelOptions` of the web SettingsView).
class AiModelOption {
  const AiModelOption(this.id, this.provider, this.label, this.badgeKey, this.context, this.speed);
  final String id;
  final AiProvider provider;
  final String label;

  /// l10n key of the badge ("Recommended / High Reasoning", ...).
  final String badgeKey;
  final String context;
  final String speed;
}

const aiModelOptions = [
  AiModelOption('gemini-1.5-pro', AiProvider.gemini, 'Google Gemini 1.5 Pro', 'aiModelBadgePro', '2M tokens', '~240ms'),
  AiModelOption('gemini-1.5-flash', AiProvider.gemini, 'Google Gemini 1.5 Flash', 'aiModelBadgeFlash', '1M tokens', '~80ms'),
  AiModelOption('gpt-4o', AiProvider.openai, 'OpenAI GPT-4o', 'aiModelBadgeOmni', '128K tokens', '~280ms'),
  AiModelOption('claude-3-5-sonnet', AiProvider.anthropic, 'Anthropic Claude 3.5 Sonnet', 'aiModelBadgePlanning', '200K tokens', '~320ms'),
  AiModelOption('fastapi-local-bert', AiProvider.fastapiLocal, 'Local Microservice (spaCy + BERT)', 'aiModelBadgeLocal', '8K tokens', '~118ms'),
];

/// `GET` / `PATCH /admin/settings` (web `AdminSystemSettings`).
class PlatformSettings {
  const PlatformSettings({
    this.mockPaymentEnabled = true,
    this.sandboxGatewayLatencyMs = 650,
    this.maintenanceMode = false,
    this.allowNewVendorRegistrations = true,
    this.requireKycForRfqs = true,
    this.defaultCommissionPercent = 3.5,
    this.ticketRefundGraceHours = 48,
    this.aiAutoFlagSuspiciousContent = true,
    this.maxUploadFileSizeMb = 15,
    this.aiProvider = AiProvider.gemini,
    this.aiModelName = 'gemini-1.5-pro',
    this.aiTemperature = 0.2,
    this.aiMaxTokens = 2048,
    this.aiRecommendationEngineEnabled = true,
    this.aiIntentExtractionEnabled = true,
    this.aiEquipmentPredictorEnabled = true,
    this.aiVendorMatchingEnabled = true,
    this.aiConfidenceThreshold = 0.75,
    this.aiRateLimitPerMin = 120,
    this.aiApiKeyMasked = '',
  });

  final bool mockPaymentEnabled;
  final int sandboxGatewayLatencyMs;
  final bool maintenanceMode;
  final bool allowNewVendorRegistrations;
  final bool requireKycForRfqs;
  final double defaultCommissionPercent;
  final int ticketRefundGraceHours;
  final bool aiAutoFlagSuspiciousContent;
  final int maxUploadFileSizeMb;
  final AiProvider aiProvider;
  final String aiModelName;
  final double aiTemperature;
  final int aiMaxTokens;
  final bool aiRecommendationEngineEnabled;
  final bool aiIntentExtractionEnabled;
  final bool aiEquipmentPredictorEnabled;
  final bool aiVendorMatchingEnabled;
  final double aiConfidenceThreshold;
  final int aiRateLimitPerMin;

  /// Read-only: the server never sends the key itself.
  final String aiApiKeyMasked;

  PlatformSettings copyWith({
    bool? mockPaymentEnabled,
    int? sandboxGatewayLatencyMs,
    bool? maintenanceMode,
    bool? allowNewVendorRegistrations,
    bool? requireKycForRfqs,
    double? defaultCommissionPercent,
    int? ticketRefundGraceHours,
    bool? aiAutoFlagSuspiciousContent,
    AiProvider? aiProvider,
    String? aiModelName,
    double? aiTemperature,
    int? aiMaxTokens,
    bool? aiRecommendationEngineEnabled,
    bool? aiIntentExtractionEnabled,
    bool? aiEquipmentPredictorEnabled,
    bool? aiVendorMatchingEnabled,
    double? aiConfidenceThreshold,
  }) =>
      PlatformSettings(
        mockPaymentEnabled: mockPaymentEnabled ?? this.mockPaymentEnabled,
        sandboxGatewayLatencyMs: sandboxGatewayLatencyMs ?? this.sandboxGatewayLatencyMs,
        maintenanceMode: maintenanceMode ?? this.maintenanceMode,
        allowNewVendorRegistrations: allowNewVendorRegistrations ?? this.allowNewVendorRegistrations,
        requireKycForRfqs: requireKycForRfqs ?? this.requireKycForRfqs,
        defaultCommissionPercent: defaultCommissionPercent ?? this.defaultCommissionPercent,
        ticketRefundGraceHours: ticketRefundGraceHours ?? this.ticketRefundGraceHours,
        aiAutoFlagSuspiciousContent: aiAutoFlagSuspiciousContent ?? this.aiAutoFlagSuspiciousContent,
        maxUploadFileSizeMb: maxUploadFileSizeMb,
        aiProvider: aiProvider ?? this.aiProvider,
        aiModelName: aiModelName ?? this.aiModelName,
        aiTemperature: aiTemperature ?? this.aiTemperature,
        aiMaxTokens: aiMaxTokens ?? this.aiMaxTokens,
        aiRecommendationEngineEnabled: aiRecommendationEngineEnabled ?? this.aiRecommendationEngineEnabled,
        aiIntentExtractionEnabled: aiIntentExtractionEnabled ?? this.aiIntentExtractionEnabled,
        aiEquipmentPredictorEnabled: aiEquipmentPredictorEnabled ?? this.aiEquipmentPredictorEnabled,
        aiVendorMatchingEnabled: aiVendorMatchingEnabled ?? this.aiVendorMatchingEnabled,
        aiConfidenceThreshold: aiConfidenceThreshold ?? this.aiConfidenceThreshold,
        aiRateLimitPerMin: aiRateLimitPerMin,
        aiApiKeyMasked: aiApiKeyMasked,
      );

  factory PlatformSettings.fromJson(Map<String, dynamic> j) => PlatformSettings(
        mockPaymentEnabled: flag(j, ['mockPaymentEnabled'], true),
        sandboxGatewayLatencyMs: integer(j, ['sandboxGatewayLatencyMs'], 650),
        maintenanceMode: flag(j, ['maintenanceMode']),
        allowNewVendorRegistrations: flag(j, ['allowNewVendorRegistrations'], true),
        requireKycForRfqs: flag(j, ['requireKYCForRFQs', 'requireKycForRfqs'], true),
        defaultCommissionPercent: dbl(j, ['defaultCommissionPercent'], 3.5),
        ticketRefundGraceHours: integer(j, ['ticketRefundGraceHours'], 48),
        aiAutoFlagSuspiciousContent: flag(j, ['aiAutoFlagSuspiciousContent'], true),
        maxUploadFileSizeMb: integer(j, ['maxUploadFileSizeMb'], 15),
        aiProvider: aiProviderFromApi(j['aiProvider']),
        aiModelName: str(j, ['aiModelName'], 'gemini-1.5-pro'),
        aiTemperature: dbl(j, ['aiTemperature'], 0.2),
        aiMaxTokens: integer(j, ['aiMaxTokens'], 2048),
        aiRecommendationEngineEnabled: flag(j, ['aiRecommendationEngineEnabled'], true),
        aiIntentExtractionEnabled: flag(j, ['aiIntentExtractionEnabled'], true),
        aiEquipmentPredictorEnabled: flag(j, ['aiEquipmentPredictorEnabled'], true),
        aiVendorMatchingEnabled: flag(j, ['aiVendorMatchingEnabled'], true),
        aiConfidenceThreshold: dbl(j, ['aiConfidenceThreshold'], 0.75),
        aiRateLimitPerMin: integer(j, ['aiRateLimitPerMin'], 120),
        aiApiKeyMasked: str(j, ['aiApiKeyMasked']),
      );

  /// The body of `PATCH /admin/settings`. The masked key is never sent back.
  Map<String, dynamic> toJson() => {
        'mockPaymentEnabled': mockPaymentEnabled,
        'sandboxGatewayLatencyMs': sandboxGatewayLatencyMs,
        'maintenanceMode': maintenanceMode,
        'allowNewVendorRegistrations': allowNewVendorRegistrations,
        'requireKYCForRFQs': requireKycForRfqs,
        'defaultCommissionPercent': defaultCommissionPercent,
        'ticketRefundGraceHours': ticketRefundGraceHours,
        'aiAutoFlagSuspiciousContent': aiAutoFlagSuspiciousContent,
        'maxUploadFileSizeMb': maxUploadFileSizeMb,
        'aiProvider': aiProviderToApi(aiProvider),
        'aiModelName': aiModelName,
        'aiTemperature': aiTemperature,
        'aiMaxTokens': aiMaxTokens,
        'aiRecommendationEngineEnabled': aiRecommendationEngineEnabled,
        'aiIntentExtractionEnabled': aiIntentExtractionEnabled,
        'aiEquipmentPredictorEnabled': aiEquipmentPredictorEnabled,
        'aiVendorMatchingEnabled': aiVendorMatchingEnabled,
        'aiConfidenceThreshold': aiConfidenceThreshold,
        'aiRateLimitPerMin': aiRateLimitPerMin,
      };
}

/// How many people a broadcast reaches, per audience (web
/// `getRecipientEstimate`); the real server counts them.
int broadcastReach(BroadcastAudience a) => switch (a) {
      BroadcastAudience.all => 8240,
      BroadcastAudience.organizer => 184,
      BroadcastAudience.vendor => 48,
      BroadcastAudience.attendee => 8008,
    };
