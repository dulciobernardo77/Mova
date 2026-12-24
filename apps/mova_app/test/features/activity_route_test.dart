import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/app/mova_app.dart';
import 'package:mova_app/app/router.dart';
import 'package:mova_app/core/session/session.dart';
import 'package:mova_app/core/session/session_controller.dart';
import 'package:mova_app/core/session/session_store.dart';
import 'package:mova_app/features/activity/presentation/activity_page.dart';
import 'package:mova_app/features/home/presentation/home_page.dart';
import 'package:mova_app/features/profile/data/profile_api.dart';

/// A [SessionStore] backed by memory: the real one needs a platform keystore.
class _MemorySessionStore extends SessionStore {
  _MemorySessionStore() : super(const FlutterSecureStorage());

  @override
  Future<Session?> restore() async => null;

  @override
  Future<void> save(Session session) async {}

  @override
  Future<void> clear() async {}
}

Session _session() {
  return Session(
    userId: 'u-1',
    email: 'atleta@mova.ao',
    accessToken: 'access',
    refreshToken: 'refresh',
    accessTokenExpiresAt: DateTime.utc(2026, 12, 24, 10),
  );
}

Me _me() {
  return Me(
    account: Account(
      id: 'u-1',
      email: 'atleta@mova.ao',
      locale: 'pt-AO',
      region: 'AO',
      createdAt: DateTime.utc(2026, 1, 1),
    ),
    profile: const Profile(displayName: 'Atleta Mova'),
  );
}

Future<ProviderContainer> _pumpApp(
  WidgetTester tester, {
  required bool signedIn,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(
    overrides: <Override>[
      sessionStoreProvider.overrideWithValue(_MemorySessionStore()),
      sessionProvider.overrideWith((ref) {
        // Riverpod owns the notifier and disposes it with the container.
        return SessionController(
          ref.watch(sessionStoreProvider),
          Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8080')),
          initial: signedIn ? _session() : null,
        );
      }),
      meProvider.overrideWith((ref) async => _me()),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const MovaApp()),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('tapping "Sessão livre" on Home opens Activity and back returns',
      (tester) async {
    await _pumpApp(tester, signedIn: true);

    expect(find.byType(HomePage), findsOneWidget);

    await tester.tap(find.text('Sessão livre'));
    await tester.pumpAndSettle();

    expect(find.byType(ActivityPage), findsOneWidget);
    expect(find.text('Atividade'), findsOneWidget);
    expect(find.text('Iniciar sessão'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(find.byType(ActivityPage), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('the direct /app/activity link opens the page for a signed-in user',
      (tester) async {
    final container = await _pumpApp(tester, signedIn: true);

    container.read(routerProvider).go('/app/activity');
    await tester.pumpAndSettle();

    expect(find.byType(ActivityPage), findsOneWidget);

    // A deep link has nothing to pop, so back falls through to Home.
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('an unauthenticated visitor to /app/activity lands on welcome',
      (tester) async {
    final container = await _pumpApp(tester, signedIn: false);

    container.read(routerProvider).go('/app/activity');
    await tester.pumpAndSettle();

    expect(find.byType(ActivityPage), findsNothing);
    expect(find.text('Criar conta'), findsOneWidget);
  });

  testWidgets('losing the session while on Activity redirects to welcome',
      (tester) async {
    final container = await _pumpApp(tester, signedIn: true);

    container.read(routerProvider).go('/app/activity');
    await tester.pumpAndSettle();
    expect(find.byType(ActivityPage), findsOneWidget);

    await container.read(sessionProvider.notifier).forceLogout();
    await tester.pumpAndSettle();

    expect(find.byType(ActivityPage), findsNothing);
    expect(find.text('Criar conta'), findsOneWidget);
  });
}
