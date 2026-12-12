import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../design_system/mova_theme.dart';
import '../../../design_system/widgets.dart';
import '../data/diary_api.dart';
import '../data/nutrition_api.dart';

const Map<String, String> _mealLabels = <String, String>{
  'BREAKFAST': 'Pequeno-almoço',
  'LUNCH': 'Almoço',
  'SNACK': 'Lanche',
  'DINNER': 'Jantar',
};

/// What happened to a meal the user just logged: stored now, or waiting for a network.
enum _LogOutcome { saved, queued }

/// Meal type guessed from the clock, so logging does not start with a pointless choice.
String _mealTypeNow() {
  final hour = DateTime.now().hour;
  if (hour < 10) {
    return 'BREAKFAST';
  }
  if (hour < 15) {
    return 'LUNCH';
  }
  if (hour < 18) {
    return 'SNACK';
  }
  return 'DINNER';
}

class NutritionPage extends ConsumerStatefulWidget {
  const NutritionPage({super.key});

  @override
  ConsumerState<NutritionPage> createState() => _NutritionPageState();
}

class _NutritionPageState extends ConsumerState<NutritionPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  Future<List<Food>>? _foods;
  Future<NutritionDay>? _day;

  @override
  void initState() {
    super.initState();
    _search.addListener(_onQueryChanged);
    _searchFoods();
    _loadDay();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.removeListener(_onQueryChanged);
    _search.dispose();
    super.dispose();
  }

  /// Typing is debounced so a slow mobile connection is not hammered with requests.
  void _onQueryChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _searchFoods);
  }

  void _searchFoods() {
    if (!mounted) {
      return;
    }
    setState(() {
      _foods = ref.read(nutritionApiProvider).search(query: _search.text);
    });
  }

  void _loadDay() {
    if (!mounted) {
      return;
    }
    setState(() {
      _day = ref.read(diaryApiProvider).day();
    });
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addWater() async {
    try {
      await ref.read(diaryApiProvider).addWater(250);
      _loadDay();
    } on ApiException catch (error) {
      if (mounted) {
        _notify(error.message);
      }
    }
  }

  Future<void> _removeMeal(MealLog meal) async {
    try {
      await ref.read(diaryApiProvider).deleteMeal(meal.id);
      _loadDay();
    } on ApiException catch (error) {
      if (mounted) {
        _notify(error.message);
      }
    }
  }

  Future<void> _openLogSheet(Food food) async {
    final outcome = await showModalBottomSheet<_LogOutcome>(
      context: context,
      isScrollControlled: true,
      backgroundColor: MovaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => _LogMealSheet(food: food),
    );
    if (outcome != null && mounted) {
      _loadDay();
      _notify(outcome == _LogOutcome.queued
          ? '${food.name} guardado no telefone — enviamos quando houver rede'
          : '${food.name} registado no diário');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nutrição')),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Funge, calulu, muamba…',
                prefixIcon: Icon(Icons.search, size: 20),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: <Widget>[
                _DayCard(
                  day: _day,
                  onAddWater: _addWater,
                  onRemoveMeal: _removeMeal,
                ),
                const SizedBox(height: 22),
                const MovaSectionHeader(title: 'Catálogo'),
                _FoodResults(foods: _foods, onTap: _openLogSheet),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Today at a glance: energy target, macro totals, water and what was already eaten.
class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.day,
    required this.onAddWater,
    required this.onRemoveMeal,
  });

  final Future<NutritionDay>? day;
  final VoidCallback onAddWater;
  final void Function(MealLog meal) onRemoveMeal;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<NutritionDay>(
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
        if (snapshot.hasError || !snapshot.hasData) {
          final message = snapshot.error is ApiException
              ? (snapshot.error! as ApiException).message
              : 'Não foi possível carregar o diário de hoje.';
          return MovaCard(
            child: Row(
              children: <Widget>[
                const Icon(Icons.cloud_off, size: 20, color: MovaColors.textSecondary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    message,
                    style: const TextStyle(
                      fontSize: 13,
                      color: MovaColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        final data = snapshot.data!;
        final target = data.target.kcal;
        final progress =
            target <= 0 ? 0.0 : (data.totals.kcal / target).clamp(0.0, 1.0);

        return MovaCard(
          highlighted: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    data.totals.kcal.round().toString(),
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.4,
                      color: MovaColors.lime,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6, left: 6),
                    child: Text(
                      '/ $target kcal',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: MovaColors.textSecondary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    data.target.strategy == 'MANUAL' ? 'Meta própria' : 'Meta MOVA',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: MovaColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: MovaColors.stroke,
                  valueColor: const AlwaysStoppedAnimation<Color>(MovaColors.lime),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: MovaStat(
                      value: data.totals.proteinG.round().toString(),
                      unit: 'g',
                      label: 'Proteína',
                    ),
                  ),
                  Expanded(
                    child: MovaStat(
                      value: data.totals.carbsG.round().toString(),
                      unit: 'g',
                      label: 'Hidratos',
                    ),
                  ),
                  Expanded(
                    child: MovaStat(
                      value: data.totals.fatG.round().toString(),
                      unit: 'g',
                      label: 'Gordura',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.only(top: 12),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: MovaColors.stroke)),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.water_drop_outlined,
                      size: 18,
                      color: MovaColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${data.waterMl} ml',
                      style: const TextStyle(fontSize: 13.5),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: onAddWater,
                      child: const Text('+ 250 ml'),
                    ),
                  ],
                ),
              ),
              if (data.meals.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                for (final meal in data.meals)
                  Dismissible(
                    key: ValueKey<String>(meal.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: MovaColors.danger.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.delete_outline, color: MovaColors.danger),
                    ),
                    onDismissed: (_) => onRemoveMeal(meal),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  _mealLabels[meal.mealType] ?? meal.mealType,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  meal.summary,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: MovaColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${meal.kcal.round()} kcal',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: MovaColors.textSecondary,
                            ),
                          ),
                          if (meal.id.startsWith('local:')) ...<Widget>[
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.cloud_upload_outlined,
                              size: 14,
                              color: MovaColors.textSecondary,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ] else
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Ainda sem refeições hoje.',
                    style: TextStyle(fontSize: 12.5, color: MovaColors.textSecondary),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _FoodResults extends StatelessWidget {
  const _FoodResults({required this.foods, required this.onTap});

  final Future<List<Food>>? foods;
  final void Function(Food food) onTap;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Food>>(
      future: foods,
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
            title: 'Sem acesso ao catálogo',
            message: snapshot.error is ApiException
                ? (snapshot.error! as ApiException).message
                : 'Verifica a ligação e tenta de novo.',
          );
        }

        final list = snapshot.data ?? const <Food>[];
        if (list.isEmpty) {
          return const MovaEmptyState(
            icon: Icons.restaurant_outlined,
            title: 'Nenhum alimento encontrado',
            message: 'Este alimento ainda não está na base de dados MOVA.',
          );
        }

        return Column(
          children: <Widget>[
            for (var i = 0; i < list.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: 10),
              _FoodTile(food: list[i], onTap: () => onTap(list[i])),
            ],
          ],
        );
      },
    );
  }
}

/// Bottom sheet that turns a catalogue food into a diary entry.
class _LogMealSheet extends ConsumerStatefulWidget {
  const _LogMealSheet({required this.food});

  final Food food;

  @override
  ConsumerState<_LogMealSheet> createState() => _LogMealSheetState();
}

class _LogMealSheetState extends ConsumerState<_LogMealSheet> {
  late final TextEditingController _grams;
  late String _mealType;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final suggested = widget.food.servingGrams ?? 100;
    _grams = TextEditingController(text: suggested.round().toString());
    _mealType = _mealTypeNow();
  }

  @override
  void dispose() {
    _grams.dispose();
    super.dispose();
  }

  double? get _parsedGrams => double.tryParse(_grams.text.replaceAll(',', '.'));

  Future<void> _submit() async {
    final grams = _parsedGrams;
    if (grams == null || grams < 1 || grams > 5000) {
      setState(() => _error = 'Indica uma quantidade entre 1 e 5000 gramas.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final meal = await ref.read(diaryApiProvider).logMeal(
            mealType: _mealType,
            items: <LogMealItem>[
              LogMealItem.food(foodId: widget.food.id, grams: grams),
            ],
          );
      if (mounted) {
        // A `local:` id means the write is in the outbox, not on the server yet.
        Navigator.of(context).pop(
          meal.id.startsWith('local:') ? _LogOutcome.queued : _LogOutcome.saved,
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
    final grams = _parsedGrams;
    final kcal = grams == null ? 0.0 : widget.food.kcalPer100g * grams / 100;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              widget.food.name,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${widget.food.kcalPer100g.round()} kcal / 100 g',
              style: const TextStyle(
                fontSize: 12.5,
                color: MovaColors.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final entry in _mealLabels.entries)
                  MovaPill(
                    label: entry.value,
                    selected: _mealType == entry.key,
                    onTap: () => setState(() => _mealType = entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _grams,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Quantidade (g)',
                suffixText: 'g',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '≈ ${kcal.round()} kcal',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: MovaColors.lime,
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 14),
              MovaErrorBanner(message: _error!),
            ],
            const SizedBox(height: 18),
            MovaPrimaryButton(
              label: 'Registar',
              loading: _saving,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class _FoodTile extends StatelessWidget {
  const _FoodTile({required this.food, required this.onTap});

  final Food food;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final kcalPerServing = food.kcalPerServing;

    return MovaCard(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  food.name,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (food.verified)
                const Icon(Icons.verified, size: 15, color: MovaColors.lime),
              const SizedBox(width: 8),
              const Icon(
                Icons.add_circle_outline,
                size: 18,
                color: MovaColors.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Text(
                '${food.kcalPer100g.round()} kcal / 100 g',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: MovaColors.textSecondary,
                ),
              ),
              if (food.servingLabel != null && kcalPerServing != null) ...<Widget>[
                const Text(
                  '  ·  ',
                  style: TextStyle(color: MovaColors.textSecondary),
                ),
                Text(
                  '${kcalPerServing.round()} kcal / ${food.servingLabel}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: MovaColors.lime,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'P ${food.proteinPer100g.round()} g  ·  '
            'H ${food.carbsPer100g.round()} g  ·  '
            'G ${food.fatPer100g.round()} g',
            style: const TextStyle(
              fontSize: 11.5,
              color: MovaColors.textSecondary,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}
