import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../design_system/mova_theme.dart';
import '../../../design_system/widgets.dart';
import '../data/plan_models.dart';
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
  Future<ActivePlan?>? _active;

  @override
  void initState() {
    super.initState();
    _day = ref.read(trainingApiProvider).day();
    _active = ref.read(trainingApiProvider).activePlan();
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

  void _loadActive() {
    setState(() {
      _active = ref.read(trainingApiProvider).activePlan();
    });
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openLogWorkout({PlanDay? plan}) async {
    final outcome = await showModalBottomSheet<_LogOutcome>(
      context: context,
      isScrollControlled: true,
      backgroundColor: MovaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => _LogWorkoutSheet(plan: plan),
    );
    if (outcome == null || !mounted) {
      return;
    }
    _loadDay();
    // Every logged session advances the plan rotation, so the card must ask again.
    _loadActive();
    _notify(outcome == _LogOutcome.queued
        ? 'Treino guardado no telefone — enviamos quando houver rede'
        : 'Treino registado');
  }

  Future<void> _openPlanPicker() async {
    final adopted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: MovaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => const _PlanPickerSheet(),
    );
    if (adopted != true || !mounted) {
      return;
    }
    _loadActive();
    _notify('Plano adoptado. O treino de hoje já está definido.');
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
              _loadActive();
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
                _TodayCard(day: _day, onLog: () => _openLogWorkout()),
                const SizedBox(height: 16),
                _PlanCard(
                  active: _active,
                  onChoose: _openPlanPicker,
                  onStart: (day) => _openLogWorkout(plan: day),
                ),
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
  const _LogWorkoutSheet({this.plan});

  /// Set when the workout starts from a plan day: sets and reps come from the prescription.
  final PlanDay? plan;

  @override
  ConsumerState<_LogWorkoutSheet> createState() => _LogWorkoutSheetState();
}

class _LogWorkoutSheetState extends ConsumerState<_LogWorkoutSheet> {
  final _sets = TextEditingController(text: '3');
  final _reps = TextEditingController(text: '10');
  final _weight = TextEditingController(text: '0');
  final _effort = TextEditingController();
  late final List<TextEditingController> _weights;
  Future<List<Exercise>>? _exercises;
  String? _exerciseId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _weights = List<TextEditingController>.generate(
      widget.plan?.exercises.length ?? 0,
      (_) => TextEditingController(),
    );
    if (widget.plan == null) {
      _exercises = ref.read(trainingApiProvider).search();
    }
  }

  @override
  void dispose() {
    _sets.dispose();
    _reps.dispose();
    _weight.dispose();
    _effort.dispose();
    for (final controller in _weights) {
      controller.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController controller) =>
      int.tryParse(controller.text.trim());

  double? _double(TextEditingController controller) =>
      double.tryParse(controller.text.trim().replaceAll(',', '.'));

  Future<void> _submit() async {
    final effort = _effort.text.trim().isEmpty ? null : _int(_effort);
    if (effort != null && (effort < 1 || effort > 10)) {
      setState(() => _error = 'Esforço entre 1 e 10.');
      return;
    }

    final plan = widget.plan;
    final List<LogSetItem> sets;
    String? planDayId;

    if (plan == null) {
      final exerciseId = _exerciseId;
      final count = _int(_sets);
      final reps = _int(_reps);
      final weight = _double(_weight);

      String? problem;
      if (exerciseId == null) {
        problem = 'Escolhe o exercício que fizeste.';
      } else if (count == null || count < 1 || count > 100) {
        problem = 'Séries entre 1 e 100.';
      } else if (reps == null || reps < 1 || reps > 1000) {
        problem = 'Repetições entre 1 e 1000.';
      } else if (weight == null || weight < 0 || weight > 2000) {
        problem = 'Peso entre 0 e 2000 kg.';
      }

      if (problem != null) {
        setState(() => _error = problem);
        return;
      }

      // The sheet collects one uniform block; per-set weights come later.
      sets = List<LogSetItem>.generate(
        count!,
        (_) => LogSetItem(
          exerciseId: exerciseId!,
          reps: reps!,
          weightKg: weight!,
        ),
        growable: false,
      );
    } else {
      // Plan mode: sets and reps are the prescription, only the load is asked.
      final planned = <LogSetItem>[];
      for (var i = 0; i < plan.exercises.length; i++) {
        final item = plan.exercises[i];
        final raw = _weights[i].text.trim();
        final load = raw.isEmpty ? 0.0 : _double(_weights[i]);
        if (load == null || load < 0 || load > 2000) {
          setState(() => _error = 'Peso entre 0 e 2000 kg.');
          return;
        }
        for (var set = 0; set < item.sets; set++) {
          planned.add(LogSetItem(
            exerciseId: item.exerciseId,
            reps: item.repsMin,
            weightKg: load,
          ));
        }
      }
      if (planned.isEmpty) {
        setState(() => _error = 'Este dia do plano não tem exercícios.');
        return;
      }
      sets = planned;
      planDayId = plan.id;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final logged = await ref.read(trainingApiProvider).logSession(
            sets: sets,
            perceivedEffort: effort,
            planDayId: planDayId,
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
              Text(
                widget.plan == null ? 'Registar treino' : 'Treino do plano',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.plan == null
                    ? 'Fica guardado mesmo sem rede — sincroniza sozinho depois.'
                    : '${widget.plan!.title} · séries e reps do plano; ajusta o peso.',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: MovaColors.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              if (widget.plan != null)
                _PlanLoadFields(plan: widget.plan!, weights: _weights)
              else ...<Widget>[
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
              ],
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

/// The adopted plan and the day the rotation is on, or a quiet invitation to adopt one.
class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.active,
    required this.onChoose,
    required this.onStart,
  });

  final Future<ActivePlan?>? active;
  final VoidCallback onChoose;
  final ValueChanged<PlanDay> onStart;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ActivePlan?>(
      future: active,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox.shrink();
        }

        final data = snapshot.data;
        if (data == null) {
          return MovaCard(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Plano de treino',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Segue um plano e sabe sempre o próximo treino.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: MovaColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: onChoose,
                  child: const Text('Escolher'),
                ),
              ],
            ),
          );
        }

        final plan = data.plan;
        final day = data.today;
        return MovaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text('Plano', style: Theme.of(context).textTheme.titleLarge),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: onChoose,
                    icon: const Icon(Icons.swap_horiz, size: 18),
                    label: const Text('Trocar'),
                  ),
                ],
              ),
              Text(
                plan.title,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                _planSubtitle(plan.level, plan.daysPerWeek, plan.location),
                style: const TextStyle(
                  fontSize: 12.5,
                  color: MovaColors.textSecondary,
                ),
              ),
              if (day != null) ...<Widget>[
                const SizedBox(height: 14),
                Text(
                  'Hoje · ${day.title}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: MovaColors.lime,
                  ),
                ),
                for (final item in day.exercises)
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.check_circle_outline,
                          size: 14,
                          color: MovaColors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item.name ?? 'Exercício',
                            style: const TextStyle(fontSize: 13.5),
                          ),
                        ),
                        Text(
                          item.prescription,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: MovaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                MovaPrimaryButton(
                  label: 'Começar treino',
                  onPressed: () => onStart(day),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Template picker. Adopting needs the network (it clones the plan server-side).
class _PlanPickerSheet extends ConsumerStatefulWidget {
  const _PlanPickerSheet();

  @override
  ConsumerState<_PlanPickerSheet> createState() => _PlanPickerSheetState();
}

class _PlanPickerSheetState extends ConsumerState<_PlanPickerSheet> {
  late Future<List<PlanSummary>> _plans;
  String? _adopting;
  String? _error;

  @override
  void initState() {
    super.initState();
    _plans = ref.read(trainingApiProvider).plans();
  }

  Future<void> _adopt(PlanSummary plan) async {
    setState(() {
      _adopting = plan.id;
      _error = null;
    });
    try {
      await ref.read(trainingApiProvider).adoptPlan(plan.id);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _adopting = null;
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Escolher plano',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'O plano é copiado para a tua conta — o teu progresso fica teu.',
              style: TextStyle(
                fontSize: 12.5,
                color: MovaColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            if (_error != null) ...<Widget>[
              MovaErrorBanner(message: _error!),
              const SizedBox(height: 14),
            ],
            FutureBuilder<List<PlanSummary>>(
              future: _plans,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: CircularProgressIndicator(color: MovaColors.lime),
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return MovaEmptyState(
                    icon: Icons.cloud_off,
                    title: 'Sem planos',
                    message: snapshot.error is ApiException
                        ? (snapshot.error! as ApiException).message
                        : 'Verifica a ligação e tenta de novo.',
                  );
                }

                final list = snapshot.data ?? const <PlanSummary>[];
                if (list.isEmpty) {
                  return const MovaEmptyState(
                    icon: Icons.map_outlined,
                    title: 'Ainda sem planos',
                    message: 'Novos planos MOVA aparecem aqui.',
                  );
                }

                return ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.55,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: list.length,
                    separatorBuilder: (_, index) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final plan = list[index];
                      return MovaCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              plan.title,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _planSubtitle(
                                plan.level,
                                plan.daysPerWeek,
                                plan.location,
                              ),
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: MovaColors.textSecondary,
                              ),
                            ),
                            if (plan.days.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 5),
                              Text(
                                plan.days.join(' · '),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: MovaColors.textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            MovaPrimaryButton(
                              label: 'Adoptar',
                              loading: _adopting == plan.id,
                              onPressed: _adopting == null
                                  ? () => _adopt(plan)
                                  : null,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Plan mode of the log sheet: sets and reps are fixed, only the load is asked.
class _PlanLoadFields extends StatelessWidget {
  const _PlanLoadFields({required this.plan, required this.weights});

  final PlanDay plan;
  final List<TextEditingController> weights;

  @override
  Widget build(BuildContext context) {
    if (plan.exercises.isEmpty) {
      return const Text(
        'Este dia do plano não tem exercícios.',
        style: TextStyle(fontSize: 13, color: MovaColors.textSecondary),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (var i = 0; i < plan.exercises.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      plan.exercises[i].name ?? 'Exercício',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      plan.exercises[i].prescription,
                      style: const TextStyle(
                        fontSize: 12,
                        color: MovaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 96,
                child: TextField(
                  controller: weights[i],
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(hintText: 'kg'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

String _planSubtitle(String level, int daysPerWeek, String location) {
  return <String>[
    if (level.isNotEmpty) _levelLabel(level),
    if (daysPerWeek > 0) '$daysPerWeek dias por semana',
    if (location.isNotEmpty) _locationLabel(location),
  ].join(' · ');
}

String _levelLabel(String level) {
  const labels = <String, String>{
    'BEGINNER': 'Iniciante',
    'INTERMEDIATE': 'Intermédio',
    'ADVANCED': 'Avançado',
  };
  return labels[level] ?? level;
}

String _locationLabel(String location) {
  const labels = <String, String>{
    'HOME': 'Em casa',
    'GYM': 'No ginásio',
    'OUTDOOR': 'Ao ar livre',
  };
  return labels[location] ?? location;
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
