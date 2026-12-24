import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_exception.dart';
import '../session/session_controller.dart';
import 'json_cache.dart';
import 'local_store.dart';
import 'offline_context.dart';
import 'outbox.dart';
import 'outbox_runner.dart';
import 'rejections.dart';
import 'sync_controller.dart';

final jsonCacheProvider = Provider<JsonCache>(
  (ref) => JsonCache(ref.watch(localStoreProvider)),
);

/// Queue of the signed-in user. Rebuilt when the account changes, never when the token
/// rotates: a different user must not send somebody else's meals.
final outboxProvider = Provider<Outbox>((ref) {
  final outbox = Outbox(
    ref.watch(localStoreProvider),
    userId: ref.watch(sessionProvider.select((session) => session?.userId)),
  );
  ref.onDispose(() => unawaited(outbox.dispose()));
  return outbox;
});

/// Rejections of the signed-in user, persisted beside the outbox and scoped to
/// the account so another user on the same phone never sees them.
final rejectionStoreProvider = Provider<RejectionStore>((ref) {
  return RejectionStore(
    ref.watch(localStoreProvider),
    userId: ref.watch(sessionProvider.select((session) => session?.userId)),
  );
});

final syncProvider = StateNotifierProvider<SyncController, SyncState>((ref) {
  final outbox = ref.watch(outboxProvider);
  return SyncController(
    OutboxRunner(outbox: outbox, send: _dioSender(ref)),
    outbox,
    rejectionStore: ref.watch(rejectionStoreProvider),
  );
});

final offlineContextProvider = Provider<OfflineContext>((ref) {
  return OfflineContext(
    cache: ref.watch(jsonCacheProvider),
    outbox: ref.watch(outboxProvider),
    sync: ref.watch(syncProvider.notifier),
    // Read at call time: the token rotates every 15 minutes and must not rebuild the APIs.
    userId: () => ref.read(sessionProvider)?.userId,
  );
});

/// Replays a queued write through the authenticated client, so it benefits from the same
/// token refresh as a live call.
PendingWriteSender _dioSender(Ref ref) {
  return (PendingWrite write) async {
    try {
      await ref.read(dioProvider).request<dynamic>(
            write.path,
            data: write.body,
            options: Options(method: write.method),
          );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  };
}
