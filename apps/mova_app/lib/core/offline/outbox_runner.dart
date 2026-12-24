import '../network/api_exception.dart';
import 'outbox.dart';
import 'rejections.dart';

/// Sends one queued write; throws [ApiException] when the server rejects it.
typedef PendingWriteSender = Future<void> Function(PendingWrite write);

/// What one flush pass achieved.
class FlushResult {
  const FlushResult({
    required this.sent,
    required this.dropped,
    required this.remaining,
    required this.offline,
    this.lastRejection,
    this.rejections = const <RejectedWrite>[],
  });

  static const FlushResult idle =
      FlushResult(sent: 0, dropped: 0, remaining: 0, offline: false);

  final int sent;

  /// Writes the server will never accept (validation, already-deleted target).
  final int dropped;

  /// Message of the last rejected write, so the UI can tell the user why it was dropped.
  final String? lastRejection;

  /// Full rejection records (reason, payload, timestamp) for the writes dropped in
  /// this pass, so they can be persisted and shown after a restart.
  final List<RejectedWrite> rejections;

  final int remaining;

  /// Stopped because the network failed again, so the queue is intact.
  final bool offline;
}

/// Replays the outbox oldest first.
///
/// Two rules make this safe:
///  * the loop stops at the first failure worth retrying, so the order is preserved;
///  * every queued write carries the `clientId` of the original request, so a replay the
///    server already stored comes back as the same row instead of a duplicate.
class OutboxRunner {
  OutboxRunner({
    required this.outbox,
    required this.send,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Outbox outbox;
  final PendingWriteSender send;
  final DateTime Function() _clock;

  Future<FlushResult> flush() async {
    var sent = 0;
    var dropped = 0;
    String? lastRejection;
    final rejections = <RejectedWrite>[];

    for (final write in await outbox.all()) {
      try {
        await send(write);
        await outbox.remove(write.clientId);
        sent += 1;
      } on ApiException catch (error) {
        if (error.isOffline) {
          return FlushResult(
            sent: sent,
            dropped: dropped,
            remaining: await outbox.count(),
            offline: true,
            lastRejection: lastRejection,
            rejections: List<RejectedWrite>.unmodifiable(rejections),
          );
        }
        if (_isPermanent(error)) {
          final rejection = RejectedWrite.fromWrite(
            write,
            error,
            at: _clock(),
          );
          await outbox.remove(write.clientId);
          rejections.add(rejection);
          dropped += 1;
          lastRejection = error.message;
          continue;
        }
        // Session expired or the server is unhealthy: keep everything and try later.
        await outbox.bump(write.clientId);
        return FlushResult(
          sent: sent,
          dropped: dropped,
          remaining: await outbox.count(),
          offline: false,
          lastRejection: lastRejection,
          rejections: List<RejectedWrite>.unmodifiable(rejections),
        );
      }
    }

    return FlushResult(
      sent: sent,
      dropped: dropped,
      remaining: await outbox.count(),
      offline: false,
      lastRejection: lastRejection,
      rejections: List<RejectedWrite>.unmodifiable(rejections),
    );
  }

  /// 4xx that will not become acceptable by retrying. 401 (session) and 408/429 (retry
  /// later) are excluded on purpose.
  bool _isPermanent(ApiException error) {
    final status = error.statusCode;
    if (status == null) {
      return false;
    }
    return status >= 400 &&
        status < 500 &&
        status != 401 &&
        status != 408 &&
        status != 429;
  }
}
