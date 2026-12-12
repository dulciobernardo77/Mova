import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/core/offline/json_cache.dart';
import 'package:mova_app/core/offline/local_store.dart';

void main() {
  late MemoryStore store;
  late JsonCache cache;

  setUp(() {
    store = MemoryStore();
    cache = JsonCache(store, ttl: const Duration(hours: 1));
  });

  test('round-trips a payload and remembers when it was stored', () async {
    final now = DateTime(2026, 12, 12, 9);
    cache = JsonCache(store, ttl: const Duration(hours: 1), clock: () => now);

    await cache.write('user-1', 'day:2026-12-12', <String, dynamic>{'kcal': 743});

    final entry = await cache.read('user-1', 'day:2026-12-12');
    expect(entry, isNotNull);
    expect(entry!.payload['kcal'], 743);
    expect(entry.savedAt, now);
  });

  test('keeps users apart so a shared phone never shows the wrong diary', () async {
    await cache.write('user-1', 'me', <String, dynamic>{'email': 'ana@mova.ao'});
    await cache.write('user-2', 'me', <String, dynamic>{'email': 'rui@mova.ao'});

    expect((await cache.read('user-1', 'me'))!.payload['email'], 'ana@mova.ao');
    expect((await cache.read('user-2', 'me'))!.payload['email'], 'rui@mova.ao');
  });

  test('clear drops every entry of one user and leaves the other intact', () async {
    await cache.write('user-1', 'me', <String, dynamic>{'a': 1});
    await cache.write('user-1', 'day:2026-12-12', <String, dynamic>{'b': 2});
    await cache.write('user-2', 'me', <String, dynamic>{'c': 3});

    await cache.clear('user-1');

    expect(await cache.read('user-1', 'me'), isNull);
    expect(await cache.read('user-1', 'day:2026-12-12'), isNull);
    expect(await cache.read('user-2', 'me'), isNotNull);
  });

  test('forget removes a single entry', () async {
    await cache.write('user-1', 'me', <String, dynamic>{'a': 1});
    await cache.write('user-1', 'day:2026-12-12', <String, dynamic>{'b': 2});

    await cache.forget('user-1', 'me');

    expect(await cache.read('user-1', 'me'), isNull);
    expect(await cache.read('user-1', 'day:2026-12-12'), isNotNull);
  });

  test('marks a value stale after the ttl but still serves it', () async {
    var now = DateTime(2026, 12, 12, 9);
    cache = JsonCache(store, ttl: const Duration(hours: 1), clock: () => now);
    await cache.write('user-1', 'me', <String, dynamic>{'a': 1});

    expect(await cache.isFresh('user-1', 'me'), isTrue);

    now = now.add(const Duration(hours: 2));
    expect(await cache.isFresh('user-1', 'me'), isFalse);
    expect(await cache.read('user-1', 'me'), isNotNull);
  });

  test('a corrupted entry is discarded instead of crashing the screen', () async {
    await store.write('mova.cache.v1.u:user-1.me', '{not json');

    expect(await cache.read('user-1', 'me'), isNull);
    expect(await store.read('mova.cache.v1.u:user-1.me'), isNull);
  });
}
