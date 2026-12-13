import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/user.dart';

/// JWT and the signed-in user live in the Android Keystore-backed secure
/// storage — never in SharedPreferences.
class TokenStorage {
  TokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));

  final FlutterSecureStorage _storage;
  static const _tokenKey = 'eviq_token';
  static const _userKey = 'eviq_user';
  static const _refreshKey = 'eviq_refresh';

  String? _cachedToken;

  Future<String?> readToken() async => _cachedToken ??= await _storage.read(key: _tokenKey);

  /// The team backend's access token lives 15 minutes; this one buys a new
  /// pair (`POST /auth/refresh`).
  Future<String?> readRefreshToken() => _storage.read(key: _refreshKey);

  /// After `POST /auth/refresh` or a password change: the new pair, same user.
  Future<void> saveTokens(String token, String? refreshToken) async {
    _cachedToken = token;
    await _storage.write(key: _tokenKey, value: token);
    if (refreshToken != null) await _storage.write(key: _refreshKey, value: refreshToken);
  }

  Future<AuthSession?> readSession() async {
    final token = await readToken();
    final userJson = await _storage.read(key: _userKey);
    if (token == null || userJson == null) return null;
    try {
      return AuthSession(token: token, user: AppUser.fromJson(jsonDecode(userJson) as Map<String, dynamic>));
    } catch (_) {
      return null;
    }
  }

  Future<void> save(AuthSession session) async {
    _cachedToken = session.token;
    await _storage.write(key: _tokenKey, value: session.token);
    await _storage.write(key: _userKey, value: jsonEncode(session.user.toJson()));
    if (session.refreshToken != null) await _storage.write(key: _refreshKey, value: session.refreshToken);
  }

  Future<void> clear() async {
    _cachedToken = null;
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
    await _storage.delete(key: _refreshKey);
  }
}
