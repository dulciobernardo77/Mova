import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/core/ids.dart';
import 'package:mova_app/features/nutrition/data/diary_api.dart';

void main() {
  group('newClientId', () {
    test('produces a unique v4 uuid', () {
      final ids = <String>{for (var i = 0; i < 500; i++) newClientId()};

      expect(ids, hasLength(500));
      for (final id in ids) {
        expect(
          id,
          matches(
            RegExp(
              r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
            ),
          ),
        );
      }
    });
  });

  group('isoDate', () {
    test('pads month and day', () {
      expect(isoDate(DateTime(2026, 1, 5)), '2026-01-05');
      expect(isoDate(DateTime(2026, 12, 11)), '2026-12-11');
    });
  });

  group('NutritionDay.fromJson', () {
    test('reads totals, target, water and meals', () {
      final day = NutritionDay.fromJson(<String, dynamic>{
        'date': '2026-12-11',
        'waterMl': 500,
        'totals': <String, dynamic>{
          'kcal': 743.0,
          'proteinG': 45.5,
          'carbsG': 45.5,
          'fatG': 42.0,
        },
        'target': <String, dynamic>{
          'strategy': 'MANUAL',
          'kcal': 2100,
          'proteinG': 150,
          'carbsG': 210,
          'fatG': 70,
        },
        'meals': <dynamic>[
          <String, dynamic>{
            'id': 'meal-1',
            'loggedAt': '2026-12-11T12:00:00Z',
            'mealType': 'LUNCH',
            'source': 'APP',
            'items': <dynamic>[
              <String, dynamic>{
                'id': 'item-1',
                'foodId': 'food-1',
                'label': 'Muamba de galinha',
                'grams': 350.0,
                'kcal': 623.0,
              },
              <String, dynamic>{
                'id': 'item-2',
                'label': 'Sumo de múcua',
                'grams': 250.0,
                'kcal': 120.0,
              },
            ],
          },
        ],
      });

      expect(day.date, DateTime(2026, 12, 11));
      expect(day.waterMl, 500);
      expect(day.totals.kcal, 743.0);
      expect(day.totals.proteinG, 45.5);
      expect(day.target.strategy, 'MANUAL');
      expect(day.target.kcal, 2100);
      expect(day.meals, hasLength(1));

      final meal = day.meals.single;
      expect(meal.mealType, 'LUNCH');
      expect(meal.items, hasLength(2));
      expect(meal.kcal, 743.0);
      expect(meal.summary, 'Muamba de galinha · Sumo de múcua');
      expect(meal.items.first.foodId, 'food-1');
      expect(meal.items.last.foodId, isNull);
    });

    test('falls back to an empty day when fields are missing', () {
      final day = NutritionDay.fromJson(const <String, dynamic>{});

      expect(day.totals.kcal, 0);
      expect(day.target.strategy, 'DEFAULT');
      expect(day.target.kcal, greaterThan(0));
      expect(day.waterMl, 0);
      expect(day.meals, isEmpty);
    });
  });

  group('LogMealItem', () {
    test('sends a catalogue food by id, never by label', () {
      final json = LogMealItem.food(foodId: 'food-1', grams: 350).toJson();

      expect(json, <String, dynamic>{'foodId': 'food-1', 'grams': 350.0});
    });

    test('free text carries its own kcal', () {
      final json = LogMealItem.freeText(
        label: 'Bolo de fubá',
        grams: 120,
        kcal: 260,
      ).toJson();

      expect(json, <String, dynamic>{
        'label': 'Bolo de fubá',
        'grams': 120.0,
        'kcal': 260.0,
      });
    });
  });
}
