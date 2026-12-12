import 'dart:convert';

import 'local_store.dart';

/// A response kept from a previous successful read, plus the moment it was stored.
class CacheEntry {
  const CacheEntry({required this.savedAt, required this.payload});

  final DateTime savedAt;
  final Map<String, dynamic> payload;

  /// `false` means usable but possibly outdated: stale data still beats an empty screen.
  bool isFreshAt(DateTime now, Duration ttl) => now.difference(savedAt) < ttl;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'savedAt': savedAt.toUtc().toIso8601String(),
        'payload': payload,
      };

  factory CacheEntry.fromJson(Map<String, dynamic> json) {
    return CacheEntry(
      savedAt: DateTime.parse(json['savedAt'] as String).toLocal(),
      payload: json['payload'] as Map<String, dynamic>? ??
          const <String, dynamic>{},
    );
  }
}

/// Last known server responses, scoped per user so signing out never shows another
/// account's diary to the next person using the phone.
///
/// This is a cache and not a source of truth: entries are written after a successful read
/// and read only when the network is unavailable. `read` keeps a name index per scope so a
/// logout can drop everything without scanning the whole preferences file.
class JsonCache {
  JsonCache(
    this._store, {
    this.ttl = const Duration(hours: 12),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final LocalStore _store;

  /// How long a value is considered fresh. Stale values are still served offline.
  final Duration ttl;

  final DateTime Function() _clock;

  static const String _prefix = 'mova.cache.v1';

  Future<CacheEntry?> read(String? userId, String name) async {
    final raw = await _store.read(_key(userId, name));
    if (raw == null) {
      return null;
    }
    try {
      return CacheEntry.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on FormatException {
      // A half-written value is worthless: drop it instead of crashing the screen.
      await _store.remove(_key(userId, name));
      return null;
    }
  }

  Future<void> write(String? userId, String name, Map<String, dynamic> payload) async {
    final entry = CacheEntry(savedAt: _clock(), payload: payload);
    await _store.write(_key(userId, name), jsonEncode(entry.toJson()));
    await _index(userId, name);
  }

  Future<bool> isFresh(String? userId, String name) async {
    final entry = await read(userId, name);
    return entry != null && entry.isFreshAt(_clock(), ttl);
  }

  /// Drops one entry after the caller changed the data it mirrors.
  Future<void> forget(String? userId, String name) => _store.remove(_key(userId, name));

  /// Drops every cached response of one user (logout, account deletion).
  Future<void> clear(String? userId) async {
    final names = await _names(userId);
    for (final name in names) {
      await _store.remove(_key(userId, name));
    }
    await _store.remove(_indexKey(userId));
  }

  String _key(String? userId, String name) => '$_prefix.${_scope(userId)}.$name';

  String _indexKey(String? userId) => '$_prefix.${_scope(userId)}._names';

  static String _scope(String? userId) => userId == null ? 'anon' : 'u:$userId';

  Future<List<String>> _names(String? userId) async {
    final raw = await _store.read(_indexKey(userId));
    if (raw == null) {
      return const <String>[];
    }
    try {
      return (jsonDecode(raw) as List<dynamic>).cast<String>();
    } on FormatException {
      return const <String>[];
    }
  }

  Future<void> _index(String? userId, String name) async {
    final names = await _names(userId);
    if (names.contains(name)) {
      return;
    }
    await _store.write(_indexKey(userId), jsonEncode(<String>[...names, name]));
  }
}
