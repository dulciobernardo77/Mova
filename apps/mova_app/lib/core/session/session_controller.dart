import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client.dart';
import 'session.dart';
import 'session_store.dart';

/// Owns the authenticated session: restore, adopt, refresh (single-flight on the interceptor
/// side) and logout. Everything else in the app reads the session from here.
class SessionController extends StateNotifier<Session?> {
  SessionController(this._store, this._dio, {Session? initial})
      : super(initial);

  final SessionStore _store;
  final Dio _dio;

  Future<void> adopt(Session session) async {
    state = session;
    await _store.save(session);
  }

  Future<void> forceLogout() async {
    state = null;
    await _store.clear();
  }

  /// Rotates the refresh token. Returns false when the session is gone for good.
  Future<bool> refresh() async {
    final current = state;
    if (current == null) {
      return false;
    }
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/auth/refresh',
        data: <String, dynamic>{'refreshToken': current.refreshToken},
      );
      final payload = response.data;
      if (payload == null) {
        return false;
      }
      await adopt(Session.fromAuthPayload(payload));
      return true;
    } on DioException {
      await forceLogout();
      return false;
    }
  }

  Future<void> logout() async {
    final current = state;
    if (current != null) {
      try {
        await _dio.post<void>(
          '/api/v1/auth/logout',
          data: <String, dynamic>{'refreshToken': current.refreshToken},
        );
      } on DioException {
        // Best effort: the local session is cleared either way.
      }
    }
    await forceLogout();
  }
}

final sessionProvider = StateNotifierProvider<SessionController, Session?>((ref) {
  return SessionController(
    ref.watch(sessionStoreProvider),
    ref.watch(bareDioProvider),
  );
});

/// Authenticated HTTP client used by every feature API.
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(movaBaseOptions());
  final retryClient = Dio(movaBaseOptions());

  dio.interceptors.add(
    AuthInterceptor(
      readAccessToken: () => ref.read(sessionProvider)?.accessToken,
      refreshSession: () => ref.read(sessionProvider.notifier).refresh(),
      retryClient: retryClient,
    ),
  );

  ref.onDispose(() {
    dio.close(force: true);
    retryClient.close(force: true);
  });
  return dio;
});
