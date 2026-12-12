import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/session/session_controller.dart';

class Food {
  const Food({
    required this.id,
    required this.name,
    required this.category,
    required this.kcalPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
    required this.verified,
    this.servingLabel,
    this.servingGrams,
  });

  final String id;
  final String name;
  final String category;
  final double kcalPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final bool verified;
  final String? servingLabel;
  final double? servingGrams;

  /// Energy for the default household portion, when the catalogue knows one.
  double? get kcalPerServing {
    final grams = servingGrams;
    if (grams == null) {
      return null;
    }
    return kcalPer100g * grams / 100;
  }

  factory Food.fromJson(Map<String, dynamic> json) {
    final macros = json['per100g'] as Map<String, dynamic>? ?? const <String, dynamic>{};
    final serving = json['defaultServing'] as Map<String, dynamic>?;
    return Food(
      id: json['id'] as String,
      name: json['name'] as String,
      category: json['category'] as String? ?? 'OTHER',
      kcalPer100g: (macros['kcal'] as num?)?.toDouble() ?? 0,
      proteinPer100g: (macros['proteinG'] as num?)?.toDouble() ?? 0,
      carbsPer100g: (macros['carbsG'] as num?)?.toDouble() ?? 0,
      fatPer100g: (macros['fatG'] as num?)?.toDouble() ?? 0,
      verified: json['verified'] as bool? ?? false,
      servingLabel: serving?['label'] as String?,
      servingGrams: (serving?['grams'] as num?)?.toDouble(),
    );
  }
}

class NutritionApi {
  NutritionApi(this._dio);

  final Dio _dio;

  Future<List<Food>> search({String? query, int limit = 30}) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        '/api/v1/foods',
        queryParameters: <String, dynamic>{
          if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
          'limit': limit,
        },
      );
      final data = response.data ?? const <dynamic>[];
      return data
          .cast<Map<String, dynamic>>()
          .map(Food.fromJson)
          .toList(growable: false);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}

final nutritionApiProvider =
    Provider<NutritionApi>((ref) => NutritionApi(ref.watch(dioProvider)));
