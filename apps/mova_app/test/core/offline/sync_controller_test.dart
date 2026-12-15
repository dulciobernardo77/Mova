import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/core/network/api_exception.dart';
import 'package:mova_app/core/offline/local_store.dart';
import 'package:mova_app/core/offline/outbox.dart';
import 'package:mova_app/core/offline/outbox_runner.dart';
import 'package:mova_app/core/offline/sync_controller.dart';

PendingWrite _meal(String clientId) {
  return PendingWrite(
    clientId: clientId,
    method: 'POST',
    path: '/api/v1/nutrition/meals',
    body: <String, dynamic>{'clientId': clientId},
    createdAt: DateTime(2026, 12, 15, 8),
  );
}

void main() {
  test('a rejected queued write is surfaced to the user until dismissed',
      () async {
    final outbox = Outbox(MemoryStore(), userId: 'user-1');
    await outbox.add(_meal('a'));
    final sync = SyncController(
      OutboxRunner(
        outbox: outbox,
        send: (_) async => throw const ApiException(
          code: 'invalid_kcal_range',
          message: 'kcal out of range',
          statusCode: 400,
        ),
      ),
      outbox,
    );
    addTearDown(sync.dispose);

    final result = await sync.flush();

    expect(result.dropped, 1);
    expect(sync.state.pending, 0);
    expect(sync.state.rejected, 1);
    expect(sync.state.lastRejection, 'kcal out of range');
    expect(sync.state.hasRejected, isTrue);
    expect(sync.state.needsAttention, isTrue);

    sync.dismissRejection();

    expect(sync.state.rejected, 0);
    expect(sync.state.lastRejection, isNull);
    expect(sync.state.needsAttention, isFalse);
  });

  test('an offline flush keeps the queue and does not report a rejection',
      () async {
    final outbox = Outbox(MemoryStore(), userId: 'user-1');
    await outbox.add(_meal('a'));
    final sync = SyncController(
      OutboxRunner(
        outbox: outbox,
        send: (_) async => throw const ApiException(
          code: 'network_unavailable',
          message: 'Sem ligação',
        ),
      ),
      outbox,
    );
    addTearDown(sync.dispose);

    await sync.flush();

    expect(sync.state.online, isFalse);
    expect(sync.state.pending, 1);
    expect(sync.state.rejected, 0);
    expect(await outbox.count(), 1);
  });
}
