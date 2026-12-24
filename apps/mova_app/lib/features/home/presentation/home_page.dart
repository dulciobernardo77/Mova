import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../design_system/mova_theme.dart';
import '../../../design_system/widgets.dart';
import '../../profile/data/profile_api.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  static const List<String> _weekdays = <String>[
    'segunda-feira',
    'terça-feira',
    'quarta-feira',
    'quinta-feira',
    'sexta-feira',
    'sábado',
    'domingo',
  ];

  static const List<String> _months = <String>[
    'janeiro',
    'fevereiro',
    'março',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hoje'),
        actions: <Widget>[
          IconButton(
            onPressed: () => ref.invalidate(meProvider),
            icon: const Icon(Icons.refresh, size: 20),
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: RefreshIndicator(
        color: MovaColors.lime,
        backgroundColor: MovaColors.surface,
        onRefresh: () async => ref.invalidate(meProvider),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: <Widget>[
            Text(
              _greeting(),
              style: const TextStyle(fontSize: 12.5, color: MovaColors.textSecondary),
            ),
            const SizedBox(height: 6),
            Text(
              me.when(
                data: (data) => _displayName(data),
                loading: () => 'Atleta MOVA',
                error: (_, stack) => 'Atleta MOVA',
              ),
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    height: 1.1,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              _today(),
              style: const TextStyle(fontSize: 13, color: MovaColors.textSecondary),
            ),
            const SizedBox(height: 22),
            _AiCard(onTap: () => context.go('/app/nutrition')),
            const SizedBox(height: 22),
            const MovaSectionHeader(title: 'Hoje'),
            const MovaCard(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  MovaStat(value: '—', label: 'kcal', accent: true),
                  MovaStat(value: '—', label: 'min treino'),
                  MovaStat(value: '—', label: 'dias seguidos'),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Os números preenchem-se assim que registares refeições e sessões.',
              style: TextStyle(fontSize: 11.5, color: MovaColors.textSecondary),
            ),
            const SizedBox(height: 22),
            const MovaSectionHeader(title: 'Atalhos'),
            _ActionTile(
              icon: Icons.fitness_center,
              title: 'Começar treino',
              subtitle: 'Plano guiado para casa ou ginásio',
              onTap: () => context.go('/app/training'),
            ),
            const SizedBox(height: 10),
            _ActionTile(
              icon: Icons.restaurant,
              title: 'Registar refeição',
              subtitle: 'Funge, calulu, muamba — com porções reais',
              onTap: () => context.go('/app/nutrition'),
            ),
            const SizedBox(height: 10),
            _ActionTile(
              icon: Icons.directions_run,
              title: 'Sessão livre',
              subtitle: 'Cronómetro e calorias estimadas',
              onTap: () => context.push('/app/activity'),
            ),
          ],
        ),
      ),
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) {
      return 'Bom dia,';
    }
    if (hour < 19) {
      return 'Boa tarde,';
    }
    return 'Boa noite,';
  }

  String _displayName(Me me) {
    final name = me.profile.displayName;
    if (name != null && name.trim().isNotEmpty) {
      return name.trim();
    }
    return me.account.email.split('@').first;
  }

  String _today() {
    final now = DateTime.now();
    return '${_weekdays[now.weekday - 1]}, ${now.day} de ${_months[now.month - 1]}';
  }
}

class _AiCard extends StatelessWidget {
  const _AiCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MovaCard(
      highlighted: true,
      onTap: onTap,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                height: 42,
                width: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: MovaColors.lime,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.auto_awesome,
                  size: 20,
                  color: MovaColors.ink,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'MOVA AI',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
              const MovaPill(label: 'Beta'),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Fotografa o teu prato',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.15),
          ),
          const SizedBox(height: 6),
          const Text(
            'A IA reconhece comida angolana — funge, calulu, muamba, kizaca — e estima '
            'as porções com margem de erro. Tu confirmas antes de guardar.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: MovaColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MovaCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: <Widget>[
          Container(
            height: 42,
            width: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: MovaColors.lime.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 19, color: MovaColors.lime),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: MovaColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right,
            size: 20,
            color: MovaColors.textSecondary,
          ),
        ],
      ),
    );
  }
}
