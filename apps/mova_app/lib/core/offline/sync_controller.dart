import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'outbox.dart';
import 'outbox_runner.dart';
import 'rejections.dart';

/// What the UI needs to know about the offline layer, in one immutable value.
class SyncState {
  const SyncState({
    this.online = true,
    this.pending = 0,
    this.flushing = false,
    this.lastSyncAt,
    this.lastError,
    this.rejections = const <RejectedWrite>[],
  });

  final bool online;

  /// Writes waiting in the outbox.
  final int pending;

  final bool flushing;

  /// Last moment the queue was emptied; `null` while nothing was ever sent.
  final DateTime? lastSyncAt;

  final String? lastError;

  /// Writes dropped because the server rejected them, with the reason and the
  /// payload needed to fix them. Restored from disk on the next launch.
  final List<RejectedWrite> rejections;

  bool get hasPending => pending > 0;

  /// Writes dropped because the server rejected them; the user must be told, not guess.
  int get rejected => rejections.length;

  /// Why the last rejected write was dropped, straight from the server envelope.
  String? get lastRejection =>
      rejections.isEmpty ? null : rejections.last.message;

  bool get hasRejected => rejected > 0;

  /// The banner is only worth screen space when something is wrong, rejected or waiting.
  bool get needsAttention => !online || hasPending || hasRejected;
}

/// Owns the network story of the app: whether the last call reached the server, how many
/// writes are queued, and when to try again.
///
/// Retries happen on a timer, after a successful read (the cheapest proof that the network
/// is back) and on demand from the banner button. Nothing here touches the UI layer.
class SyncController extends StateNotifier<SyncState> {
  SyncController(
    this._runner,
    this._outbox, {
    RejectionStore? rejectionStore,
    Duration retryInterval = const Duration(seconds: 45),
    DateTime Function()? clock,
  })  : _rejectionStore = rejectionStore,
        _clock = clock ?? DateTime.now,
        super(const SyncState()) {
    unawaited(_restore());
    _timer = Timer.periodic(retryInterval, (_) => unawaited(_retry()));
  }

  final OutboxRunner _runner;
  final Outbox _outbox;
  final RejectionStore? _rejectionStore;
  final DateTime Function() _clock;
  late final Timer _timer;
  DateTime? _lastAttemptAt;

  /// Reads the queue and the rejections left behind by a previous run, then drains
  /// the queue if the user is signed in.
  Future<void> _restore() async {
    final pending = await _outbox.count();
    final rejections = await _rejectionStore?.all() ??
        const <RejectedWrite>[];
    if (!mounted || state.flushing) {
      return;
    }
    state = _copy(pending: pending, rejections: rejections);
    if (pending > 0 && _outbox.userId != null) {
      await _retry();
    }
  }

  Future<void> _retry() async {
    if (!mounted || state.flushing || _outbox.userId == null || state.pending == 0) {
      return;
    }
    // While offline, a failed attempt already costs the full connect timeout: retry on a
    // slower rhythm instead of every timer tick.
    final lastAttempt = _lastAttemptAt;
    final cooldown = state.online ? Duration.zero : const Duration(minutes: 3);
    if (lastAttempt != null && _clock().difference(lastAttempt) < cooldown) {
      return;
    }
    await flush();
  }

  Future<void> refreshPending() async {
    final pending = await _outbox.count();
    if (mounted) {
      state = _copy(pending: pending);
    }
  }

  /// Replays the queue. Never throws: callers are widgets and background timers.
  Future<FlushResult> flush() async {
    if (state.flushing) {
      return FlushResult.idle;
    }
    state = _copy(flushing: true);
    _lastAttemptAt = _clock();
    try {
      final result = await _runner.flush();
      final dropped = result.rejections;
      final store = _rejectionStore;
      if (store != null) {
        for (final rejection in dropped) {
          await store.save(rejection);
        }
      }
      if (mounted) {
        state = SyncState(
          online: !result.offline,
          pending: result.remaining,
          flushing: false,
          lastSyncAt: result.offline ? state.lastSyncAt : _clock(),
          lastError: null,
          rejections: _mergeRejections(state.rejections, dropped),
        );
      }
      return result;
    } catch (_) {
      if (mounted) {
        state = _copy(flushing: false, lastError: 'Não foi possível sincronizar.');
      }
      return FlushResult.idle;
    }
  }

  /// Re-enqueues a rejected write with the same `clientId` (and, optionally, a
  /// corrected payload) so the server replays it idempotently instead of
  /// creating a duplicate.
  Future<void> retryRejection(
    String clientId, {
    Map<String, dynamic>? body,
  }) async {
    final rejected = _findRejection(clientId);
    if (rejected == null) {
      return;
    }

    var corrected = body ?? rejected.body;
    if (rejected.body.containsKey('clientId')) {
      // The server deduplicates on this field: never let an edit change it.
      corrected = <String, dynamic>{
        ...corrected,
        'clientId': rejected.clientId,
      };
    }

    final queued = await _outbox.all();
    if (queued.any((write) => write.clientId == clientId)) {
      await _outbox.remove(clientId);
    }
    await _outbox.add(
      PendingWrite(
        clientId: rejected.clientId,
        method: rejected.method,
        path: rejected.path,
        body: corrected,
        createdAt: rejected.createdAt,
      ),
    );
    await _rejectionStore?.remove(clientId);
    await _dropFromState(clientId);
    if (_outbox.userId != null) {
      await flush();
    }
  }

  /// Throws away a rejected write without resending it.
  Future<void> discardRejection(String clientId) async {
    await _rejectionStore?.remove(clientId);
    await _dropFromState(clientId);
  }

  /// Acknowledges every rejection notice so the banner can disappear.
  void dismissRejection() {
    if (!mounted || !state.hasRejected) {
      return;
    }
    state = _copy(rejections: const <RejectedWrite>[]);
    final store = _rejectionStore;
    if (store != null) {
      unawaited(store.clear());
    }
  }

  RejectedWrite? _findRejection(String clientId) {
    for (final rejection in state.rejections) {
      if (rejection.clientId == clientId) {
        return rejection;
      }
    }
    return null;
  }

  Future<void> _dropFromState(String clientId) async {
    final pending = await _outbox.count();
    if (!mounted) {
      return;
    }
    state = _copy(
      pending: pending,
      rejections: state.rejections
          .where((rejection) => rejection.clientId != clientId)
          .toList(growable: false),
    );
  }

  List<RejectedWrite> _mergeRejections(
    List<RejectedWrite> current,
    List<RejectedWrite> dropped,
  ) {
    if (dropped.isEmpty) {
      return current;
    }
    final merged = current.toList();
    for (final rejection in dropped) {
      final index = merged.indexWhere(
        (item) => item.clientId == rejection.clientId,
      );
      if (index == -1) {
        merged.add(rejection);
      } else {
        merged[index] = rejection;
      }
    }
    return List<RejectedWrite>.unmodifiable(merged);
  }

  void reportOnline() {
    if (!mounted || state.online) {
      return;
    }
    state = _copy(online: true);
  }

  void reportOffline() {
    if (!mounted || !state.online) {
      return;
    }
    state = _copy(online: false);
  }

  /// A successful read proves the connection is back: report it and drain the queue.
  void connectionRestored() {
    reportOnline();
    if (state.pending > 0) {
      unawaited(flush());
    } else {
      unawaited(refreshPending());
    }
  }

  SyncState _copy({
    bool? online,
    int? pending,
    bool? flushing,
    String? lastError,
    List<RejectedWrite>? rejections,
  }) {
    return SyncState(
      online: online ?? state.online,
      pending: pending ?? state.pending,
      flushing: flushing ?? state.flushing,
      lastSyncAt: state.lastSyncAt,
      lastError: lastError ?? state.lastError,
      rejections: rejections ?? state.rejections,
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }
}
