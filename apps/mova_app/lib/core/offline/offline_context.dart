import 'json_cache.dart';
import 'outbox.dart';
import 'sync_controller.dart';

/// The offline collaborators a feature API needs, packaged so each API class takes one
/// optional parameter instead of four.
///
/// Every API follows the same contract: reads try the network, then fall back to the last
/// cached response; writes are queued when the network is unreachable and replayed later.
class OfflineContext {
  OfflineContext({
    required this.cache,
    required this.outbox,
    required this.sync,
    required this.userId,
  });

  final JsonCache cache;
  final Outbox outbox;
  final SyncController sync;
  final String? Function() userId;

  Future<CacheEntry?> cached(String name) => cache.read(userId(), name);

  Future<void> remember(String name, Map<String, dynamic> payload) =>
      cache.write(userId(), name, payload);

  Future<void> forget(String name) => cache.forget(userId(), name);

  Future<List<PendingWrite>> pending() => outbox.all();

  /// Stores the write and tells the UI there is something to send.
  Future<PendingWrite> enqueue({
    required String clientId,
    required String path,
    required Map<String, dynamic> body,
    String method = 'POST',
    DateTime? at,
  }) async {
    final write = PendingWrite(
      clientId: clientId,
      method: method,
      path: path,
      body: body,
      createdAt: at ?? DateTime.now(),
    );
    await outbox.add(write);
    sync.reportOffline();
    await sync.refreshPending();
    return write;
  }

  void markOnline() => sync.reportOnline();

  void markOffline() => sync.reportOffline();

  /// A successful read proves the network is back, so drain whatever was queued: this is
  /// what turns "logged offline" into "on the server" without the user doing anything.
  void connectionRestored() => sync.connectionRestored();
}
