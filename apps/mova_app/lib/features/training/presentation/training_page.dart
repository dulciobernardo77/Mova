import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../design_system/mova_theme.dart';
import '../../../design_system/widgets.dart';
import '../data/session_models.dart';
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
  Future<SessionDay>? _day;

  @override
  void initState() {
    super.initState();
    _day = ref.read(trainingApiProvider).day();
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

  void _loadDay() {
    setState(() {
      _day = ref.read(trainingApiProvider).day();
    });
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openLogWorkout() async {
    final outcome = await showModalBottomSheet<_LogOutcome>(
      context: context,
      isScrollControlled: true,
      backgroundColor: MovaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => const _LogWorkoutSheet(),
    );
    if (outcome == null || !mounted) {
      return;
    }
    _loadDay();
    _notify(outcome == _LogOutcome.queued
        ? 'Treino guardado no telefone — enviamos quando houver rede'
        : 'Treino registado');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Treinos'),
        actions: <Widget>[
          IconButton(
            onPressed: () {
              _loadDay();
              _load();
            },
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
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: <Widget>[
                _TodayCard(day: _day, onLog: _openLogWorkout),
                const SizedBox(height: 22),
                const MovaSectionHeader(title: 'Catálogo'),
                _ExerciseResults(exercises: _exercises),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Today at a glance: the sessions already on the server plus the ones still in the outbox.
class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.day, required this.onLog});

  final Future<SessionDay>? day;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<SessionDay>(
      future: day,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const MovaCard(
            child: SizedBox(
              height: 72,
              child: Center(
                child: SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: MovaColors.lime,
                  ),
                ),
              ),
            ),
          );
        }

        final data = snapshot.data;
        final failed = snapshot.hasError;

        return MovaCard(
          highlighted: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text('Hoje', style: Theme.of(context).textTheme.titleLarge),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: onLog,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Registar treino'),
                  ),
                ],
              ),
              if (failed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    snapshot.error is ApiException
                        ? (snapshot.error! as ApiException).message
                        : 'Não foi possível carregar os treinos de hoje.',
                    style: const TextStyle(
                      fontSize: 13,
                      color: MovaColors.textSecondary,
                    ),
                  ),
                )
              else if (data == null || !data.hasAny)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    'Ainda sem treino registado hoje.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: MovaColors.textSecondary,
                    ),
                  ),
                )
              else ...<Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: MovaStat(
                        value: data.sessions.toString(),
                        label: data.sessions == 1 ? 'Treino' : 'Treinos',
                        accent: true,
                      ),
                    ),
                    Expanded(
                      child: MovaStat(
                        value: data.sets.toString(),
                        label: 'Séries',
                      ),
                    ),
                    Expanded(
                      child: MovaStat(
                        value: _kg(data.volumeKg),
                        unit: 'kg',
                        label: 'Volume',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final session in data.items) _SessionRow(session: session),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session});

  final WorkoutSessionLog session;

  @override
  Widget build(BuildContext context) {
    final count = session.setCount;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.fitness_center,
            size: 16,
            color: MovaColors.textSecondary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _time(session.startedAt),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$count ${count == 1 ? 'série' : 'séries'} · '
                  '${session.totalReps} reps · ${_kg(session.volumeKg)} kg',
                  style: const TextStyle(
                    fontSize: 12,
                    color: MovaColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (session.isLocal) ...<Widget>[
            const Icon(
              Icons.cloud_upload_outlined,
              size: 14,
              color: MovaColors.textSecondary,
            ),
            const SizedBox(width: 6),
            const Text(
              'por sincronizar',
              style: TextStyle(fontSize: 11, color: MovaColors.textSecondary),
            ),
          ] else if (session.perceivedEffort != null)
            Text(
              'RPE ${session.perceivedEffort}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: MovaColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }
}

class _ExerciseResults extends StatelessWidget {
  const _ExerciseResults({required this.exercises});

  final Future<List<Exercise>>? exercises;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Exercise>>(
      future: exercises,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: CircularProgressIndicator(color: MovaColors.lime),
            ),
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

        final list = snapshot.data ?? const <Exercise>[];
        if (list.isEmpty) {
          return const MovaEmptyState(
            title: 'Nada encontrado',
            message: 'Tenta outro nome ou remove o filtro de grupo muscular.',
          );
        }

        return Column(
          children: <Widget>[
            for (var i = 0; i < list.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: 10),
              MovaCard(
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
                            list[i].name,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${_muscleLabel(list[i].muscleGroup)} · '
                            '${list[i].equipment == 'NONE' ? 'Sem equipamento' : list[i].equipment}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: MovaColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      list[i].difficulty.substring(0, 1),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: MovaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

enum _LogOutcome { saved, queued }

/// Bottom sheet that turns a performed exercise into a logged session.
class _LogWorkoutSheet extends ConsumerStatefulWidget {
  const _LogWorkoutSheet();

  @override
  ConsumerState<_LogWorkoutSheet> createState() => _LogWorkoutSheetState();
}

class _LogWorkoutSheetState extends ConsumerState<_LogWorkoutSheet> {
  final _sets = TextEditingController(text: '3');
  final _reps = TextEditingController(text: '10');
  final _weight = TextEditingController(text: '0');
  final _effort = TextEditingController();
  Future<List<Exercise>>? _exercises;
  String? _exerciseId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _exercises = ref.read(trainingApiProvider).search();
  }

  @override
  void dispose() {
    _sets.dispose();
    _reps.dispose();
    _weight.dispose();
    _effort.dispose();
    super.dispose();
  }

  int? _int(TextEditingController controller) =>
      int.tryParse(controller.text.trim());

  double? _double(TextEditingController controller) =>
      double.tryParse(controller.text.trim().replaceAll(',', '.'));

  Future<void> _submit() async {
    final exerciseId = _exerciseId;
    final sets = _int(_sets);
    final reps = _int(_reps);
    final weight = _double(_weight);
    final effort = _effort.text.trim().isEmpty ? null : _int(_effort);

    String? problem;
    if (exerciseId == null) {
      problem = 'Escolhe o exercício que fizeste.';
    } else if (sets == null || sets < 1 || sets > 100) {
      problem = 'Séries entre 1 e 100.';
    } else if (reps == null || reps < 1 || reps > 1000) {
      problem = 'Repetições entre 1 e 1000.';
    } else if (weight == null || weight < 0 || weight > 2000) {
      problem = 'Peso entre 0 e 2000 kg.';
    } else if (effort != null && (effort < 1 || effort > 10)) {
      problem = 'Esforço entre 1 e 10.';
    }

    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final logged = await ref.read(trainingApiProvider).logSession(
            // The sheet collects one uniform block; per-set weights come later.
            sets: List<LogSetItem>.generate(
              sets!,
              (_) => LogSetItem(
                exerciseId: exerciseId!,
                reps: reps!,
                weightKg: weight!,
              ),
              growable: false,
            ),
            perceivedEffort: effort,
          );
      if (mounted) {
        Navigator.of(context).pop(
          logged.isLocal ? _LogOutcome.queued : _LogOutcome.saved,
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Registar treino',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Fica guardado mesmo sem rede — sincroniza sozinho depois.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: MovaColors.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              FutureBuilder<List<Exercise>>(
                future: _exercises,
                builder: (context, snapshot) {
                  final list = snapshot.data ?? const <Exercise>[];
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Center(
                        child: SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: MovaColors.lime,
                          ),
                        ),
                      ),
                    );
                  }
                  if (list.isEmpty) {
                    return const Text(
                      'Sem catálogo no telefone — abre o catálogo quando houver rede.',
                      style: TextStyle(
                        fontSize: 13,
                        color: MovaColors.textSecondary,
                      ),
                    );
                  }
                  return InputDecorator(
                    decoration: const InputDecoration(labelText: 'Exercício'),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _exerciseId,
                        isExpanded: true,
                        hint: const Text('Escolher'),
                        items: <DropdownMenuItem<String>>[
                          for (final exercise in list)
                            DropdownMenuItem<String>(
                              value: exercise.id,
                              child: Text(
                                exercise.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) =>
                            setState(() => _exerciseId = value),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _sets,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Séries'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _reps,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Reps / série',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _weight,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Peso',
                        suffixText: 'kg',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _effort,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Esforço (opcional)',
                  hintText: '1 a 10',
                ),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 14),
                MovaErrorBanner(message: _error!),
              ],
              const SizedBox(height: 18),
              MovaPrimaryButton(
                label: 'Guardar treino',
                loading: _saving,
                onPressed: _saving ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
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

String _time(DateTime moment) =>
    '${moment.hour.toString().padLeft(2, '0')}:'
    '${moment.minute.toString().padLeft(2, '0')}';

/// Volume reads better without a fake decimal: 1320 kg, not 1320.0 kg.
String _kg(double value) {
  final rounded = round1(value);
  return rounded == rounded.roundToDouble()
      ? rounded.round().toString()
      : rounded.toStringAsFixed(1);
}
