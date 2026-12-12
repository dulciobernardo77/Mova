import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/session/session_controller.dart';

class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.muscleGroup,
    required this.equipment,
    required this.difficulty,
    required this.unilateral,
    this.instructions,
  });

  final String id;
  final String name;
  final String muscleGroup;
  final String equipment;
  final String difficulty;
  final bool unilateral;
  final String? instructions;

  factory Exercise.fromJson(Map<String, dynamic> json) {
    return Exercise(
      id: json['id'] as String,
      name: json['name'] as String,
      muscleGroup: json['muscleGroup'] as String,
      equipment: json['equipment'] as String,
      difficulty: json['difficulty'] as String,
      unilateral: json['unilateral'] as bool? ?? false,
      instructions: json['instructions'] as String?,
    );
  }
}

class TrainingApi {
  TrainingApi(this._dio);

  final Dio _dio;

  Future<List<Exercise>> search({String? query, String? muscleGroup}) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        '/api/v1/exercises',
        queryParameters: <String, dynamic>{
          if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
          if (muscleGroup != null && muscleGroup.isNotEmpty) 'muscleGroup': muscleGroup,
          'limit': 50,
        },
      );
      final data = response.data ?? const <dynamic>[];
      return data
          .cast<Map<String, dynamic>>()
          .map(Exercise.fromJson)
          .toList(growable: false);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}

final trainingApiProvider =
    Provider<TrainingApi>((ref) => TrainingApi(ref.watch(dioProvider)));
