import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ids.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/session/session_controller.dart';

double _toDouble(Object? value) => (value as num?)?.toDouble() ?? 0;

int _toInt(Object? value) => (value as num?)?.toInt() ?? 0;

/// Macro totals for a day or a meal. The server already rounds to one decimal.
class MacroTotals {
  const MacroTotals({
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  static const MacroTotals zero =
      MacroTotals(kcal: 0, proteinG: 0, carbsG: 0, fatG: 0);

  final double kcal;
  final double proteinG;
  final double carbsG;
  final double fatG;

  factory MacroTotals.fromJson(Map<String, dynamic> json) {
    return MacroTotals(
      kcal: _toDouble(json['kcal']),
      proteinG: _toDouble(json['proteinG']),
      carbsG: _toDouble(json['carbsG']),
      fatG: _toDouble(json['fatG']),
    );
  }
}

/// One line of a meal log, frozen at write time (catalogue edits never rewrite history).
class MealItem {
  const MealItem({
    required this.id,
    required this.label,
    required this.grams,
    required this.kcal,
    this.foodId,
  });

  final String id;
  final String? foodId;
  final String label;
  final double grams;
  final double kcal;

  factory MealItem.fromJson(Map<String, dynamic> json) {
    return MealItem(
      id: json['id'] as String? ?? '',
      foodId: json['foodId'] as String?,
      label: json['label'] as String? ?? 'Sem nome',
      grams: _toDouble(json['grams']),
      kcal: _toDouble(json['kcal']),
    );
  }
}

class MealLog {
  const MealLog({
    required this.id,
    required this.mealType,
    required this.loggedAt,
    required this.items,
  });

  final String id;
  final String mealType;
  final DateTime loggedAt;
  final List<MealItem> items;

  double get kcal =>
      items.fold<double>(0, (sum, item) => sum + item.kcal);

  String get summary => items.map((item) => item.label).join(' · ');

  factory MealLog.fromJson(Map<String, dynamic> json) {
    final items = (json['items'] as List<dynamic>? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>()
        .map(MealItem.fromJson)
        .toList(growable: false);
    return MealLog(
      id: json['id'] as String? ?? '',
      mealType: json['mealType'] as String? ?? 'SNACK',
      loggedAt: DateTime.tryParse(json['loggedAt'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
      items: items,
    );
  }
}

class NutritionTarget {
  const NutritionTarget({
    required this.strategy,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  final String strategy;
  final int kcal;
  final int proteinG;
  final int carbsG;
  final int fatG;

  factory NutritionTarget.fromJson(Map<String, dynamic> json) {
    return NutritionTarget(
      strategy: json['strategy'] as String? ?? 'DEFAULT',
      kcal: _toInt(json['kcal']),
      proteinG: _toInt(json['proteinG']),
      carbsG: _toInt(json['carbsG']),
      fatG: _toInt(json['fatG']),
    );
  }
}

/// Everything the nutrition screen needs for one day, in a single round trip.
class NutritionDay {
  const NutritionDay({
    required this.date,
    required this.totals,
    required this.target,
    required this.waterMl,
    required this.meals,
  });

  final DateTime date;
  final MacroTotals totals;
  final NutritionTarget target;
  final int waterMl;
  final List<MealLog> meals;

  factory NutritionDay.fromJson(Map<String, dynamic> json) {
    final totals = json['totals'] as Map<String, dynamic>?;
    final target = json['target'] as Map<String, dynamic>?;
    final meals = (json['meals'] as List<dynamic>? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>()
        .map(MealLog.fromJson)
        .toList(growable: false);
    return NutritionDay(
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      totals: totals == null ? MacroTotals.zero : MacroTotals.fromJson(totals),
      target: target == null
          ? const NutritionTarget(
              strategy: 'DEFAULT',
              kcal: 2000,
              proteinG: 120,
              carbsG: 220,
              fatG: 65,
            )
          : NutritionTarget.fromJson(target),
      waterMl: _toInt(json['waterMl']),
      meals: meals,
    );
  }
}

/// A line to write: either a catalogue food plus grams, or free text that carries its own kcal.
class LogMealItem {
  const LogMealItem._({
    this.foodId,
    this.label,
    required this.grams,
    this.kcal,
  });

  factory LogMealItem.food({required String foodId, required double grams}) {
    return LogMealItem._(foodId: foodId, grams: grams);
  }

  factory LogMealItem.freeText({
    required String label,
    required double grams,
    required double kcal,
  }) {
    return LogMealItem._(label: label, grams: grams, kcal: kcal);
  }

  final String? foodId;
  final String? label;
  final double grams;
  final double? kcal;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (foodId != null) 'foodId': foodId else 'label': label,
      'grams': grams,
      if (kcal != null) 'kcal': kcal,
    };
  }
}

class DiaryApi {
  DiaryApi(this._dio);

  final Dio _dio;

  /// Day view; `null` asks the server for "today" in Africa/Luanda.
  Future<NutritionDay> day({DateTime? date}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/nutrition/day',
        queryParameters: <String, dynamic>{
          if (date != null) 'date': isoDate(date),
        },
      );
      return NutritionDay.fromJson(response.data ?? const <String, dynamic>{});
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<MealLog> logMeal({
    required String mealType,
    required List<LogMealItem> items,
    String? clientId,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/nutrition/meals',
        data: <String, dynamic>{
          'clientId': clientId ?? newClientId(),
          'mealType': mealType,
          'source': 'APP',
          'items': items.map((item) => item.toJson()).toList(growable: false),
        },
      );
      return MealLog.fromJson(response.data ?? const <String, dynamic>{});
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> deleteMeal(String mealId) async {
    try {
      await _dio.delete<void>('/api/v1/nutrition/meals/$mealId');
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  /// Returns the day's water total, so callers can update without a second request.
  Future<int> addWater(int amountMl) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/v1/nutrition/water',
        data: <String, dynamic>{
          'clientId': newClientId(),
          'amountMl': amountMl,
        },
      );
      final data = response.data ?? const <String, dynamic>{};
      return _toInt(data['waterMl']);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}

final diaryApiProvider =
    Provider<DiaryApi>((ref) => DiaryApi(ref.watch(dioProvider)));
