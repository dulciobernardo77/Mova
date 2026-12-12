import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small durable key-value surface used by the offline layer.
///
/// Deliberately narrow: the cached payloads are small JSON documents, never secrets, so a
/// preferences file is enough. Keeping it behind an interface leaves room to move to a
/// database later without touching the callers, and keeps the logic testable without a
/// platform channel.
abstract class LocalStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> remove(String key);
}

/// `SharedPreferences` backend, opened once in `main()`.
class PreferencesStore implements LocalStore {
  PreferencesStore(this._preferences);

  final SharedPreferences _preferences;

  @override
  Future<String?> read(String key) async => _preferences.getString(key);

  @override
  Future<void> write(String key, String value) async {
    await _preferences.setString(key, value);
  }

  @override
  Future<void> remove(String key) async {
    await _preferences.remove(key);
  }
}

/// Volatile store: the default outside `main()`, so widgets and tests never reach the
/// platform by accident.
class MemoryStore implements LocalStore {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _values.remove(key);
  }
}

/// Overridden in `main()` with a store already opened from disk.
final localStoreProvider = Provider<LocalStore>((ref) => MemoryStore());
