import '../../../core/offline/outbox.dart';
import 'diary_api.dart';
import 'diary_paths.dart';
import 'nutrition_api.dart';

/// Merges the writes still sitting in the outbox into a day the server has not seen yet.
///
/// Without this the user logs three meals on the bus and the screen keeps showing the old
/// totals — the difference between an offline-first app and one that only caches reads.
///
/// Pure on purpose: no Dio, no storage, so the merge rules are unit-testable.
NutritionDay withPendingWrites({
  required NutritionDay day,
  required List<PendingWrite> pending,
  Food? Function(String foodId)? foodOf,
}) {
  var kcal = day.totals.kcal;
  var proteinG = day.totals.proteinG;
  var carbsG = day.totals.carbsG;
  var fatG = day.totals.fatG;
  var waterMl = day.waterMl;
  final meals = <MealLog>[...day.meals];

  for (final write in pending) {
    if (!_isOn(write, day.date)) {
      continue;
    }

    if (write.path == diaryWaterPath) {
      waterMl += (write.body['amountMl'] as num?)?.toInt() ?? 0;
      continue;
    }

    if (write.path != diaryMealsPath) {
      continue;
    }

    final local = _mealFrom(write, foodOf);
    if (local == null) {
      continue;
    }
    meals.add(local.log);
    kcal += local.totals.kcal;
    proteinG += local.totals.proteinG;
    carbsG += local.totals.carbsG;
    fatG += local.totals.fatG;
  }

  meals.sort((a, b) => a.loggedAt.compareTo(b.loggedAt));

  return NutritionDay(
    date: day.date,
    totals: MacroTotals(
      kcal: kcal,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
    ),
    target: day.target,
    waterMl: waterMl,
    meals: List<MealLog>.unmodifiable(meals),
  );
}

/// True when a queued write belongs to the day being shown. The server derives the day
/// from the stored `loggedAt`, so the overlay must use the same rule.
bool _isOn(PendingWrite write, DateTime day) {
  final moment = _loggedAt(write).toLocal();
  return moment.year == day.year &&
      moment.month == day.month &&
      moment.day == day.day;
}

DateTime _loggedAt(PendingWrite write) {
  final raw = write.body['loggedAt'];
  if (raw is String) {
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) {
      return parsed;
    }
  }
  return write.createdAt;
}

_LocalMeal? _mealFrom(PendingWrite write, Food? Function(String foodId)? foodOf) {
  final body = write.body;
  final rawItems = body['items'] as List<dynamic>? ?? const <dynamic>[];
  if (rawItems.isEmpty) {
    return null;
  }

  final items = <MealItem>[];
  var kcal = 0.0;
  var proteinG = 0.0;
  var carbsG = 0.0;
  var fatG = 0.0;

  for (final raw in rawItems) {
    if (raw is! Map<String, dynamic>) {
      continue;
    }
    final grams = (raw['grams'] as num?)?.toDouble() ?? 0;
    final foodId = raw['foodId'] as String?;
    final directKcal = (raw['kcal'] as num?)?.toDouble();

    if (directKcal != null) {
      // Free text carries its own energy; macros are unknown and stay at zero.
      kcal += directKcal;
      items.add(MealItem(
        id: 'local:${write.clientId}',
        label: raw['label'] as String? ?? 'Refeição',
        grams: grams,
        kcal: directKcal,
      ));
      continue;
    }

    final food = foodId == null ? null : foodOf?.call(foodId);
    final itemKcal = food == null ? 0.0 : food.kcalPer100g * grams / 100;
    kcal += itemKcal;
    if (food != null) {
      proteinG += food.proteinPer100g * grams / 100;
      carbsG += food.carbsPer100g * grams / 100;
      fatG += food.fatPer100g * grams / 100;
    }
    items.add(MealItem(
      id: 'local:${write.clientId}',
      foodId: foodId,
      // A food that was never opened online has no cached name: say so instead of lying.
      label: food?.name ?? 'Alimento por sincronizar',
      grams: grams,
      kcal: itemKcal,
    ));
  }

  return _LocalMeal(
    log: MealLog(
      id: 'local:${write.clientId}',
      mealType: body['mealType'] as String? ?? 'SNACK',
      loggedAt: _loggedAt(write).toLocal(),
      items: List<MealItem>.unmodifiable(items),
    ),
    totals: MacroTotals(
      kcal: kcal,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
    ),
  );
}

class _LocalMeal {
  const _LocalMeal({required this.log, required this.totals});

  final MealLog log;
  final MacroTotals totals;
}
