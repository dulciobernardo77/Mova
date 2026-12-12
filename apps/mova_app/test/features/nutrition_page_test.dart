import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/design_system/mova_theme.dart';
import 'package:mova_app/features/nutrition/data/diary_api.dart';
import 'package:mova_app/features/nutrition/data/nutrition_api.dart';
import 'package:mova_app/features/nutrition/presentation/nutrition_page.dart';

const Food _muamba = Food(
  id: 'food-1',
  name: 'Muamba de galinha',
  category: 'STEW',
  kcalPer100g: 178,
  proteinPer100g: 13,
  carbsPer100g: 6,
  fatPer100g: 12,
  verified: true,
  servingLabel: '1 prato',
  servingGrams: 350,
);

NutritionDay _dayWithMeal() {
  return NutritionDay(
    date: DateTime(2026, 12, 11),
    totals: const MacroTotals(kcal: 743, proteinG: 45.5, carbsG: 45.5, fatG: 42),
    target: const NutritionTarget(
      strategy: 'MANUAL',
      kcal: 2100,
      proteinG: 150,
      carbsG: 210,
      fatG: 70,
    ),
    waterMl: 500,
    meals: <MealLog>[
      MealLog(
        id: 'meal-1',
        mealType: 'LUNCH',
        loggedAt: DateTime(2026, 12, 11, 12),
        items: const <MealItem>[
          MealItem(
            id: 'item-1',
            foodId: 'food-1',
            label: 'Muamba de galinha',
            grams: 350,
            kcal: 623,
          ),
        ],
      ),
    ],
  );
}

class _FakeDiary extends DiaryApi {
  _FakeDiary(this._day) : super(Dio());

  final NutritionDay _day;
  int waterCalls = 0;

  @override
  Future<NutritionDay> day({DateTime? date}) async => _day;

  @override
  Future<int> addWater(int amountMl) async {
    waterCalls += 1;
    return _day.waterMl + amountMl;
  }
}

class _FakeCatalogue extends NutritionApi {
  _FakeCatalogue() : super(Dio());

  @override
  Future<List<Food>> search({String? query, int limit = 30}) async {
    return const <Food>[_muamba];
  }
}

Future<_FakeDiary> _pump(WidgetTester tester, NutritionDay day) async {
  final diary = _FakeDiary(day);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        diaryApiProvider.overrideWithValue(diary),
        nutritionApiProvider.overrideWithValue(_FakeCatalogue()),
      ],
      child: MaterialApp(theme: MovaTheme.dark(), home: const NutritionPage()),
    ),
  );
  await tester.pumpAndSettle();
  return diary;
}

void main() {
  testWidgets('shows the day totals, the meals and the catalogue', (tester) async {
    await _pump(tester, _dayWithMeal());

    expect(find.text('743'), findsOneWidget);
    expect(find.text('/ 2100 kcal'), findsOneWidget);
    expect(find.text('Meta própria'), findsOneWidget);
    expect(find.text('500 ml'), findsOneWidget);
    expect(find.text('Almoço'), findsOneWidget);
    expect(find.textContaining('Muamba de galinha'), findsWidgets);
    expect(find.text('623 kcal'), findsOneWidget);
  });

  testWidgets('water button asks the API for another 250 ml', (tester) async {
    final diary = await _pump(tester, _dayWithMeal());

    await tester.tap(find.text('+ 250 ml'));
    await tester.pumpAndSettle();

    expect(diary.waterCalls, 1);
  });

  testWidgets('empty day invites the first meal', (tester) async {
    final empty = NutritionDay(
      date: DateTime(2026, 12, 11),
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
    await _pump(tester, empty);

    expect(find.text('Ainda sem refeições hoje.'), findsOneWidget);
    expect(find.text('Meta MOVA'), findsOneWidget);
    expect(find.text('/ 2000 kcal'), findsOneWidget);
    expect(find.text('0 ml'), findsOneWidget);
  });

  testWidgets('tapping a food opens the log sheet with the portion prefilled',
      (tester) async {
    await _pump(tester, _dayWithMeal());

    await tester.tap(find.textContaining('kcal / 100 g').first);
    await tester.pumpAndSettle();

    expect(find.text('Registar'), findsOneWidget);
    expect(find.text('≈ 623 kcal'), findsOneWidget);
    final field = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Quantidade (g)').first,
    );
    expect(field.controller?.text, '350');
  });
}
