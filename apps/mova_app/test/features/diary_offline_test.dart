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
import 'package:mova_app/features/nutrition/data/diary_api.dart';

/// Answers with a fixed day payload while "online" and fails like a phone with no signal
/// when the flag is false, so the fallback paths are exercised without a server.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.payload);

  bool online = true;
  final Map<String, dynamic> payload;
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
    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }
}

Map<String, dynamic> _dayPayload() {
  final now = DateTime.now();
  final date = '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';
  return <String, dynamic>{
    'date': date,
    'totals': <String, dynamic>{
      'kcal': 743,
      'proteinG': 45.5,
      'carbsG': 45.5,
      'fatG': 42,
    },
    'target': <String, dynamic>{
      'strategy': 'MANUAL',
      'kcal': 2100,
      'proteinG': 150,
      'carbsG': 210,
      'fatG': 70,
    },
    'waterMl': 500,
    'meals': <dynamic>[],
  };
}

void main() {
  late MemoryStore store;
  late Outbox outbox;
  late SyncController sync;
  late _FakeAdapter adapter;
  late DiaryApi api;

  final DateTime today = DateTime.now();

  setUp(() {
    store = MemoryStore();
    outbox = Outbox(store, userId: 'user-1');
    // The sync controller is not used to replay in these tests: the runner is exercised
    // directly, so the sender can be a no-op.
    sync = SyncController(
      OutboxRunner(outbox: outbox, send: (_) async {}),
      outbox,
    );
    adapter = _FakeAdapter(_dayPayload());
    final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8080'))
      ..httpClientAdapter = adapter;
    api = DiaryApi(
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
    expect(online.totals.kcal, 743);
    expect(online.waterMl, 500);

    adapter.online = false;
    final offline = await api.day(date: today);

    expect(offline.totals.kcal, 743);
    expect(offline.waterMl, 500);
    expect(sync.state.online, isFalse);
  });

  test('a meal logged offline is queued with the id that makes the replay idempotent',
      () async {
    adapter.online = false;

    final meal = await api.logMeal(
      mealType: 'LUNCH',
      items: <LogMealItem>[
        LogMealItem.food(foodId: 'food-1', grams: 350),
      ],
    );

    expect(meal.id, startsWith('local:'));
    final queued = await outbox.all();
    expect(queued, hasLength(1));
    expect(queued.single.path, DiaryApi.mealsPath);
    expect(
      queued.single.body['clientId'],
      meal.id.substring('local:'.length, meal.id.length),
    );
    // The moment is frozen so a replay lands on the day the user ate.
    expect(queued.single.body['loggedAt'], isA<String>());
    expect(sync.state.pending, 1);

    adapter.online = true;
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

  test('water added offline returns the cached total plus the queued glass', () async {
    await api.day(date: today);
    adapter.online = false;

    final total = await api.addWater(250);

    expect(total, 750);
    expect((await outbox.all()).single.path, DiaryApi.waterPath);
  });

  test('the offline day view shows what is still queued', () async {
    await api.day(date: today);
    adapter.online = false;

    await api.logMeal(
      mealType: 'DINNER',
      items: <LogMealItem>[
        LogMealItem.freeText(label: 'Calulu', grams: 300, kcal: 420),
      ],
    );
    final day = await api.day(date: today);

    expect(day.meals, hasLength(1));
    expect(day.meals.single.items.single.label, 'Calulu');
    expect(day.totals.kcal, closeTo(1163, 0.01));
  });

  test('deleting a meal that never reached the server only clears the queue', () async {
    adapter.online = false;
    final meal = await api.logMeal(
      mealType: 'SNACK',
      items: <LogMealItem>[
        LogMealItem.freeText(label: 'Banana', grams: 120, kcal: 105),
      ],
    );

    await api.deleteMeal(meal.id);

    expect(await outbox.count(), 0);
    expect(adapter.requests, isEmpty);
  });
}
