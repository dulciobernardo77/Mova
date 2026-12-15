import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'session.dart';

/// Persists the session in the platform keystore (Keychain / EncryptedSharedPreferences).
/// The access token is also cached in memory so the HTTP interceptor can read it synchronously.
class SessionStore {
  SessionStore(this._storage);

  static const String _key = 'mova.session.v1';

  final FlutterSecureStorage _storage;
  Session? _cached;

  Session? get current => _cached;

  Future<Session?> restore() async {
    final raw = await _storage.read(key: _key);
    try {
      _cached = Session.decode(raw);
    } catch (_) {
      // A corrupted or outdated payload must not crash startup: drop it and ask to sign in.
      _cached = null;
      await _storage.delete(key: _key);
    }
    return _cached;
  }

  Future<void> save(Session session) async {
    _cached = session;
    await _storage.write(key: _key, value: session.encode());
  }

  Future<void> clear() async {
    _cached = null;
    await _storage.delete(key: _key);
  }
}

/// Overridden in `main()` with a store already restored from disk.
final sessionStoreProvider = Provider<SessionStore>(
  (ref) => throw UnimplementedError('sessionStoreProvider must be overridden'),
);
