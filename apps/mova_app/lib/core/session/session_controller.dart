import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client.dart';
import 'session.dart';
import 'session_store.dart';

/// Owns the authenticated session: restore, adopt, refresh and logout. Everything else in
/// the app reads the session from here.
class SessionController extends StateNotifier<Session?> {
  SessionController(this._store, this._dio, {Session? initial})
      : super(initial);

  final SessionStore _store;
  final Dio _dio;

  /// Shared by every caller so simultaneous 401s never send two refresh requests: the
  /// backend rotates refresh tokens and treats a replay as theft.
  Future<RefreshOutcome>? _refreshing;

  Future<void> adopt(Session session) async {
    state = session;
    await _store.save(session);
  }

  Future<void> forceLogout() async {
    state = null;
    await _store.clear();
  }

  /// Rotates the refresh token (single-flight).
  ///
  /// Only a definitive rejection from the server ends the session. A lost connection, a
  /// timeout or a 5xx is temporary: the stored session is preserved so the next attempt
  /// (or the next app launch) can still use it.
  Future<RefreshOutcome> refresh() {
    final inFlight = _refreshing;
    if (inFlight != null) {
      return inFlight;
    }
    final attempt = _performRefresh().whenComplete(() => _refreshing = null);
    _refreshing = attempt;
    return attempt;
  }

  Future<RefreshOutcome> _performRefresh() async {
    final current = state;
    if (current == null) {
      return RefreshOutcome.expired;
    }
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/auth/refresh',
        data: <String, dynamic>{'refreshToken': current.refreshToken},
      );
      final payload = response.data;
      if (payload == null) {
        return RefreshOutcome.unavailable;
      }
      await adopt(Session.fromAuthPayload(payload));
      return RefreshOutcome.rotated;
    } on DioException catch (error) {
      if (_isDefinitiveRejection(error)) {
        await forceLogout();
        return RefreshOutcome.expired;
      }
      return RefreshOutcome.unavailable;
    } on FormatException {
      // A malformed response is a server problem, not proof the session is invalid.
      return RefreshOutcome.unavailable;
    }
  }

  bool _isDefinitiveRejection(DioException error) {
    final status = error.response?.statusCode;
    return status == 400 || status == 401 || status == 403;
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
