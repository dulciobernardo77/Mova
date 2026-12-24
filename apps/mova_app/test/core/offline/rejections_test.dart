import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/core/network/api_exception.dart';
import 'package:mova_app/core/offline/local_store.dart';
import 'package:mova_app/core/offline/outbox.dart';
import 'package:mova_app/core/offline/outbox_runner.dart';
import 'package:mova_app/core/offline/rejections.dart';
import 'package:mova_app/core/offline/sync_controller.dart';

PendingWrite _meal(
  String clientId, {
  Map<String, dynamic> extra = const <String, dynamic>{},
}) {
  return PendingWrite(
    clientId: clientId,
    method: 'POST',
    path: '/api/v1/nutrition/meals',
    body: <String, dynamic>{
      'clientId': clientId,
      'mealType': 'LUNCH',
      'items': <Map<String, dynamic>>[
        <String, dynamic>{'label': 'Muamba', 'grams': 350, 'kcal': 623},
      ],
      ...extra,
    },
    createdAt: DateTime(2026, 12, 15, 8),
  );
}

const ApiException _invalidMeal = ApiException(
  code: 'invalid_kcal_range',
  message: 'kcal out of range',
  statusCode: 400,
);

Future<void> _restored() => Future<void>.delayed(Duration.zero);

void main() {
  group('RejectedWrite', () {
    test('removes tokens and passwords before it ever reaches storage', () {
      final rejection = RejectedWrite.fromWrite(
        _meal(
          'a',
          extra: <String, dynamic>{
            'password': 'secret-password',
            'accessToken': 'secret-token',
            'nested': <String, dynamic>{
              'refreshToken': 'secret-refresh',
              'safe': 1,
            },
          },
        ),
        _invalidMeal,
        at: DateTime(2026, 12, 15, 9),
      );

      expect(rejection.clientId, 'a');
      expect(rejection.path, '/api/v1/nutrition/meals');
      expect(rejection.code, 'invalid_kcal_range');
      expect(rejection.message, 'kcal out of range');
      expect(rejection.rejectedAt, DateTime(2026, 12, 15, 9));

      expect(rejection.body.containsKey('password'), isFalse);
      expect(rejection.body.containsKey('accessToken'), isFalse);
      expect(rejection.body['nested'], <String, dynamic>{'safe': 1});
      // Enough payload to fix the operation stays available.
      expect(rejection.body['mealType'], 'LUNCH');
      expect(
        (rejection.body['items'] as List<dynamic>).first,
        <String, dynamic>{'label': 'Muamba', 'grams': 350, 'kcal': 623},
      );
    });
  });

  group('RejectionStore', () {
    test('persists rejections across restarts and per account', () async {
      final store = MemoryStore();
      final first = RejectionStore(store, userId: 'user-1');
      final rejection = RejectedWrite.fromWrite(
        _meal('a'),
        _invalidMeal,
        at: DateTime(2026, 12, 15, 9),
      );

      await first.save(rejection);

      final reopened = RejectionStore(store, userId: 'user-1');
      final items = await reopened.all();
      expect(items, hasLength(1));
      expect(items.single.clientId, 'a');
      expect(items.single.code, 'invalid_kcal_range');
      expect(items.single.message, 'kcal out of range');
      expect(items.single.rejectedAt, DateTime(2026, 12, 15, 9));
      expect(items.single.body['mealType'], 'LUNCH');

      // Another account on the same phone never sees them.
      expect(await RejectionStore(store, userId: 'user-2').all(), isEmpty);

      await reopened.remove('a');
      expect(await RejectionStore(store, userId: 'user-1').all(), isEmpty);
    });
  });

  group('SyncController rejections', () {
    test('keeps a rejection visible after the app restarts', () async {
      final store = MemoryStore();
      final outbox = Outbox(store, userId: 'user-1');
      await outbox.add(_meal('a'));
      final rejectedStore = RejectionStore(store, userId: 'user-1');
      final sync = SyncController(
        OutboxRunner(
          outbox: outbox,
          send: (_) async => throw _invalidMeal,
          clock: () => DateTime(2026, 12, 15, 9),
        ),
        outbox,
        rejectionStore: rejectedStore,
        retryInterval: const Duration(days: 1),
      );
      addTearDown(sync.dispose);

      await sync.flush();
      expect(sync.state.rejections, hasLength(1));
      expect(await outbox.count(), 0);

      // A new process reads the same on-disk store.
      final outbox2 = Outbox(store, userId: 'user-1');
      final sync2 = SyncController(
        OutboxRunner(outbox: outbox2, send: (_) async {}),
        outbox2,
        rejectionStore: RejectionStore(store, userId: 'user-1'),
        retryInterval: const Duration(days: 1),
      );
      addTearDown(sync2.dispose);
      await _restored();

      expect(sync2.state.rejected, 1);
      expect(sync2.state.hasRejected, isTrue);
      expect(sync2.state.lastRejection, 'kcal out of range');
      final restored = sync2.state.rejections.single;
      expect(restored.clientId, 'a');
      expect(restored.method, 'POST');
      expect(restored.path, '/api/v1/nutrition/meals');
      expect(restored.code, 'invalid_kcal_range');
      expect(restored.statusCode, 400);
      expect(restored.rejectedAt, DateTime(2026, 12, 15, 9));
      expect(restored.body['mealType'], 'LUNCH');
    });

    test('retrying a corrected rejection keeps the clientId and never duplicates',
        () async {
      final store = MemoryStore();
      final outbox = Outbox(store, userId: 'user-1');
      await outbox.add(_meal('a'));
      final rejectedStore = RejectionStore(store, userId: 'user-1');
      final sent = <PendingWrite>[];
      var reject = true;
      final sync = SyncController(
        OutboxRunner(
          outbox: outbox,
          send: (write) async {
            if (reject) {
              throw _invalidMeal;
            }
            sent.add(write);
          },
        ),
        outbox,
        rejectionStore: rejectedStore,
        retryInterval: const Duration(days: 1),
      );
      addTearDown(sync.dispose);

      await sync.flush();
      expect(sync.state.rejections, hasLength(1));
      expect(await rejectedStore.all(), hasLength(1));

      reject = false;
      // The edit deliberately drops clientId: retry pins the original one back.
      await sync.retryRejection(
        'a',
        body: <String, dynamic>{
          'mealType': 'DINNER',
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'label': 'Muamba', 'grams': 200, 'kcal': 350},
          ],
        },
      );

      expect(sent, hasLength(1));
      expect(sent.single.clientId, 'a');
      expect(sent.single.body['clientId'], 'a');
      expect(sent.single.body['mealType'], 'DINNER');
      expect(await outbox.all(), isEmpty);
      expect(await rejectedStore.all(), isEmpty);
      expect(sync.state.rejections, isEmpty);
      expect(sync.state.hasRejected, isFalse);
    });

    test('discarding a rejection removes it from state and storage', () async {
      final store = MemoryStore();
      final outbox = Outbox(store, userId: 'user-1');
      await outbox.add(_meal('a'));
      final rejectedStore = RejectionStore(store, userId: 'user-1');
      final sync = SyncController(
        OutboxRunner(outbox: outbox, send: (_) async => throw _invalidMeal),
        outbox,
        rejectionStore: rejectedStore,
        retryInterval: const Duration(days: 1),
      );
      addTearDown(sync.dispose);

      await sync.flush();
      expect(sync.state.rejected, 1);

      await sync.discardRejection('a');

      expect(sync.state.rejected, 0);
      expect(sync.state.lastRejection, isNull);
      expect(await rejectedStore.all(), isEmpty);
    });

    test('persists every rejection from one flush pass', () async {
      final store = MemoryStore();
      final outbox = Outbox(store, userId: 'user-1');
      await outbox.add(_meal('a'));
      await outbox.add(_meal('b'));
      final rejectedStore = RejectionStore(store, userId: 'user-1');
      final sync = SyncController(
        OutboxRunner(
          outbox: outbox,
          send: (write) async => throw ApiException(
            code: 'invalid_item',
            message: 'item ${write.clientId} inválido',
            statusCode: 422,
          ),
        ),
        outbox,
        rejectionStore: rejectedStore,
        retryInterval: const Duration(days: 1),
      );
      addTearDown(sync.dispose);

      final result = await sync.flush();

      expect(result.dropped, 2);
      expect(sync.state.rejections.map((r) => r.clientId), <String>['a', 'b']);
      expect(
        (await rejectedStore.all()).map((r) => r.clientId),
        <String>['a', 'b'],
      );
      expect(sync.state.lastRejection, 'item b inválido');
    });
  });
}
