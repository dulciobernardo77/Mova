import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/core/network/api_exception.dart';
import 'package:mova_app/core/offline/json_cache.dart';
import 'package:mova_app/core/offline/local_store.dart';
import 'package:mova_app/core/offline/offline_context.dart';
import 'package:mova_app/core/offline/outbox.dart';
import 'package:mova_app/core/offline/outbox_runner.dart';
import 'package:mova_app/core/offline/sync_controller.dart';
import 'package:mova_app/features/training/data/session_models.dart';
import 'package:mova_app/features/training/data/training_api.dart';

/// Answers the day view and the log endpoint while "online" and fails like a phone with no
/// signal when the flag is false, so the fallback paths are exercised without a server.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter({required this.day, required this.session});

  bool online = true;
  final Map<String, dynamic> day;
  final Map<String, dynamic> session;
  final List<String> requests = <String>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (!online) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'sem rede',
      );
    }
    requests.add('${options.method} ${options.path}');
    final body = options.method == 'POST' ? session : day;
    return ResponseBody.fromString(
      jsonEncode(body),
      options.method == 'POST' ? 201 : 200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }
}

String _isoDate(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

Map<String, dynamic> _dayPayload() {
  final now = DateTime.now();
  return <String, dynamic>{
    'date': _isoDate(now),
    'sessions': 1,
    'sets': 2,
    'volumeKg': 1320.0,
    'items': <dynamic>[
      <String, dynamic>{
        'id': 'session-1',
        'clientId': 'c-1',
        'startedAt': DateTime(now.year, now.month, now.day, 7, 30)
            .toUtc()
            .toIso8601String(),
        'perceivedEffort': 8,
        'setCount': 2,
        'totalReps': 22,
        'volumeKg': 1320.0,
        'sets': <dynamic>[
          <String, dynamic>{
            'exerciseId': 'ex-1',
            'setIndex': 1,
            'reps': 10,
            'weightKg': 60,
          },
          <String, dynamic>{
            'exerciseId': 'ex-1',
            'setIndex': 2,
            'reps': 12,
            'weightKg': 60,
          },
        ],
      },
    ],
  };
}

Map<String, dynamic> _sessionPayload() {
  return <String, dynamic>{
    'id': 'session-9',
    'clientId': 'c-server',
    'startedAt': DateTime.now().toUtc().toIso8601String(),
    'perceivedEffort': 7,
    'setCount': 1,
    'totalReps': 8,
    'volumeKg': 800.0,
    'sets': <dynamic>[
      <String, dynamic>{
        'exerciseId': 'ex-1',
        'setIndex': 1,
        'reps': 8,
        'weightKg': 100,
      },
    ],
  };
}

List<LogSetItem> _twoSets() {
  return const <LogSetItem>[
    LogSetItem(exerciseId: 'ex-1', reps: 10, weightKg: 100),
    LogSetItem(exerciseId: 'ex-1', reps: 10, weightKg: 100),
  ];
}

void main() {
  late MemoryStore store;
  late Outbox outbox;
  late SyncController sync;
  late _FakeAdapter adapter;
  late TrainingApi api;

  final DateTime today = DateTime.now();

  setUp(() {
    store = MemoryStore();
    outbox = Outbox(store, userId: 'user-1');
    // The sync controller is not used to replay here: the runner is exercised directly,
    // so the sender can be a no-op.
    sync = SyncController(
      OutboxRunner(outbox: outbox, send: (_) async {}),
      outbox,
    );
    adapter = _FakeAdapter(day: _dayPayload(), session: _sessionPayload());
    final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8080'))
      ..httpClientAdapter = adapter;
    api = TrainingApi(
      dio,
      offline: OfflineContext(
        cache: JsonCache(store),
        outbox: outbox,
        sync: sync,
        userId: () => 'user-1',
      ),
    );
  });

  tearDown(() => sync.dispose());

  test('serves the cached day when the phone loses the network', () async {
    final online = await api.day(date: today);
    expect(online.sessions, 1);
    expect(online.volumeKg, 1320);
    expect(online.items.single.perceivedEffort, 8);

    adapter.online = false;
    final offline = await api.day(date: today);

    expect(offline.sessions, 1);
    expect(offline.volumeKg, 1320);
    expect(sync.state.online, isFalse);
  });

  test('logging online returns the server session, not a local copy', () async {
    final logged = await api.logSession(sets: _twoSets());

    expect(logged.id, 'session-9');
    expect(logged.isLocal, isFalse);
    expect(logged.totalReps, 8);
    expect(adapter.requests, <String>['POST $sessionsPath']);
  });

  test('a session logged offline is queued with the id that makes the replay idempotent',
      () async {
    adapter.online = false;

    final logged = await api.logSession(sets: _twoSets(), perceivedEffort: 9);

    expect(logged.id, startsWith('local:'));
    expect(logged.setCount, 2);
    expect(logged.totalReps, 20);
    expect(logged.volumeKg, 2000);

    final queued = await outbox.all();
    expect(queued, hasLength(1));
    expect(queued.single.path, sessionsPath);
    expect(queued.single.body['clientId'], logged.clientId);
    // The moment is frozen so a replay lands on the day the user trained.
    expect(queued.single.body['startedAt'], isA<String>());
    expect(queued.single.body['perceivedEffort'], 9);
    expect(sync.state.pending, 1);

    final replayed = <PendingWrite>[];
    final result = await OutboxRunner(
      outbox: outbox,
      send: (write) async => replayed.add(write),
    ).flush();

    expect(result.sent, 1);
    expect(result.remaining, 0);
    expect(replayed.single.body, queued.single.body);
    expect(await outbox.count(), 0);
  });

  test('the offline day view shows the queued session on top of the cached one', () async {
    await api.day(date: today);
    adapter.online = false;

    await api.logSession(sets: _twoSets());
    final day = await api.day(date: today);

    expect(day.sessions, 2);
    expect(day.sets, 4);
    expect(day.volumeKg, closeTo(3320, 0.01));
    final local = day.items.where((item) => item.isLocal).toList();
    expect(local, hasLength(1));
    expect(local.single.setCount, 2);
    expect(local.single.totalReps, 20);
  });

  test('a failed request that is not a network failure is not queued', () async {
    final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8080'))
      ..httpClientAdapter = _FailingAdapter();
    final failing = TrainingApi(
      dio,
      offline: OfflineContext(
        cache: JsonCache(store),
        outbox: outbox,
        sync: sync,
        userId: () => 'user-1',
      ),
    );

    await expectLater(
      failing.logSession(sets: _twoSets()),
      throwsA(isA<ApiException>()),
    );
    expect(await outbox.count(), 0);
  });
}

/// Answers 400, which the runner must not treat as a signal problem.
class _FailingAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(<String, dynamic>{'code': 'validation_failed', 'message': 'inválido'}),
      400,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }
}
