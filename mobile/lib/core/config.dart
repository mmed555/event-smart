/// Build-time configuration, passed with --dart-define.
///
///   flutter run                                            -> demo mode (in-memory data)
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000
///                                                          -> Android emulator -> local Node.js backend
///   flutter run --dart-define=API_BASE_URL=http://localhost:5000
///                                                          -> USB phone with `adb reverse tcp:5000 tcp:5000`
///
/// The Node.js backend listens on port 5000 by default (`PORT` in backend/.env)
/// and serves everything under `/api/v1`. Give the server address with or without
/// `/api/v1`; the app adds it when missing. The CI "Live" build
/// (.github/workflows/build-apk.yml, input api_base_url) passes both
/// API_BASE_URL and SOCKET_URL.
/// 10.0.2.2 is how the Android emulator reaches localhost on your PC.
class AppConfig {
  static const _rawApiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const _socketUrl = String.fromEnvironment('SOCKET_URL');

  /// Every REST path of the team contract lives under this prefix.
  static const apiPrefix = '/api/v1';

  /// No backend URL given -> run against the in-memory demo data.
  static bool get useMock => _rawApiBaseUrl.isEmpty;

  /// The server address, always ending in [apiPrefix].
  static String get apiBaseUrl => withApiPrefix(_rawApiBaseUrl);

  /// Socket.IO lives on the server root, not under /api/v1.
  static String get socketUrl => _socketUrl.isNotEmpty ? _socketUrl : serverRoot(_rawApiBaseUrl);

  static String withApiPrefix(String url) {
    if (url.isEmpty) return url;
    final root = serverRoot(url);
    return '$root$apiPrefix';
  }

  /// `http://host:5000/api/v1/` -> `http://host:5000`.
  static String serverRoot(String url) =>
      url.replaceFirst(RegExp(r'/+$'), '').replaceFirst(RegExp(r'/api(/v1)?$'), '');
}
