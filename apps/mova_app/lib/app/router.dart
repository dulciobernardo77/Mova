import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/session/session.dart';
import '../core/session/session_controller.dart';
import '../design_system/mova_theme.dart';
import '../features/activity/presentation/activity_page.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/auth/presentation/register_page.dart';
import '../features/auth/presentation/welcome_page.dart';
import '../features/home/presentation/home_page.dart';
import '../features/nutrition/presentation/nutrition_page.dart';
import '../features/profile/presentation/profile_page.dart';
import '../features/shell/presentation/home_shell.dart';
import '../features/social/presentation/social_page.dart';
import '../features/training/presentation/training_page.dart';

const Set<String> _authPaths = <String>{'/welcome', '/login', '/register'};

final routerProvider = Provider<GoRouter>((ref) {
  // GoRouter needs a Listenable; the session notifier is the single source of
  // truth for "am I signed in?".
  final sessionListenable = ValueNotifier<Session?>(ref.read(sessionProvider));
  ref.listen<Session?>(
    sessionProvider,
    (_, Session? next) => sessionListenable.value = next,
  );

  final router = GoRouter(
    initialLocation: '/welcome',
    refreshListenable: sessionListenable,
    redirect: (context, state) {
      final signedIn = ref.read(sessionProvider) != null;
      final onAuthScreen = _authPaths.contains(state.matchedLocation);

      if (!signedIn) {
        return onAuthScreen ? null : '/welcome';
      }
      if (onAuthScreen) {
        return '/app/home';
      }
      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomePage(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterPage(),
      ),
      GoRoute(
        path: '/app/activity',
        builder: (context, state) => const ActivityPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            HomeShell(navigationShell: navigationShell),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/app/home',
                builder: (context, state) => const HomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/app/training',
                builder: (context, state) => const TrainingPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/app/nutrition',
                builder: (context, state) => const NutritionPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/app/feed',
                builder: (context, state) => const SocialPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/app/profile',
                builder: (context, state) => const ProfilePage(),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                'Página não encontrada',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                state.uri.toString(),
                style: const TextStyle(color: MovaColors.textSecondary),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => context.go('/app/home'),
                child: const Text('Voltar ao início'),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  ref.onDispose(() {
    router.dispose();
    sessionListenable.dispose();
  });

  return router;
});
