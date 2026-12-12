import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../design_system/mova_theme.dart';
import 'sync_banner.dart';

/// App shell: five branches (Hoje, Treinos, Nutrição, Atividade, Perfil).
///
/// Each branch keeps its own navigation state, so switching tabs does not reset
/// scroll position or in-flight searches.
class HomeShell extends StatelessWidget {
  const HomeShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Offline status sits above every tab, so a queued meal is never invisible.
      body: Column(
        children: <Widget>[
          const SyncBanner(),
          Expanded(child: navigationShell),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: const <Widget>[
          NavigationDestination(
            icon: Icon(Icons.bolt_outlined),
            selectedIcon: Icon(Icons.bolt, color: MovaColors.lime),
            label: 'Hoje',
          ),
          NavigationDestination(
            icon: Icon(Icons.fitness_center_outlined),
            selectedIcon: Icon(Icons.fitness_center, color: MovaColors.lime),
            label: 'Treinos',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_outlined),
            selectedIcon: Icon(Icons.restaurant, color: MovaColors.lime),
            label: 'Nutrição',
          ),
          NavigationDestination(
            icon: Icon(Icons.directions_run_outlined),
            selectedIcon: Icon(Icons.directions_run, color: MovaColors.lime),
            label: 'Atividade',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: MovaColors.lime),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}
