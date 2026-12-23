import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';

/// Shared client configuration: one place to change timeouts or headers.
BaseOptions movaBaseOptions() => BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: AppConfig.requestTimeout,
      receiveTimeout: AppConfig.requestTimeout,
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
    );

/// Dio without interceptors: used for authentication calls and for refresh, so that a failing
/// refresh can never recurse back into the interceptor.
final bareDioProvider = Provider<Dio>((ref) {
  final dio = Dio(movaBaseOptions());
  ref.onDispose(() => dio.close(force: true));
  return dio;
});

/// What a refresh attempt achieved, so the interceptor can react without guessing.
enum RefreshOutcome {
  /// A new access token is in place: the failed request can be replayed.
  rotated,

  /// The server definitively rejected the refresh token: the session is gone.
  expired,

  /// The phone or the server could not be reached: keep the session and retry later.
  unavailable,
}

/// Attaches the bearer token and transparently refreshes it once on a 401.
///
/// Concurrent 401s share a single refresh (single-flight) because the backend rotates refresh
/// tokens: two parallel refreshes would revoke each other and log the user out.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this.readAccessToken,
    required this.refreshSession,
    required Dio retryClient,
  }) : _retryClient = retryClient;

  final String? Function() readAccessToken;
  final Future<RefreshOutcome> Function() refreshSession;

  /// Same base options as the intercepted client, without interceptors: replayed requests
  /// must not re-enter this interceptor.
  final Dio _retryClient;

  Future<RefreshOutcome>? _refreshing;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = readAccessToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final isAuthEndpoint = err.requestOptions.path.contains('/api/v1/auth/');
    if (err.response?.statusCode != 401 || isAuthEndpoint) {
      handler.next(err);
      return;
    }

    // Another request may already have rotated the token while this one was in flight:
    // replay straight away instead of rotating a second time.
    final sentToken = _bearerToken(err.requestOptions);
    final currentToken = readAccessToken();
    if (currentToken != null &&
        currentToken.isNotEmpty &&
        sentToken != null &&
        sentToken != currentToken) {
      await _retry(err, handler);
      return;
    }

    final outcome = await (_refreshing ??=
        refreshSession().whenComplete(() => _refreshing = null));

    switch (outcome) {
      case RefreshOutcome.rotated:
        await _retry(err, handler);
        return;
      case RefreshOutcome.expired:
        handler.next(err);
        return;
      case RefreshOutcome.unavailable:
        // The session is still valid; only the network is not. Surface the failure as a
        // connection error so every API falls back to its cache or queues the write.
        handler.next(DioException(
          requestOptions: err.requestOptions,
          type: DioExceptionType.connectionError,
          message: 'Sem ligação ao servidor. Verifica a tua internet e tenta de novo.',
        ));
        return;
    }
  }

  String? _bearerToken(RequestOptions options) {
    final header = options.headers['Authorization'];
    if (header is String && header.startsWith('Bearer ')) {
      return header.substring('Bearer '.length);
    }
    return null;
  }

  Future<void> _retry(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    try {
      final token = readAccessToken() ?? '';
      final options = err.requestOptions
        ..headers['Authorization'] = 'Bearer $token';
      final response = await _retryClient.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }
}
