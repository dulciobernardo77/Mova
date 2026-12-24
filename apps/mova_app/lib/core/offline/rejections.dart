import 'dart:convert';

import '../network/api_exception.dart';
import 'local_store.dart';
import 'outbox.dart';

/// Keys that must never be written to disk. The outbox body is all a correction
/// needs; credentials, tokens and similar secrets are not.
const List<String> _sensitiveHints = <String>[
  'password',
  'passcode',
  'token',
  'secret',
  'authorization',
  'cookie',
  'apikey',
  'api_key',
];

bool _isSensitiveKey(String key) {
  final lower = key.toLowerCase();
  for (final hint in _sensitiveHints) {
    if (lower.contains(hint)) {
      return true;
    }
  }
  return false;
}

/// Returns a copy of [value] with every sensitive key removed at any depth.
dynamic sanitizeValue(dynamic value) {
  if (value is Map) {
    final clean = <String, dynamic>{};
    value.forEach((key, item) {
      final name = key.toString();
      if (_isSensitiveKey(name)) {
        return;
      }
      clean[name] = sanitizeValue(item);
    });
    return clean;
  }
  if (value is List) {
    return value.map<dynamic>(sanitizeValue).toList(growable: false);
  }
  return value;
}

/// A write the server permanently refused (4xx). Kept with the reason returned
/// by the API and the payload needed to fix it, so the user still knows what
/// failed after the app restarts.
class RejectedWrite {
  const RejectedWrite({
    required this.clientId,
    required this.method,
    required this.path,
    required this.body,
    required this.createdAt,
    required this.rejectedAt,
    required this.code,
    required this.message,
    this.statusCode,
  });

  factory RejectedWrite.fromWrite(
    PendingWrite write,
    ApiException error, {
    DateTime? at,
  }) {
    return RejectedWrite(
      clientId: write.clientId,
      method: write.method,
      path: write.path,
      body: Map<String, dynamic>.from(sanitizeValue(write.body) as Map),
      createdAt: write.createdAt,
      rejectedAt: at ?? DateTime.now(),
      code: error.code,
      message: error.message,
      statusCode: error.statusCode,
    );
  }

  final String clientId;
  final String method;
  final String path;

  /// Payload the user can correct; already stripped of sensitive fields.
  final Map<String, dynamic> body;

  final DateTime createdAt;
  final DateTime rejectedAt;

  /// Stable server error code, e.g. `invalid_kcal_range`.
  final String code;

  /// Human-readable reason from the API envelope.
  final String message;

  final int? statusCode;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'clientId': clientId,
        'method': method,
        'path': path,
        // Defense in depth: even a manually built record never persists secrets.
        'body': sanitizeValue(body),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'rejectedAt': rejectedAt.toUtc().toIso8601String(),
        'code': code,
        'message': message,
        if (statusCode != null) 'statusCode': statusCode,
      };

  factory RejectedWrite.fromJson(Map<String, dynamic> json) {
    final rawBody = json['body'];
    return RejectedWrite(
      clientId: json['clientId'] as String,
      method: json['method'] as String? ?? 'POST',
      path: json['path'] as String,
      body: rawBody is Map
          ? Map<String, dynamic>.from(rawBody)
          : const <String, dynamic>{},
      createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      rejectedAt: DateTime.parse(json['rejectedAt'] as String).toLocal(),
      code: json['code'] as String? ?? 'request_failed',
      message: json['message'] as String? ?? 'O pedido falhou.',
      statusCode: (json['statusCode'] as num?)?.toInt(),
    );
  }
}

/// Durable list of rejected writes, scoped to one account like the outbox.
class RejectionStore {
  RejectionStore(this._store, {required this.userId});

  final LocalStore _store;

  /// Owner of the rejections; `null` only before the first sign-in.
  final String? userId;

  String get _key => 'mova.rejections.v1.${userId ?? 'anon'}';

  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (_) {});
    return next;
  }

  Future<List<RejectedWrite>> all() async {
    final raw = await _store.read(_key);
    if (raw == null || raw.isEmpty) {
      return const <RejectedWrite>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const <RejectedWrite>[];
      }
      final items = <RejectedWrite>[];
      for (final item in decoded) {
        if (item is! Map) {
          continue;
        }
        try {
          items.add(RejectedWrite.fromJson(Map<String, dynamic>.from(item)));
        } catch (_) {
          // One unreadable entry must not hide the rest of the list.
        }
      }
      return List<RejectedWrite>.unmodifiable(items);
    } on FormatException {
      return const <RejectedWrite>[];
    }
  }

  /// Adds or replaces the rejection for [write]'s `clientId`.
  Future<void> save(RejectedWrite write) {
    return _serial(() async {
      final items = (await all()).toList();
      final index = items.indexWhere((item) => item.clientId == write.clientId);
      if (index == -1) {
        items.add(write);
      } else {
        items[index] = write;
      }
      await _persist(items);
    });
  }

  Future<void> remove(String clientId) {
    return _serial(() async {
      final items = (await all())
          .where((item) => item.clientId != clientId)
          .toList(growable: false);
      await _persist(items);
    });
  }

  Future<void> clear() {
    return _serial(() => _persist(const <RejectedWrite>[]));
  }

  Future<void> _persist(List<RejectedWrite> items) async {
    await _store.write(
      _key,
      jsonEncode(items.map((item) => item.toJson()).toList(growable: false)),
    );
  }
}
