import 'dart:async';
import 'dart:convert';

import 'local_store.dart';

/// A write the server has not accepted yet: everything needed to replay it unchanged.
class PendingWrite {
  const PendingWrite({
    required this.clientId,
    required this.method,
    required this.path,
    required this.body,
    required this.createdAt,
    this.attempts = 0,
  });

  /// The same value the request carries as `clientId`, so the server treats a replay as
  /// the original write instead of a second meal or glass of water.
  final String clientId;

  final String method;
  final String path;
  final Map<String, dynamic> body;
  final DateTime createdAt;
  final int attempts;

  PendingWrite retried() => PendingWrite(
        clientId: clientId,
        method: method,
        path: path,
        body: body,
        createdAt: createdAt,
        attempts: attempts + 1,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'clientId': clientId,
        'method': method,
        'path': path,
        'body': body,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'attempts': attempts,
      };

  factory PendingWrite.fromJson(Map<String, dynamic> json) {
    return PendingWrite(
      clientId: json['clientId'] as String,
      method: json['method'] as String? ?? 'POST',
      path: json['path'] as String,
      body: json['body'] as Map<String, dynamic>? ?? const <String, dynamic>{},
      createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      attempts: (json['attempts'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Durable FIFO of the writes made while the phone had no usable network.
///
/// The queue belongs to one user, so a second account on the same handset never sends
/// somebody else's meals. It survives restarts because that is the whole point: a meal
/// logged on the bus must still reach the server when the phone gets signal.
class Outbox {
  Outbox(this._store, {required this.userId});

  final LocalStore _store;

  /// Owner of the queue; `null` only before the first sign-in.
  final String? userId;

  final StreamController<int> _changes = StreamController<int>.broadcast();
  List<PendingWrite>? _cached;

  /// Emits the queue length after every mutation, so the UI can show "N por enviar".
  Stream<int> get changes => _changes.stream;

  String get _key => 'mova.outbox.v1.${userId ?? 'anon'}';

  Future<List<PendingWrite>> all() async {
    final cached = _cached;
    if (cached != null) {
      return List<PendingWrite>.unmodifiable(cached);
    }
    final raw = await _store.read(_key);
    if (raw == null) {
      _cached = <PendingWrite>[];
      return const <PendingWrite>[];
    }
    try {
      final decoded = (jsonDecode(raw) as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(PendingWrite.fromJson)
          .toList();
      _cached = decoded;
      return List<PendingWrite>.unmodifiable(decoded);
    } on FormatException {
      // An unreadable queue cannot be replayed safely: start clean rather than retry forever.
      _cached = <PendingWrite>[];
      return const <PendingWrite>[];
    }
  }

  Future<void> add(PendingWrite write) async {
    await _persist(List<PendingWrite>.unmodifiable(<PendingWrite>[
      ...await all(),
      write,
    ]));
  }

  Future<int> count() async => (await all()).length;

  Future<void> remove(String clientId) async {
    await _persist(
      (await all()).where((write) => write.clientId != clientId).toList(),
    );
  }

  Future<void> bump(String clientId) async {
    final queue = await all();
    final index = queue.indexWhere((write) => write.clientId == clientId);
    if (index == -1) {
      return;
    }
    final updated = queue.toList()..[index] = queue[index].retried();
    await _persist(updated);
  }

  Future<void> clear() async {
    await _persist(<PendingWrite>[]);
  }

  Future<void> dispose() async {
    await _changes.close();
  }

  Future<void> _persist(List<PendingWrite> queue) async {
    _cached = List<PendingWrite>.unmodifiable(queue);
    await _store.write(
      _key,
      jsonEncode(queue.map((write) => write.toJson()).toList(growable: false)),
    );
    if (!_changes.isClosed) {
      _changes.add(queue.length);
    }
  }
}
