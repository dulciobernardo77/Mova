import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/core/offline/outbox.dart';
import 'package:mova_app/features/nutrition/data/diary_api.dart';
import 'package:mova_app/features/nutrition/data/nutrition_api.dart';
import 'package:mova_app/features/nutrition/data/pending_overlay.dart';

const Food _muamba = Food(
  id: 'food-1',
  name: 'Muamba de galinha',
  category: 'STEW',
  kcalPer100g: 178,
  proteinPer100g: 13,
  carbsPer100g: 6,
  fatPer100g: 12,
  verified: true,
);

NutritionDay _emptyDay(DateTime date) {
  return NutritionDay(
    date: date,
    totals: MacroTotals.zero,
    target: const NutritionTarget(
      strategy: 'DEFAULT',
      kcal: 2000,
      proteinG: 120,
      carbsG: 220,
      fatG: 65,
    ),
    waterMl: 0,
    meals: const <MealLog>[],
  );
}

PendingWrite _mealWrite(
  String clientId,
  DateTime loggedAt, {
  String? foodId,
  String? label,
  double? kcal,
  double grams = 350,
}) {
  return PendingWrite(
    clientId: clientId,
    method: 'POST',
    path: DiaryApi.mealsPath,
    body: <String, dynamic>{
      'clientId': clientId,
      'mealType': 'LUNCH',
      'loggedAt': loggedAt.toUtc().toIso8601String(),
      'items': <Map<String, dynamic>>[
        <String, dynamic>{
          if (foodId != null) 'foodId': foodId,
          if (label != null) 'label': label,
          'grams': grams,
          if (kcal != null) 'kcal': kcal,
        },
      ],
    },
    createdAt: loggedAt,
  );
}

void main() {
  final day = DateTime(2026, 12, 12);

  test('a queued meal resolves its catalogue food and adds energy and macros', () {
    final merged = withPendingWrites(
      day: _emptyDay(day),
      pending: <PendingWrite>[
        _mealWrite('c1', DateTime(2026, 12, 12, 12), foodId: 'food-1'),
      ],
      foodOf: (id) => id == 'food-1' ? _muamba : null,
    );

    expect(merged.meals, hasLength(1));
    expect(merged.meals.single.id, 'local:c1');
    expect(merged.meals.single.items.single.label, 'Muamba de galinha');
    expect(merged.meals.single.kcal, closeTo(623, 0.01));
    expect(merged.totals.kcal, closeTo(623, 0.01));
    expect(merged.totals.proteinG, closeTo(45.5, 0.01));
    expect(merged.totals.carbsG, closeTo(21, 0.01));
    expect(merged.totals.fatG, closeTo(42, 0.01));
  });

  test('a food that was never cached is named honestly, not guessed', () {
    final merged = withPendingWrites(
      day: _emptyDay(day),
      pending: <PendingWrite>[
        _mealWrite('c1', DateTime(2026, 12, 12, 12), foodId: 'food-404'),
      ],
      foodOf: (id) => null,
    );

    expect(merged.meals.single.items.single.label, 'Alimento por sincronizar');
    expect(merged.totals.kcal, 0);
  });

  test('free text keeps the energy it carries', () {
    final merged = withPendingWrites(
      day: _emptyDay(day),
      pending: <PendingWrite>[
        _mealWrite('c1', DateTime(2026, 12, 12, 12), label: 'Calulu', kcal: 420),
      ],
    );

    expect(merged.meals.single.items.single.kcal, 420);
    expect(merged.totals.kcal, 420);
  });

  test('queued water is added to the cached total', () {
    final merged = withPendingWrites(
      day: _emptyDay(day),
      pending: <PendingWrite>[
        PendingWrite(
          clientId: 'w1',
          method: 'POST',
          path: DiaryApi.waterPath,
          body: <String, dynamic>{
            'clientId': 'w1',
            'amountMl': 250,
            'loggedAt': DateTime(2026, 12, 12, 10).toUtc().toIso8601String(),
          },
          createdAt: DateTime(2026, 12, 12, 10),
        ),
      ],
    );

    expect(merged.waterMl, 250);
  });

  test('a write from another day is left alone', () {
    final merged = withPendingWrites(
      day: _emptyDay(day),
      pending: <PendingWrite>[
        _mealWrite('c1', DateTime(2026, 12, 11, 12), label: 'Calulu', kcal: 420),
      ],
    );

    expect(merged.meals, isEmpty);
    expect(merged.totals.kcal, 0);
  });

  test('meals keep chronological order after the merge', () {
    final base = NutritionDay(
      date: day,
      totals: MacroTotals.zero,
      target: _emptyDay(day).target,
      waterMl: 0,
      meals: <MealLog>[
        MealLog(
          id: 'meal-late',
          mealType: 'DINNER',
          loggedAt: DateTime(2026, 12, 12, 20),
          items: const <MealItem>[
            MealItem(id: 'i1', label: 'Mufete', grams: 400, kcal: 700),
          ],
        ),
      ],
    );

    final merged = withPendingWrites(
      day: base,
      pending: <PendingWrite>[
        _mealWrite('c1', DateTime(2026, 12, 12, 8), label: 'Papa', kcal: 300),
      ],
    );

    expect(
      merged.meals.map((meal) => meal.mealType),
      <String>['LUNCH', 'DINNER'],
    );
  });
}
