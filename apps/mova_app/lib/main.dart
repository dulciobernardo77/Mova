import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app/mova_app.dart';
import 'core/network/api_client.dart';
import 'core/session/session_controller.dart';
import 'core/session/session_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // v10 dropped the EncryptedSharedPreferences opt-in: the cipher storage is
  // the only backend now, so only the iOS accessibility policy is configured.
  const storage = FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );
  final store = SessionStore(storage);
  final restored = await store.restore();

  runApp(
    ProviderScope(
      overrides: <Override>[
        sessionStoreProvider.overrideWithValue(store),
        sessionProvider.overrideWith(
          (ref) => SessionController(
            store,
            ref.watch(bareDioProvider),
            initial: restored,
          ),
        ),
      ],
      child: const MovaApp(),
    ),
  );
}
