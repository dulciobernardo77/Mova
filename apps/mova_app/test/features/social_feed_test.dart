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
import 'package:mova_app/features/social/data/social_api.dart';
import 'package:mova_app/features/social/data/social_models.dart';

/// Answers each social route and fails like a phone with no signal when `online` is false.
class _SocialAdapter implements HttpClientAdapter {
  bool online = true;
  final List<String> requests = <String>[];
  String? lastBefore;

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

    if (path == socialFeedPath) {
      final before = options.queryParameters['before'] as String?;
      if (before == null) {
        final newest = DateTime.utc(2026, 12, 13, 8, 30);
        return _json(<String, dynamic>{
          'items': <dynamic>[
            _item('s-2', 'bob-1', 'Bob', newest, kudos: 1),
            _item('s-1', 'ana-1', 'Ana', newest.subtract(const Duration(hours: 2))),
          ],
          'nextBefore': newest.toIso8601String(),
        }, 200);
      }
      lastBefore = before;
      return _json(<String, dynamic>{
        'items': <dynamic>[
          _item('s-0', 'ana-1', 'Ana', DateTime.utc(2026, 12, 12, 20)),
        ],
        'nextBefore': null,
      }, 200);
    }
    if (path == socialAthletesPath) {
      return _json(<dynamic>[
        <String, dynamic>{
          'id': 'bob-1',
          'displayName': 'Descoberta Bob',
          'visibility': 'PUBLIC',
          'following': false,
        },
        <String, dynamic>{
          'id': 'carla-1',
          'displayName': 'Atleta Carla',
          'visibility': 'FOLLOWERS',
          'following': true,
        },
      ], 200);
    }
    if (path.startsWith('$socialFollowingPath/')) {
      final id = path.split('/').last;
      return _json(<String, dynamic>{
        'id': id,
        'displayName': 'Descoberta Bob',
        'visibility': 'PUBLIC',
        'following': true,
      }, 201);
    }
    if (path == socialFollowingPath) {
      return _json(<dynamic>[
        <String, dynamic>{
          'id': 'carla-1',
          'displayName': 'Atleta Carla',
          'visibility': 'FOLLOWERS',
          'following': true,
        },
      ], 200);
    }
    if (path.startsWith('/api/v1/social/sessions/') && path.endsWith('/kudos')) {
      final on = options.method == 'POST';
      return _json(<String, dynamic>{
        'kudos': on ? 2 : 1,
        'kudosByMe': on,
      }, 200);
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

  Map<String, dynamic> _item(
    String id,
    String authorId,
    String authorName,
    DateTime startedAt, {
    int kudos = 0,
  }) {
    return <String, dynamic>{
      'id': id,
      'authorId': authorId,
      'authorName': authorName,
      'startedAt': startedAt.toIso8601String(),
      'setCount': 3,
      'totalReps': 30,
      'volumeKg': 1800.0,
      'exercises': <String>['Agachamento', 'Remada'],
      'kudos': kudos,
      'kudosByMe': false,
    };
  }
}

void main() {
  late MemoryStore store;
  late Outbox outbox;
  late SyncController sync;
  late _SocialAdapter adapter;
  late SocialApi api;

  setUp(() {
    store = MemoryStore();
    outbox = Outbox(store, userId: 'user-1');
    sync = SyncController(
      OutboxRunner(outbox: outbox, send: (_) async {}),
      outbox,
    );
    adapter = _SocialAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8080'))
      ..httpClientAdapter = adapter;
    api = SocialApi(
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

  test('the feed arrives with its keyset cursor', () async {
    final page = await api.feed();

    expect(page.items, hasLength(2));
    expect(page.items.first.authorName, 'Bob');
    expect(page.items.first.exercises, <String>['Agachamento', 'Remada']);
    expect(page.items.first.volumeKg, 1800);
    expect(page.items.first.kudos, 1);
    expect(page.hasMore, isTrue);
    expect(adapter.requests, <String>['GET $socialFeedPath']);

    final older = await api.feed(before: page.nextBefore);

    expect(older.items.single.id, 's-0');
    expect(older.hasMore, isFalse);
    // The cursor travels as ISO_INSTANT, exactly the format the server binds.
    expect(adapter.lastBefore, '2026-12-13T08:30:00.000Z');
  });

  test('the first page survives the gym basement, older pages are live-only', () async {
    await api.feed();
    adapter.online = false;

    final cached = await api.feed();
    expect(cached.items, hasLength(2));
    expect(cached.items.first.setCount, 3);
    expect(sync.state.online, isFalse);

    // Nothing to answer a scroll request with: the cache holds the page that opens the tab.
    await expectLater(
      api.feed(before: DateTime.utc(2026, 12, 13, 8, 30)),
      throwsA(isA<ApiException>()),
    );
  });

  test('discovery caches the unfiltered list and filters it offline', () async {
    final online = await api.athletes();

    expect(online.map((athlete) => athlete.displayName),
        <String>['Descoberta Bob', 'Atleta Carla']);
    expect(online.first.isPublic, isTrue);
    expect(online.first.following, isFalse);

    adapter.online = false;
    final filtered = await api.athletes(query: 'carla');

    expect(filtered.single.displayName, 'Atleta Carla');
    expect(filtered.single.following, isTrue);
  });

  test('kudos toggles in place with the count the server returns', () async {
    final added = await api.toggleKudos('s-2', on: true);
    expect(added.kudos, 2);
    expect(added.kudosByMe, isTrue);

    final removed = await api.toggleKudos('s-2', on: false);
    expect(removed.kudos, 1);
    expect(removed.kudosByMe, isFalse);

    expect(adapter.requests, <String>[
      'POST ${kudosPath('s-2')}',
      'DELETE ${kudosPath('s-2')}',
    ]);
  });

  test('following and unfollowing hit the same edge', () async {
    final athlete = await api.follow('bob-1');
    expect(athlete.following, isTrue);
    expect(athlete.displayName, 'Descoberta Bob');

    await api.unfollow('bob-1');

    expect(adapter.requests, <String>[
      'POST ${followPath('bob-1')}',
      'DELETE ${followPath('bob-1')}',
    ]);
  });

  test('the following list is cached for the offline picker', () async {
    final online = await api.following();
    expect(online.single.displayName, 'Atleta Carla');

    adapter.online = false;
    final cached = await api.following();

    expect(cached.single.id, 'carla-1');
    expect(sync.state.online, isFalse);
  });
}
