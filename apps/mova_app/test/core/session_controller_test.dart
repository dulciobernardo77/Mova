import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/core/network/api_client.dart';
import 'package:mova_app/core/network/api_exception.dart';
import 'package:mova_app/core/session/session.dart';
import 'package:mova_app/core/session/session_controller.dart';
import 'package:mova_app/core/session/session_store.dart';

/// A [SessionStore] backed by memory: the real one needs a platform keystore.
class _MemorySessionStore extends SessionStore {
  _MemorySessionStore() : super(const FlutterSecureStorage());

  Session? saved;
  int clears = 0;

  @override
  Future<Session?> restore() async => saved;

  @override
  Future<void> save(Session session) async {
    saved = session;
  }

  @override
  Future<void> clear() async {
    clears += 1;
    saved = null;
  }
}

typedef _Responder = Future<ResponseBody> Function(RequestOptions options);

class _Adapter implements HttpClientAdapter {
  _Adapter(this.responder);

  final _Responder responder;
  int calls = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    calls += 1;
    return responder(options);
  }
}

ResponseBody _json(int status, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

Dio _dio(_Adapter adapter) {
  return Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8080'))
    ..httpClientAdapter = adapter;
}

Session _session() {
  return Session(
    userId: 'u-1',
    email: 'atleta@mova.ao',
    accessToken: 'access-old',
    refreshToken: 'refresh-old',
    accessTokenExpiresAt: DateTime.utc(2026, 12, 15, 10),
  );
}

Map<String, dynamic> _rotatedPayload() {
  return <String, dynamic>{
    'user': <String, dynamic>{
      'id': 'u-1',
      'email': 'atleta@mova.ao',
      'locale': 'pt-AO',
      'region': 'AO',
    },
    'tokens': <String, dynamic>{
      'accessToken': 'access-new',
      'refreshToken': 'refresh-new',
      'accessTokenExpiresAt': '2026-12-15T10:15:00Z',
    },
  };
}

void main() {
  test('a network failure during refresh keeps the session', () async {
    final store = _MemorySessionStore();
    final refreshAdapter = _Adapter(
      (options) async => throw DioException.connectionError(
        requestOptions: options,
        reason: 'sem rede',
      ),
    );
    final controller = SessionController(
      store,
      _dio(refreshAdapter),
      initial: _session(),
    );

    final outcome = await controller.refresh();

    expect(outcome, RefreshOutcome.unavailable);
    expect(controller.state, isNotNull);
    expect(controller.state!.refreshToken, 'refresh-old');
    expect(store.clears, 0);
  });

  test('a 5xx during refresh keeps the session', () async {
    final store = _MemorySessionStore();
    final refreshAdapter = _Adapter(
      (options) async => _json(503, <String, dynamic>{'code': 'unavailable'}),
    );
    final controller = SessionController(
      store,
      _dio(refreshAdapter),
      initial: _session(),
    );

    final outcome = await controller.refresh();

    expect(outcome, RefreshOutcome.unavailable);
    expect(controller.state, isNotNull);
    expect(store.clears, 0);
  });

  test('a rejected refresh token ends the session for good', () async {
    final store = _MemorySessionStore();
    final refreshAdapter = _Adapter(
      (options) async => _json(
        401,
        <String, dynamic>{
          'code': 'refresh_token_reused',
          'message': 'Session expired. Please sign in again.',
        },
      ),
    );
    final controller = SessionController(
      store,
      _dio(refreshAdapter),
      initial: _session(),
    );

    final outcome = await controller.refresh();

    expect(outcome, RefreshOutcome.expired);
    expect(controller.state, isNull);
    expect(store.clears, 1);
  });

  test('simultaneous refresh calls share a single request', () async {
    final store = _MemorySessionStore();
    final gate = Completer<void>();
    final refreshAdapter = _Adapter((options) async {
      await gate.future;
      return _json(200, _rotatedPayload());
    });
    final controller = SessionController(
      store,
      _dio(refreshAdapter),
      initial: _session(),
    );

    final first = controller.refresh();
    final second = controller.refresh();
    gate.complete();
    final outcomes = await Future.wait<RefreshOutcome>(<Future<RefreshOutcome>>[
      first,
      second,
    ]);

    expect(outcomes, everyElement(RefreshOutcome.rotated));
    expect(refreshAdapter.calls, 1);
    expect(controller.state!.refreshToken, 'refresh-new');
  });

  test('a temporary refresh failure surfaces as offline, not as a logout',
      () async {
    final store = _MemorySessionStore();
    final refreshAdapter = _Adapter(
      (options) async => throw DioException.connectionError(
        requestOptions: options,
        reason: 'sem rede',
      ),
    );
    final apiAdapter = _Adapter(
      (options) async => _json(401, <String, dynamic>{'code': 'unauthorized'}),
    );
    final controller = SessionController(
      store,
      _dio(refreshAdapter),
      initial: _session(),
    );
    final dio = _dio(apiAdapter);
    dio.interceptors.add(
      AuthInterceptor(
        readAccessToken: () => controller.state?.accessToken,
        refreshSession: controller.refresh,
        retryClient: _dio(apiAdapter),
      ),
    );

    Object? failure;
    try {
      await dio.get<Map<String, dynamic>>('/api/v1/me');
    } catch (error) {
      failure = error;
    }

    expect(failure, isA<DioException>());
    expect(isNetworkFailure(failure!), isTrue);
    expect(ApiException.fromDio(failure as DioException).isOffline, isTrue);
    expect(controller.state, isNotNull);
    expect(store.clears, 0);
  });

  test('concurrent 401s rotate once and both requests are replayed', () async {
    final store = _MemorySessionStore();
    final gate = Completer<void>();
    final refreshAdapter = _Adapter((options) async {
      await gate.future;
      return _json(200, _rotatedPayload());
    });
    final apiAdapter = _Adapter((options) async {
      final auth = options.headers['Authorization'];
      if (auth == 'Bearer access-new') {
        return _json(200, <String, dynamic>{'ok': true});
      }
      return _json(401, <String, dynamic>{'code': 'unauthorized'});
    });
    final controller = SessionController(
      store,
      _dio(refreshAdapter),
      initial: _session(),
    );
    final dio = _dio(apiAdapter);
    dio.interceptors.add(
      AuthInterceptor(
        readAccessToken: () => controller.state?.accessToken,
        refreshSession: controller.refresh,
        retryClient: _dio(apiAdapter),
      ),
    );

    final responses = Future.wait<Response<dynamic>>(<Future<Response<dynamic>>>[
      dio.get<dynamic>('/api/v1/me'),
      dio.get<dynamic>('/api/v1/me'),
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    gate.complete();
    final results = await responses;

    expect(results.map((response) => response.statusCode), <int>[200, 200]);
    expect(refreshAdapter.calls, 1);
    expect(controller.state!.accessToken, 'access-new');
  });

  test('a valid refresh replays the original request exactly once', () async {
    final store = _MemorySessionStore();
    final refreshAdapter = _Adapter(
      (options) async => _json(200, _rotatedPayload()),
    );
    final apiAdapter = _Adapter((options) async {
      if (options.headers['Authorization'] == 'Bearer access-new') {
        return _json(200, <String, dynamic>{'ok': true});
      }
      return _json(401, <String, dynamic>{'code': 'unauthorized'});
    });
    final controller = SessionController(
      store,
      _dio(refreshAdapter),
      initial: _session(),
    );
    final dio = _dio(apiAdapter);
    dio.interceptors.add(
      AuthInterceptor(
        readAccessToken: () => controller.state?.accessToken,
        refreshSession: controller.refresh,
        retryClient: _dio(apiAdapter),
      ),
    );

    final response = await dio.get<Map<String, dynamic>>('/api/v1/me');

    expect(response.statusCode, 200);
    expect(response.data!['ok'], isTrue);
    expect(refreshAdapter.calls, 1);
    expect(apiAdapter.calls, 2);
    expect(controller.state!.accessToken, 'access-new');
  });

  test('an invalid session propagates the 401 without replaying', () async {
    final store = _MemorySessionStore();
    final refreshAdapter = _Adapter(
      (options) async => _json(
        401,
        <String, dynamic>{
          'code': 'refresh_token_reused',
          'message': 'Session expired. Please sign in again.',
        },
      ),
    );
    final apiAdapter = _Adapter(
      (options) async => _json(401, <String, dynamic>{'code': 'unauthorized'}),
    );
    final controller = SessionController(
      store,
      _dio(refreshAdapter),
      initial: _session(),
    );
    final dio = _dio(apiAdapter);
    dio.interceptors.add(
      AuthInterceptor(
        readAccessToken: () => controller.state?.accessToken,
        refreshSession: controller.refresh,
        retryClient: _dio(apiAdapter),
      ),
    );

    Object? failure;
    try {
      await dio.get<Map<String, dynamic>>('/api/v1/me');
    } catch (error) {
      failure = error;
    }

    expect(failure, isA<DioException>());
    expect((failure as DioException).response?.statusCode, 401);
    expect(apiAdapter.calls, 1);
    expect(refreshAdapter.calls, 1);
    expect(controller.state, isNull);
    expect(store.clears, 1);
  });

  test('a 5xx during refresh surfaces as offline without replaying', () async {
    final store = _MemorySessionStore();
    final refreshAdapter = _Adapter(
      (options) async => _json(503, <String, dynamic>{'code': 'unavailable'}),
    );
    final apiAdapter = _Adapter(
      (options) async => _json(401, <String, dynamic>{'code': 'unauthorized'}),
    );
    final controller = SessionController(
      store,
      _dio(refreshAdapter),
      initial: _session(),
    );
    final dio = _dio(apiAdapter);
    dio.interceptors.add(
      AuthInterceptor(
        readAccessToken: () => controller.state?.accessToken,
        refreshSession: controller.refresh,
        retryClient: _dio(apiAdapter),
      ),
    );

    Object? failure;
    try {
      await dio.get<Map<String, dynamic>>('/api/v1/me');
    } catch (error) {
      failure = error;
    }

    expect(failure, isA<DioException>());
    expect(isNetworkFailure(failure!), isTrue);
    expect(ApiException.fromDio(failure as DioException).isOffline, isTrue);
    expect(apiAdapter.calls, 1);
    expect(refreshAdapter.calls, 1);
    expect(controller.state, isNotNull);
    expect(store.clears, 0);
  });

  test('a replay that still returns 401 is not retried a second time',
      () async {
    final store = _MemorySessionStore();
    final refreshAdapter = _Adapter(
      (options) async => _json(200, _rotatedPayload()),
    );
    final apiAdapter = _Adapter(
      (options) async => _json(401, <String, dynamic>{'code': 'unauthorized'}),
    );
    final controller = SessionController(
      store,
      _dio(refreshAdapter),
      initial: _session(),
    );
    final dio = _dio(apiAdapter);
    dio.interceptors.add(
      AuthInterceptor(
        readAccessToken: () => controller.state?.accessToken,
        refreshSession: controller.refresh,
        retryClient: _dio(apiAdapter),
      ),
    );

    Object? failure;
    try {
      await dio.get<Map<String, dynamic>>('/api/v1/me');
    } catch (error) {
      failure = error;
    }

    expect(failure, isA<DioException>());
    expect((failure as DioException).response?.statusCode, 401);
    expect(apiAdapter.calls, 2);
    expect(refreshAdapter.calls, 1);
  });
}
