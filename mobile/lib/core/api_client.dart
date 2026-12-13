import 'package:dio/dio.dart';

import 'config.dart';
import 'token_storage.dart';

/// A failed request. [message] is what the app shows: the server's
/// `error.message` when there is one (team contract: phase1.md §4.1).
class ApiException implements Exception {
  const ApiException(this.message, {this.code, this.statusCode, this.isNetwork = false, this.data});

  final String message;

  /// The server's `error.code`, e.g. `TICKET_ALREADY_USED`.
  final String? code;
  final int? statusCode;

  /// True when the server could not be reached at all (offline, timeout).
  final bool isNetwork;

  /// The envelope's `data` (or `error.details`) on a failure, when the
  /// server sent one; e.g. `{ valid: false, reason: "ALREADY_USED" }` from
  /// `POST /checkins/verify`.
  final Object? data;

  factory ApiException.fromDio(DioException e) {
    final network = switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.connectionError =>
        true,
      _ => false,
    };
    final body = e.response?.data;
    if (body is Map) {
      final envelope = ApiEnvelope.parse(body);
      if (envelope.error != null) {
        return envelope.error!.toException(statusCode: e.response?.statusCode, data: envelope.data);
      }
      // Not an envelope: an older or proxy error page with a plain message.
      final plain = (body['message'] ?? body['error'])?.toString();
      if (plain != null) return ApiException(plain, statusCode: e.response?.statusCode);
    }
    return ApiException(
      network ? 'Network unavailable' : 'Request failed',
      statusCode: e.response?.statusCode,
      isNetwork: network,
    );
  }

  @override
  String toString() => message;
}

/// `error` of the unified envelope.
class ApiError {
  const ApiError({required this.code, required this.message, this.details});
  final String code;
  final String message;
  final Object? details;

  ApiException toException({int? statusCode, Object? data}) =>
      ApiException(message, code: code, statusCode: statusCode, data: data ?? details);
}

/// The unified response of the team API (phase1.md §4.1, ARCHITECTURE.md §4):
///
/// ```json
/// { "success": true, "data": { }, "meta": { "page": 1, "limit": 20, "total": 100 }, "error": null }
/// { "success": false, "data": null, "error": { "code": "TICKET_ALREADY_USED", "message": "..." } }
/// ```
class ApiEnvelope {
  const ApiEnvelope({required this.success, this.data, this.meta = const {}, this.error});

  final bool success;
  final Object? data;
  final Map<String, dynamic> meta;
  final ApiError? error;

  /// A body without `success` is taken as bare data (lenient for local mocks).
  factory ApiEnvelope.parse(Object? body) {
    if (body is! Map || !body.containsKey('success')) return ApiEnvelope(success: true, data: body);
    final rawError = body['error'];
    final error = rawError is Map
        ? ApiError(
            code: '${rawError['code'] ?? 'ERROR'}',
            message: '${rawError['message'] ?? 'Request failed'}',
            details: rawError['details'],
          )
        : (body['success'] == false ? const ApiError(code: 'ERROR', message: 'Request failed') : null);
    return ApiEnvelope(
      success: body['success'] == true,
      data: body['data'],
      meta: body['meta'] is Map ? Map<String, dynamic>.from(body['meta'] as Map) : const {},
      error: body['success'] == true ? null : error,
    );
  }
}

/// A list with the envelope's paging info.
class ApiPage {
  const ApiPage(this.items, this.meta);
  final List<Map<String, dynamic>> items;
  final Map<String, dynamic> meta;

  int? get total => (meta['total'] as num?)?.toInt();
}

/// Thin wrapper around Dio: base URL `.../api/v1`, the JWT, the unified
/// envelope (returns its `data`) and every failure as an [ApiException].
class ApiClient {
  ApiClient(this._tokens, {required this.onUnauthorized})
      : dio = Dio(BaseOptions(
          baseUrl: AppConfig.apiBaseUrl,
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 15),
          headers: {'Accept': 'application/json'},
        )) {
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _tokens.readToken();
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        handler.next(options);
      },
      onError: (e, handler) async {
        final path = e.requestOptions.path;
        final body = e.response?.data;
        final code = body is Map && body['error'] is Map ? '${(body['error'] as Map)['code']}' : null;
        // A wrong current password (`POST /users/me/password`) or a failed
        // sign-in is a 401 too: it must not sign the user out.
        if (e.response?.statusCode != 401 || path.startsWith('/auth/') || code == 'INVALID_CREDENTIALS') {
          handler.next(e);
          return;
        }
        // The access token lives 15 minutes: buy a new pair once and retry.
        if (e.requestOptions.extra['retried'] != true && await _refresh()) {
          try {
            final retry = e.requestOptions..extra['retried'] = true;
            retry.headers['Authorization'] = 'Bearer ${await _tokens.readToken()}';
            handler.resolve(await dio.fetch<dynamic>(retry));
            return;
          } on DioException catch (again) {
            handler.next(again);
            return;
          }
        }
        onUnauthorized();
        handler.next(e);
      },
    ));
  }

  Future<bool>? _refreshing;

  /// `POST /auth/refresh` with the stored refresh token; concurrent 401s
  /// share one call.
  Future<bool> _refresh() => _refreshing ??= () async {
        try {
          final refreshToken = await _tokens.readRefreshToken();
          if (refreshToken == null) return false;
          final res = await Dio(BaseOptions(baseUrl: dio.options.baseUrl, headers: {'Accept': 'application/json'}))
              .post<dynamic>('/auth/refresh', data: {'refreshToken': refreshToken});
          final data = asMap(ApiEnvelope.parse(res.data).data);
          final token = data['accessToken'] ?? data['token'];
          if (token == null) return false;
          await _tokens.saveTokens('$token', data['refreshToken']?.toString());
          return true;
        } catch (_) {
          return false;
        } finally {
          _refreshing = null;
        }
      }();

  final TokenStorage _tokens;
  final void Function() onUnauthorized;
  final Dio dio;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async =>
      (await _send(() => dio.get<dynamic>(path, queryParameters: query))).data;

  /// For paged lists: the items plus `meta` (`page`, `limit`, `total`).
  Future<ApiPage> getPage(String path, {Map<String, dynamic>? query}) async {
    final envelope = await _send(() => dio.get<dynamic>(path, queryParameters: query));
    return ApiPage(asList(envelope.data), envelope.meta);
  }

  Future<dynamic> post(String path, [Object? body]) async => (await _send(() => dio.post<dynamic>(path, data: body))).data;

  Future<dynamic> patch(String path, [Object? body]) async => (await _send(() => dio.patch<dynamic>(path, data: body))).data;

  Future<dynamic> delete(String path) async => (await _send(() => dio.delete<dynamic>(path))).data;

  Future<ApiEnvelope> _send(Future<Response<dynamic>> Function() call) async {
    final Response<dynamic> response;
    try {
      response = await call();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
    final envelope = ApiEnvelope.parse(response.data);
    if (!envelope.success) {
      throw (envelope.error ?? const ApiError(code: 'ERROR', message: 'Request failed'))
          .toException(statusCode: response.statusCode, data: envelope.data);
    }
    return envelope;
  }
}

/// The envelope's `data` as a list. Accepts `[...]`, `{ items: [...] }` and
/// `{ data: [...] }`.
List<Map<String, dynamic>> asList(dynamic body) {
  final raw = body is List
      ? body
      : body is Map && body['items'] is List
          ? body['items'] as List
          : body is Map && body['data'] is List
              ? body['data'] as List
              : const [];
  return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
}

/// The envelope's `data` as an object. Accepts `{...}` and `{ data: {...} }`.
Map<String, dynamic> asMap(dynamic body) {
  if (body is Map && body['data'] is Map && !body.containsKey('id')) return Map<String, dynamic>.from(body['data'] as Map);
  if (body is Map) return Map<String, dynamic>.from(body);
  return <String, dynamic>{};
}
