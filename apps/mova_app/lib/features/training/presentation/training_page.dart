import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../design_system/mova_theme.dart';
import '../../../design_system/widgets.dart';
import '../data/training_api.dart';

class TrainingPage extends ConsumerStatefulWidget {
  const TrainingPage({super.key});

  @override
  ConsumerState<TrainingPage> createState() => _TrainingPageState();
}

class _TrainingPageState extends ConsumerState<TrainingPage> {
  static const Map<String, String> _filters = <String, String>{
    'Todos': '',
    'Pernas': 'LEGS',
    'Peito': 'CHEST',
    'Costas': 'BACK',
    'Core': 'CORE',
    'Cardio': 'CARDIO',
  };

  final _search = TextEditingController();
  String _muscleGroup = '';
  Future<List<Exercise>>? _exercises;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _load() {
    setState(() {
      _exercises = ref.read(trainingApiProvider).search(
            query: _search.text,
            muscleGroup: _muscleGroup,
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Treinos'),
        actions: <Widget>[
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 20),
            tooltip: 'Actualizar',
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(),
              decoration: const InputDecoration(
                hintText: 'Procurar exercício',
                prefixIcon: Icon(Icons.search, size: 20),
              ),
            ),
          ),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: _filters.length,
              separatorBuilder: (_, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final entry = _filters.entries.elementAt(index);
                return MovaPill(
                  label: entry.key,
                  selected: _muscleGroup == entry.value,
                  onTap: () {
                    _muscleGroup = entry.value;
                    _load();
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: FutureBuilder<List<Exercise>>(
              future: _exercises,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: MovaColors.lime),
                  );
                }
                if (snapshot.hasError) {
                  return MovaEmptyState(
                    icon: Icons.cloud_off,
                    title: 'Não foi possível carregar',
                    message: snapshot.error is ApiException
                        ? (snapshot.error! as ApiException).message
                        : 'Verifica a ligação e tenta de novo.',
                  );
                }

                final exercises = snapshot.data ?? const <Exercise>[];
                if (exercises.isEmpty) {
                  return const MovaEmptyState(
                    title: 'Nada encontrado',
                    message: 'Tenta outro nome ou remove o filtro de grupo muscular.',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  itemCount: exercises.length,
                  separatorBuilder: (_, index) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final exercise = exercises[index];
                    return MovaCard(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: <Widget>[
                          Container(
                            height: 46,
                            width: 46,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: MovaColors.lime.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.fitness_center,
                              size: 20,
                              color: MovaColors.lime,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  exercise.name,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${_muscleLabel(exercise.muscleGroup)} · '
                                  '${exercise.equipment == 'NONE' ? 'Sem equipamento' : exercise.equipment}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: MovaColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            exercise.difficulty.substring(0, 1),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: MovaColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _muscleLabel(String group) {
    const labels = <String, String>{
      'LEGS': 'Pernas',
      'CHEST': 'Peito',
      'BACK': 'Costas',
      'SHOULDERS': 'Ombros',
      'ARMS': 'Braços',
      'CORE': 'Core',
      'FULL_BODY': 'Corpo inteiro',
      'CARDIO': 'Cardio',
    };
    return labels[group] ?? group;
  }
}
