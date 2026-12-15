import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/core/network/api_exception.dart';
import 'package:mova_app/core/offline/local_store.dart';
import 'package:mova_app/core/offline/outbox.dart';
import 'package:mova_app/core/offline/outbox_runner.dart';

PendingWrite _meal(String clientId, {int amount = 1}) {
  return PendingWrite(
    clientId: clientId,
    method: 'POST',
    path: '/api/v1/nutrition/meals',
    body: <String, dynamic>{'clientId': clientId, 'amount': amount},
    createdAt: DateTime(2026, 12, 12, 8),
  );
}

void main() {
  late MemoryStore store;

  setUp(() => store = MemoryStore());

  group('Outbox', () {
    test('keeps FIFO order across restarts', () async {
      final outbox = Outbox(store, userId: 'user-1');
      await outbox.add(_meal('a'));
      await outbox.add(_meal('b'));

      // A new instance reads the same queue from disk, like the next app launch.
      final reopened = Outbox(store, userId: 'user-1');
      final queued = await reopened.all();

      expect(queued.map((write) => write.clientId), <String>['a', 'b']);
      expect(queued.first.createdAt, DateTime(2026, 12, 12, 8));
    });

    test('never mixes two accounts on the same phone', () async {
      await Outbox(store, userId: 'user-1').add(_meal('a'));
      await Outbox(store, userId: 'user-2').add(_meal('b'));

      expect((await Outbox(store, userId: 'user-1').all()).length, 1);
      expect((await Outbox(store, userId: 'user-2').all()).single.clientId, 'b');
    });

    test('emits the queue length on every change', () async {
      final outbox = Outbox(store, userId: 'user-1');
      final seen = <int>[];
      final subscription = outbox.changes.listen(seen.add);

      await outbox.add(_meal('a'));
      await outbox.remove('a');
      await Future<void>.delayed(Duration.zero);
      await subscription.cancel();

      expect(seen, <int>[1, 0]);
      await outbox.dispose();
    });
  });

  group('OutboxRunner', () {
    test('drains everything when the server accepts the writes', () async {
      final outbox = Outbox(store, userId: 'user-1');
      await outbox.add(_meal('a'));
      await outbox.add(_meal('b'));
      final sent = <String>[];

      final result = await OutboxRunner(
        outbox: outbox,
        send: (write) async => sent.add(write.clientId),
      ).flush();

      expect(sent, <String>['a', 'b']);
      expect(result.sent, 2);
      expect(result.remaining, 0);
      expect(result.offline, isFalse);
    });

    test('stops at the first network failure and keeps the order', () async {
      final outbox = Outbox(store, userId: 'user-1');
      await outbox.add(_meal('a'));
      await outbox.add(_meal('b'));
      await outbox.add(_meal('c'));

      var calls = 0;
      final result = await OutboxRunner(
        outbox: outbox,
        send: (write) async {
          calls += 1;
          if (calls == 2) {
            throw const ApiException(
              code: 'network_unavailable',
              message: 'Sem ligação',
            );
          }
        },
      ).flush();

      expect(result.sent, 1);
      expect(result.remaining, 2);
      expect(result.offline, isTrue);
      expect((await outbox.all()).map((write) => write.clientId), <String>['b', 'c']);
    });

    test('drops a write the server will never accept', () async {
      final outbox = Outbox(store, userId: 'user-1');
      await outbox.add(_meal('a'));
      await outbox.add(_meal('b'));

      final result = await OutboxRunner(
        outbox: outbox,
        send: (write) async {
          if (write.clientId == 'a') {
            throw const ApiException(
              code: 'invalid_kcal_range',
              message: 'kcal out of range',
              statusCode: 400,
            );
          }
        },
      ).flush();

      expect(result.dropped, 1);
      expect(result.sent, 1);
      expect(result.remaining, 0);
      expect(result.lastRejection, 'kcal out of range');
    });

    test('keeps the queue when the session expired', () async {
      final outbox = Outbox(store, userId: 'user-1');
      await outbox.add(_meal('a'));

      final result = await OutboxRunner(
        outbox: outbox,
        send: (write) async => throw const ApiException(
          code: 'unauthorized',
          message: 'Session expired',
          statusCode: 401,
        ),
      ).flush();

      expect(result.remaining, 1);
      expect((await outbox.all()).single.attempts, 1);
    });
  });
}
