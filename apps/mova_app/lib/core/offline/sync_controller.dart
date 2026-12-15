import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'outbox.dart';
import 'outbox_runner.dart';

/// What the UI needs to know about the offline layer, in one immutable value.
class SyncState {
  const SyncState({
    this.online = true,
    this.pending = 0,
    this.flushing = false,
    this.lastSyncAt,
    this.lastError,
    this.rejected = 0,
    this.lastRejection,
  });

  final bool online;

  /// Writes waiting in the outbox.
  final int pending;

  final bool flushing;

  /// Last moment the queue was emptied; `null` while nothing was ever sent.
  final DateTime? lastSyncAt;

  final String? lastError;

  /// Writes dropped because the server rejected them; the user must be told, not guess.
  final int rejected;

  /// Why the last rejected write was dropped, straight from the server envelope.
  final String? lastRejection;

  bool get hasPending => pending > 0;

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
    Duration retryInterval = const Duration(seconds: 45),
    DateTime Function()? clock,
  })  : _clock = clock ?? DateTime.now,
        super(const SyncState()) {
    unawaited(_restore());
    _timer = Timer.periodic(retryInterval, (_) => unawaited(_retry()));
  }

  final OutboxRunner _runner;
  final Outbox _outbox;
  final DateTime Function() _clock;
  late final Timer _timer;
  DateTime? _lastAttemptAt;

  /// Reads the queue left behind by a previous run, then drains it if the user is signed in.
  Future<void> _restore() async {
    final pending = await _outbox.count();
    if (!mounted) {
      return;
    }
    state = _copy(pending: pending);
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
      if (mounted) {
        state = SyncState(
          online: !result.offline,
          pending: result.remaining,
          flushing: false,
          lastSyncAt: result.offline ? state.lastSyncAt : _clock(),
          lastError: null,
          rejected: state.rejected + result.dropped,
          lastRejection:
              result.dropped > 0 ? result.lastRejection : state.lastRejection,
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

  /// Acknowledges the rejection notice so the banner can disappear.
  void dismissRejection() {
    if (!mounted || !state.hasRejected) {
      return;
    }
    state = SyncState(
      online: state.online,
      pending: state.pending,
      flushing: state.flushing,
      lastSyncAt: state.lastSyncAt,
      lastError: state.lastError,
    );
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
  }) {
    return SyncState(
      online: online ?? state.online,
      pending: pending ?? state.pending,
      flushing: flushing ?? state.flushing,
      lastSyncAt: state.lastSyncAt,
      lastError: lastError ?? state.lastError,
      rejected: state.rejected,
      lastRejection: state.lastRejection,
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }
}
