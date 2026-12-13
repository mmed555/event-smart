/// Reading the team API's JSON.
///
/// Field names follow the team schema (phase1.md §3, as camelCase, the way
/// Prisma returns them). The web prototype (frontend/src/types) sometimes
/// uses other names for the same thing (`cat`, `left`, `img`, `tiers`), so
/// every reader takes the schema name first and the web name as a fallback.
/// See docs/TEAM_CONTRACT_GAPS.md.
library;

/// The first non-null value among [keys].
Object? pick(Map<String, dynamic> j, List<String> keys) {
  for (final k in keys) {
    final v = j[k];
    if (v != null) return v;
  }
  return null;
}

String str(Map<String, dynamic> j, List<String> keys, [String fallback = '']) {
  final v = pick(j, keys);
  if (v == null) return fallback;
  if (v is Map) return '${v['name'] ?? v['title'] ?? fallback}';
  return '$v';
}

String? optStr(Map<String, dynamic> j, List<String> keys) {
  final v = pick(j, keys);
  if (v == null) return null;
  if (v is Map) return v['name'] == null ? null : '${v['name']}';
  final s = '$v';
  return s.isEmpty ? null : s;
}

num _num(Object? v) => v is num ? v : num.tryParse('${v ?? ''}'.replaceAll(',', '')) ?? 0;

int integer(Map<String, dynamic> j, List<String> keys, [int fallback = 0]) {
  final v = pick(j, keys);
  return v == null ? fallback : _num(v).round();
}

double dbl(Map<String, dynamic> j, List<String> keys, [double fallback = 0]) {
  final v = pick(j, keys);
  return v == null ? fallback : _num(v).toDouble();
}

double? optDbl(Map<String, dynamic> j, List<String> keys) {
  final v = pick(j, keys);
  return v == null ? null : _num(v).toDouble();
}

bool flag(Map<String, dynamic> j, List<String> keys, [bool fallback = false]) {
  final v = pick(j, keys);
  if (v == null) return fallback;
  return v == true || '$v'.toLowerCase() == 'true';
}

DateTime? optDate(Map<String, dynamic> j, List<String> keys) {
  final v = pick(j, keys);
  // The backend sends UTC (`...Z`); the app shows local time.
  return v == null ? null : DateTime.tryParse('$v')?.toLocal();
}

DateTime date(Map<String, dynamic> j, List<String> keys, [DateTime? fallback]) =>
    optDate(j, keys) ?? fallback ?? DateTime.now();

Map<String, dynamic> obj(Map<String, dynamic> j, List<String> keys) {
  final v = pick(j, keys);
  return v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
}

List<Map<String, dynamic>> objList(Map<String, dynamic> j, List<String> keys) {
  final v = pick(j, keys);
  return v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : const [];
}

List<String> strList(Map<String, dynamic> j, List<String> keys) {
  final v = pick(j, keys);
  return v is List ? v.map((e) => e is Map ? '${e['name'] ?? ''}' : '$e').where((e) => e.isNotEmpty).toList() : const [];
}

/// A state as the schema writes it: `PENDING_APPROVAL`, `IN_PROGRESS`,
/// `IN_PERSON`. Also takes the web's spellings (`PendingApproval`,
/// `In Progress`, `In-Person`, `Confirmed`).
String apiState(Object? v, [String fallback = '']) {
  final raw = '${v ?? ''}'.trim();
  if (raw.isEmpty) return fallback;
  return raw
      .replaceAllMapped(RegExp('([a-z])([A-Z])'), (m) => '${m[1]}_${m[2]}')
      .replaceAll(RegExp(r'[\s-]+'), '_')
      .toUpperCase();
}

/// 0..1. The web sends match scores as percentages (`match: 97`).
double? score01(Object? v) {
  if (v == null) return null;
  final n = _num(v).toDouble();
  return n > 1 ? n / 100 : n;
}
