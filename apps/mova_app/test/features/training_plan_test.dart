import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/core/offline/json_cache.dart';
import 'package:mova_app/core/offline/local_store.dart';
import 'package:mova_app/core/offline/offline_context.dart';
import 'package:mova_app/core/offline/outbox.dart';
import 'package:mova_app/core/offline/outbox_runner.dart';
import 'package:mova_app/core/offline/sync_controller.dart';
import 'package:mova_app/features/training/data/plan_models.dart';
import 'package:mova_app/features/training/data/session_models.dart';
import 'package:mova_app/features/training/data/training_api.dart';

/// Answers each plans route and fails like a phone with no signal when `online` is false.
/// `hasPlan` flips the active plan to the real 404 the server sends before an adoption.
class _PlanAdapter implements HttpClientAdapter {
  _PlanAdapter({required this.plan, required this.active, required this.session});

  bool online = true;
  bool hasPlan = true;
  final Map<String, dynamic> plan;
  final Map<String, dynamic> active;
  final Map<String, dynamic> session;
  final List<String> requests = <String>[];
  Map<String, dynamic>? lastSessionBody;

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

    final path = options.path;
    requests.add('${options.method} $path');

    if (path == '$plansPath/active') {
      if (!hasPlan) {
        return _json(
          <String, dynamic>{
            'code': 'no_active_plan',
            'message': 'Ainda não adoptaste um plano.',
          },
          404,
        );
      }
      return _json(active, 200);
    }
    if (path == plansPath) {
      return _json(
        <dynamic>[
          <String, dynamic>{
            'id': plan['id'],
            'title': plan['title'],
            'goal': plan['goal'],
            'level': plan['level'],
            'location': plan['location'],
            'daysPerWeek': plan['daysPerWeek'],
            'days': <String>['Dia A', 'Dia B'],
          },
        ],
        200,
      );
    }
    if (path.endsWith('/adopt')) {
      return _json(<String, dynamic>{...plan, 'template': false}, 201);
    }
    if (path == sessionsPath) {
      lastSessionBody = options.data as Map<String, dynamic>?;
      return _json(session, 201);
    }
    return _json(<String, dynamic>{'code': 'not_found', 'message': path}, 404);
  }

  ResponseBody _json(Object body, int status) {
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }
}

Map<String, dynamic> _planPayload({bool template = true}) {
  return <String, dynamic>{
    'id': 'plan-1',
    'title': 'Corpo inteiro em casa',
    'goal': 'GENERAL_FITNESS',
    'level': 'BEGINNER',
    'location': 'HOME',
    'daysPerWeek': 2,
    'template': template,
    'days': <dynamic>[
      <String, dynamic>{
        'id': 'day-a',
        'dayIndex': 0,
        'title': 'Dia A',
        'focus': 'FULL_BODY',
        'exercises': <dynamic>[
          <String, dynamic>{
            'exerciseId': 'ex-1',
            'name': 'Flexão de braços',
            'muscleGroup': 'CHEST',
            'equipment': 'NONE',
            'sets': 3,
            'repsMin': 8,
            'repsMax': 12,
            'restSeconds': 60,
          },
        ],
      },
      <String, dynamic>{
        'id': 'day-b',
        'dayIndex': 1,
        'title': 'Dia B',
        'focus': 'LEGS',
        'exercises': <dynamic>[
          <String, dynamic>{
            'exerciseId': 'ex-2',
            'name': 'Agachamento livre',
            'muscleGroup': 'LEGS',
            'equipment': 'NONE',
            'sets': 3,
            'repsMin': 10,
            'repsMax': 10,
            'restSeconds': 45,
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
    'planDayId': 'day-a',
    'setCount': 3,
    'totalReps': 30,
    'volumeKg': 0,
    'sets': <dynamic>[
      <String, dynamic>{
        'exerciseId': 'ex-1',
        'setIndex': 1,
        'reps': 10,
        'weightKg': 0,
      },
    ],
  };
}

List<LogSetItem> _threeSets() {
  return const <LogSetItem>[
    LogSetItem(exerciseId: 'ex-1', reps: 10, weightKg: 0),
    LogSetItem(exerciseId: 'ex-1', reps: 10, weightKg: 0),
    LogSetItem(exerciseId: 'ex-1', reps: 10, weightKg: 0),
  ];
}

void main() {
  late MemoryStore store;
  late Outbox outbox;
  late SyncController sync;
  late _PlanAdapter adapter;
  late TrainingApi api;

  setUp(() {
    store = MemoryStore();
    outbox = Outbox(store, userId: 'user-1');
    sync = SyncController(
      OutboxRunner(outbox: outbox, send: (_) async {}),
      outbox,
    );
    adapter = _PlanAdapter(
      plan: _planPayload(),
      active: <String, dynamic>{
        'plan': _planPayload(template: false),
        'nextDayIndex': 1,
      },
      session: _sessionPayload(),
    );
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

  test('a missing active plan is a state, not an error', () async {
    adapter.hasPlan = false;

    expect(await api.activePlan(), isNull);
    expect(adapter.requests, <String>['GET $plansPath/active']);
  });

  test('the plan of the day comes from the rotation index, not the weekday', () async {
    final active = await api.activePlan();

    expect(active, isNotNull);
    expect(active!.plan.title, 'Corpo inteiro em casa');
    expect(active.nextDayIndex, 1);
    expect(active.today?.title, 'Dia B');
    // The prescription is read from the plan, never invented by the screen.
    expect(active.today?.exercises.single.prescription, '3 × 10');
    expect(active.plan.dayAt(0)?.exercises.single.prescription, '3 × 8-12');
    // An index without a matching day falls back to the first day instead of nothing.
    expect(
      ActivePlan(plan: active.plan, nextDayIndex: 9).today?.title,
      'Dia A',
    );
  });

  test('the active plan survives the gym basement through the cache', () async {
    await api.activePlan();
    adapter.online = false;

    final cached = await api.activePlan();

    expect(cached?.plan.title, 'Corpo inteiro em casa');
    expect(cached?.nextDayIndex, 1);
    expect(sync.state.online, isFalse);
  });

  test('the picker opens offline with the cached templates', () async {
    final online = await api.plans();
    expect(online.single.title, 'Corpo inteiro em casa');
    expect(online.single.days, <String>['Dia A', 'Dia B']);

    adapter.online = false;
    final cached = await api.plans();

    expect(cached, hasLength(1));
    expect(cached.single.daysPerWeek, 2);
    expect(sync.state.online, isFalse);
  });

  test('adopting copies the template into a private plan', () async {
    final adopted = await api.adoptPlan('plan-1');

    expect(adopted.template, isFalse);
    expect(adopted.days, hasLength(2));
    expect(adapter.requests, <String>['POST $plansPath/plan-1/adopt']);
  });

  test('a session started from a plan day travels with its planDayId', () async {
    final logged = await api.logSession(sets: _threeSets(), planDayId: 'day-a');

    expect(logged.id, 'session-9');
    expect(logged.planDayId, 'day-a');
    expect(adapter.lastSessionBody?['planDayId'], 'day-a');

    // Queued offline, the reference is kept for the replay; the server drops it if stale.
    adapter.online = false;
    await api.logSession(sets: _threeSets(), planDayId: 'day-a');

    final queued = await outbox.all();
    expect(queued.single.body['planDayId'], 'day-a');
  });
}
