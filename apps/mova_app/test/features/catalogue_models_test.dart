import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/features/nutrition/data/nutrition_api.dart';
import 'package:mova_app/features/profile/data/profile_api.dart';
import 'package:mova_app/features/training/data/training_api.dart';

void main() {
  group('Food', () {
    test('maps the catalogue envelope, macros and default serving', () {
      final food = Food.fromJson(<String, dynamic>{
        'id': 'f-1',
        'name': 'Muamba de galinha',
        'category': 'MAIN_DISH',
        'verified': false,
        'per100g': <String, dynamic>{
          'kcal': 178.0,
          'proteinG': 12.4,
          'carbsG': 6.1,
          'fatG': 11.8,
        },
        'defaultServing': <String, dynamic>{'label': '1 prato', 'grams': 350.0},
      });

      expect(food.name, 'Muamba de galinha');
      expect(food.kcalPer100g, 178.0);
      expect(food.verified, isFalse);
      expect(food.servingLabel, '1 prato');
      // 178 kcal/100 g * 350 g / 100
      expect(food.kcalPerServing, closeTo(623.0, 0.001));
    });

    test('tolerates a food without a default serving or macros', () {
      final food = Food.fromJson(<String, dynamic>{
        'id': 'f-2',
        'name': 'Mandioca cozida',
        'category': 'STAPLE',
        'verified': true,
      });

      expect(food.kcalPerServing, isNull);
      expect(food.kcalPer100g, 0);
      expect(food.servingLabel, isNull);
    });
  });

  group('Exercise', () {
    test('defaults unilateral to false when the field is absent', () {
      final exercise = Exercise.fromJson(<String, dynamic>{
        'id': 'e-1',
        'name': 'Flexão de braços',
        'muscleGroup': 'CHEST',
        'equipment': 'NONE',
        'difficulty': 'BEGINNER',
      });

      expect(exercise.unilateral, isFalse);
      expect(exercise.instructions, isNull);
    });
  });

  group('Me', () {
    test('splits the /me envelope into account and profile', () {
      final me = Me.fromJson(<String, dynamic>{
        'user': <String, dynamic>{
          'id': 'u-1',
          'email': 'atleta@mova.ao',
          'phone': '+244912345678',
          'locale': 'pt-AO',
          'region': 'AO',
          'createdAt': '2026-12-11T09:00:00Z',
        },
        'profile': <String, dynamic>{
          'displayName': 'Nzinga',
          'heightCm': 172,
          'primaryGoal': 'FAT_LOSS',
          'experienceLevel': 'BEGINNER',
          'trainingLocation': 'HOME',
          'visibility': 'PRIVATE',
        },
      });

      expect(me.account.phone, '+244912345678');
      expect(me.account.region, 'AO');
      expect(me.profile.displayName, 'Nzinga');
      expect(me.profile.heightCm, 172.0);
      expect(me.profile.primaryGoal, 'FAT_LOSS');
    });
  });
}
