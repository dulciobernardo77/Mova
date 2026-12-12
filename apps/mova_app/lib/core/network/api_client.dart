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
  final Future<bool> Function() refreshSession;

  /// Same base options as the intercepted client, without interceptors: replayed requests
  /// must not re-enter this interceptor.
  final Dio _retryClient;

  Future<bool>? _refreshing;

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

    final refreshed = await (_refreshing ??=
        refreshSession().whenComplete(() => _refreshing = null));

    if (!refreshed) {
      handler.next(err);
      return;
    }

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
