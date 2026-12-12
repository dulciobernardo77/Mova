import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/offline/offline_context.dart';
import '../../../core/offline/offline_providers.dart';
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
  TrainingApi(this._dio, {OfflineContext? offline}) : _offline = offline;

  final Dio _dio;
  final OfflineContext? _offline;

  /// The unfiltered list cached at first open; offline filters run over it.
  static const String _bootstrap = 'exercises:::50';

  Future<List<Exercise>> search({String? query, String? muscleGroup}) async {
    final trimmed = query?.trim() ?? '';
    final group = muscleGroup ?? '';
    final name = 'exercises:$trimmed:$group:50';

    try {
      final response = await _dio.get<List<dynamic>>(
        '/api/v1/exercises',
        queryParameters: <String, dynamic>{
          if (trimmed.isNotEmpty) 'q': trimmed,
          if (group.isNotEmpty) 'muscleGroup': group,
          'limit': 50,
        },
      );
      final data = response.data ?? const <dynamic>[];
      final offline = _offline;
      if (offline != null) {
        await offline.remember(name, <String, dynamic>{'items': data});
        offline.connectionRestored();
      }
      return data
          .cast<Map<String, dynamic>>()
          .map(Exercise.fromJson)
          .toList(growable: false);
    } on DioException catch (error) {
      final offline = _offline;
      if (offline != null && isNetworkFailure(error)) {
        final cached = await _cachedSearch(offline, name, trimmed, group);
        if (cached != null) {
          offline.markOffline();
          return cached;
        }
      }
      throw ApiException.fromDio(error);
    }
  }

  Future<List<Exercise>?> _cachedSearch(
    OfflineContext offline,
    String name,
    String query,
    String group,
  ) async {
    final exact = await offline.cached(name);
    final pool = exact ?? await offline.cached(_bootstrap);
    if (pool == null) {
      return null;
    }

    final items = (pool.payload['items'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
    final needle = query.toLowerCase();
    final matches = items.where((raw) {
      final byName = needle.isEmpty ||
          '${raw['name']}'.toLowerCase().contains(needle);
      final byGroup = group.isEmpty || raw['muscleGroup'] == group;
      return byName && byGroup;
    }).toList(growable: false);

    return matches.map(Exercise.fromJson).toList(growable: false);
  }
}

final trainingApiProvider = Provider<TrainingApi>(
  (ref) => TrainingApi(
    ref.watch(dioProvider),
    offline: ref.watch(offlineContextProvider),
  ),
);
